<?php

namespace App\Services;

use App\Enums\InventoryMovementType;
use App\Exceptions\InsufficientStockException;
use App\Models\Inventory;
use App\Models\InventoryMovement;
use App\Models\Order;
use App\Models\ProductVariant;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;
use InvalidArgumentException;

/**
 * All stock changes go through here. Every method locks the inventory rows it touches
 * (SELECT ... FOR UPDATE, in id order to avoid deadlocks) and writes a movement record.
 *
 * Buckets: on_hand = physically in the shop; reserved = held for unpaid orders.
 * available = on_hand - reserved. A DB CHECK constraint keeps reserved <= on_hand.
 */
class InventoryService
{
    public function receive(ProductVariant $variant, int $qty, ?User $by = null, ?string $note = null): Inventory
    {
        if ($qty <= 0) {
            throw new InvalidArgumentException('Quantity received must be positive.');
        }

        return DB::transaction(function () use ($variant, $qty, $by, $note) {
            $inv = $this->lock([$variant->id])[$variant->id];
            $inv->quantity_on_hand += $qty;
            $inv->save();
            $this->record($inv, InventoryMovementType::Receive, $qty, null, $by, $note);

            return $inv;
        });
    }

    /** Set or shift on-hand stock after a count. $delta may be negative. */
    public function adjust(ProductVariant $variant, int $delta, ?User $by = null, ?string $note = null): Inventory
    {
        return DB::transaction(function () use ($variant, $delta, $by, $note) {
            $inv = $this->lock([$variant->id])[$variant->id];
            $new = $inv->quantity_on_hand + $delta;
            if ($new < $inv->quantity_reserved) {
                throw new InsufficientStockException("Cannot reduce stock below the {$inv->quantity_reserved} units reserved for open orders.");
            }
            $inv->quantity_on_hand = $new;
            $inv->save();
            $this->record($inv, InventoryMovementType::Adjust, $delta, null, $by, $note);

            return $inv;
        });
    }

    /**
     * Reserve stock for an order. Must be called inside the checkout transaction.
     *
     * @param  array<int,int>  $quantities  variant_id => qty
     */
    public function reserve(array $quantities, Order $order): void
    {
        $locked = $this->lock(array_keys($quantities));
        foreach ($quantities as $variantId => $qty) {
            $inv = $locked[$variantId] ?? null;
            if (! $inv || $inv->available() < $qty) {
                throw new InsufficientStockException('Some items are no longer available in the quantity requested.', $variantId, $inv?->available() ?? 0);
            }
        }
        foreach ($quantities as $variantId => $qty) {
            $inv = $locked[$variantId];
            $inv->quantity_reserved += $qty;
            $inv->save();
            $this->record($inv, InventoryMovementType::Reserve, $qty, $order);
        }
    }

    /** Reserved stock becomes a sale: leaves the shop. */
    public function commit(Order $order): void
    {
        $this->forOrder($order, function (Inventory $inv, int $qty) use ($order) {
            $inv->quantity_reserved -= $qty;
            $inv->quantity_on_hand -= $qty;
            $inv->save();
            $this->record($inv, InventoryMovementType::Sale, -$qty, $order);
        });
    }

    /** Give back stock that was only reserved (unpaid order cancelled or expired). */
    public function release(Order $order): void
    {
        $this->forOrder($order, function (Inventory $inv, int $qty) use ($order) {
            $inv->quantity_reserved -= $qty;
            $inv->save();
            $this->record($inv, InventoryMovementType::Release, -$qty, $order);
        });
    }

    /** Put sold stock back on the shelf (a committed order was cancelled before delivery). */
    public function restock(Order $order, ?User $by = null): void
    {
        $this->forOrder($order, function (Inventory $inv, int $qty) use ($order, $by) {
            $inv->quantity_on_hand += $qty;
            $inv->save();
            $this->record($inv, InventoryMovementType::Return, $qty, $order, $by);
        });
    }

    private function forOrder(Order $order, callable $fn): void
    {
        $quantities = $order->items()->whereNotNull('product_variant_id')
            ->get()->groupBy('product_variant_id')->map->sum('quantity')->all();
        if (! $quantities) {
            return;
        }
        DB::transaction(function () use ($quantities, $fn) {
            $locked = $this->lock(array_keys($quantities));
            foreach ($quantities as $variantId => $qty) {
                if (isset($locked[$variantId])) {
                    $fn($locked[$variantId], (int) $qty);
                }
            }
        });
    }

    /** @return array<int, Inventory> keyed by variant id */
    private function lock(array $variantIds): array
    {
        sort($variantIds);
        foreach ($variantIds as $id) {
            Inventory::firstOrCreate(['product_variant_id' => $id]);
        }

        return Inventory::whereIn('product_variant_id', $variantIds)
            ->orderBy('id')->lockForUpdate()->get()->keyBy('product_variant_id')->all();
    }

    private function record(Inventory $inv, InventoryMovementType $type, int $qty, ?Model $ref = null, ?User $by = null, ?string $note = null): void
    {
        InventoryMovement::create([
            'product_variant_id' => $inv->product_variant_id,
            'type' => $type,
            'quantity' => $qty,
            'on_hand_after' => $inv->quantity_on_hand,
            'reserved_after' => $inv->quantity_reserved,
            'reference_type' => $ref?->getMorphClass(),
            'reference_id' => $ref?->getKey(),
            'user_id' => $by?->id ?? auth()->id(),
            'note' => $note,
        ]);
    }
}
