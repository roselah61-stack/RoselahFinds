<?php

namespace App\Services;

use App\Exceptions\BusinessRuleException;
use App\Models\Cart;
use App\Models\CartItem;
use App\Models\DeliveryZone;
use App\Models\ProductVariant;
use App\Models\User;

class CartService
{
    public const MAX_QTY_PER_LINE = 20;

    public function __construct(private PricingService $pricing) {}

    public function cartFor(User $user): Cart
    {
        return Cart::firstOrCreate(['user_id' => $user->id]);
    }

    public function add(User $user, ProductVariant $variant, int $qty): CartItem
    {
        $this->assertPurchasable($variant);
        $cart = $this->cartFor($user);
        $item = $cart->items()->firstOrNew(['product_variant_id' => $variant->id]);
        $newQty = ($item->exists ? $item->quantity : 0) + $qty;
        $this->assertQuantity($variant, $newQty);
        $item->quantity = $newQty;
        $item->save();
        $cart->touch();

        return $item;
    }

    public function update(CartItem $item, int $qty): CartItem
    {
        $this->assertPurchasable($item->variant);
        $this->assertQuantity($item->variant, $qty);
        $item->update(['quantity' => $qty]);

        return $item;
    }

    public function remove(CartItem $item): void
    {
        $item->delete();
    }

    public function clear(Cart $cart): void
    {
        $cart->items()->delete();
    }

    /**
     * Priced cart with per-line stock checks. Totals are always computed here,
     * never trusted from the client.
     */
    public function summary(User $user, ?DeliveryZone $zone = null): array
    {
        $cart = $this->cartFor($user);
        $cart->load(['items.variant.product.primaryImage', 'items.variant.inventory']);

        $lines = [];
        $subtotal = 0;
        $discount = 0;
        $valid = true;
        foreach ($cart->items as $item) {
            $variant = $item->variant;
            $price = $this->pricing->forVariant($variant);
            $available = $variant->availableQuantity();
            $purchasable = $variant->is_active && ! $variant->trashed() && $variant->product->isPurchasable();
            $issue = match (true) {
                ! $purchasable => 'This item is no longer available.',
                $available <= 0 => 'Out of stock.',
                $available < $item->quantity => "Only {$available} left in stock.",
                default => null,
            };
            $valid = $valid && $issue === null;
            $lineTotal = $price['unit_price'] * $item->quantity;
            $subtotal += $lineTotal;
            $discount += $price['discount'] * $item->quantity;
            $lines[] = compact('item', 'variant', 'price', 'available', 'issue', 'lineTotal');
        }

        $deliveryFee = $zone?->fee ?? 0;

        return [
            'cart' => $cart,
            'lines' => $lines,
            'item_count' => $cart->items->sum('quantity'),
            'subtotal' => $subtotal,
            'discount_total' => $discount,
            'delivery_fee' => $deliveryFee,
            'total' => $subtotal + $deliveryFee,
            'is_valid' => $valid && count($lines) > 0,
        ];
    }

    private function assertPurchasable(ProductVariant $variant): void
    {
        if (! $variant->is_active || $variant->trashed() || ! $variant->product->isPurchasable()) {
            throw new BusinessRuleException('This product is not available for purchase.');
        }
    }

    private function assertQuantity(ProductVariant $variant, int $qty): void
    {
        if ($qty > self::MAX_QTY_PER_LINE) {
            throw new BusinessRuleException('You can buy at most '.self::MAX_QTY_PER_LINE.' of one item per order.');
        }
        $available = $variant->load('inventory')->availableQuantity();
        if ($qty > $available) {
            throw new BusinessRuleException($available > 0 ? "Only {$available} left in stock." : 'This item is out of stock.', ['available' => $available]);
        }
    }
}
