<?php

namespace App\Services;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Exceptions\BusinessRuleException;
use App\Models\Address;
use App\Models\Order;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Turns the customer's cart into an order inside one database transaction:
 * reprices on the server, locks and reserves stock, snapshots line items,
 * records delivery details and status history, then empties the cart.
 */
class CheckoutService
{
    public function __construct(
        private CartService $carts,
        private InventoryService $inventory,
        private PricingService $pricing,
        private OrderService $orders,
        private SettingsService $settings,
    ) {}

    public function placeOrder(User $user, array $data): Order
    {
        $method = PaymentMethod::from($data['payment_method']);
        if (! in_array($method->value, $this->settings->enabledPaymentMethods(), true)) {
            throw new BusinessRuleException('This payment method is not available right now.');
        }

        /** @var Address $address */
        $address = $user->addresses()->with('deliveryZone')->findOrFail($data['address_id']);
        $zone = $address->deliveryZone;
        if (! $zone || ! $zone->is_active) {
            throw new BusinessRuleException('Please choose a delivery area we currently deliver to.', ['address_id' => ['Choose an address with an active delivery area.']]);
        }

        $order = DB::transaction(function () use ($user, $data, $method, $address, $zone) {
            $summary = $this->carts->summary($user, $zone);
            if (! $summary['lines']) {
                throw new BusinessRuleException('Your cart is empty.');
            }

            $quantities = [];
            foreach ($summary['lines'] as $line) {
                if (! $line['variant']->is_active || $line['variant']->trashed() || ! $line['variant']->product->isPurchasable()) {
                    throw new BusinessRuleException('Some items in your cart are no longer available. Please review your cart.');
                }
                $quantities[$line['variant']->id] = ($quantities[$line['variant']->id] ?? 0) + $line['item']->quantity;
            }

            $minimum = $this->settings->get('checkout.minimum_order', 0);
            if ($summary['subtotal'] < $minimum) {
                throw new BusinessRuleException('The minimum order is UGX '.number_format($minimum).'.');
            }

            $order = Order::create([
                'order_number' => $this->nextOrderNumber(),
                'user_id' => $user->id,
                'status' => OrderStatus::Pending,
                'payment_status' => $method->isOnline() ? OrderPaymentStatus::Unpaid : OrderPaymentStatus::Pending,
                'payment_method' => $method,
                'currency' => 'UGX',
                'subtotal' => $summary['subtotal'],
                'discount_total' => $summary['discount_total'],
                'delivery_fee' => $summary['delivery_fee'],
                'total' => $summary['total'],
                'contact_name' => $data['contact_name'] ?? $address->recipient_name,
                'contact_phone' => $data['contact_phone'] ?? $address->phone,
                'contact_email' => $user->email,
                'shipping_address' => $address->toSnapshot() + ['zone' => $zone->name],
                'delivery_zone_id' => $zone->id,
                'delivery_instructions' => $data['delivery_instructions'] ?? null,
                'reservation_expires_at' => $method->isOnline() ? now()->addMinutes(config('shop.reservation_minutes')) : null,
            ]);

            // Throws InsufficientStockException (rolls back everything) if anyone else got there first.
            $this->inventory->reserve($quantities, $order);

            foreach ($summary['lines'] as $line) {
                $v = $line['variant'];
                $order->items()->create([
                    'product_id' => $v->product_id,
                    'product_variant_id' => $v->id,
                    'product_name' => $v->product->name,
                    'variant_name' => $v->product->has_variants ? $v->displayName() : null,
                    'sku' => $v->sku,
                    'options' => $v->product->has_variants ? $v->options : null,
                    'image_url' => $v->product->primaryImage?->url,
                    'unit_price' => $line['price']['unit_price'],
                    'original_unit_price' => $v->basePrice(),
                    'quantity' => $line['item']->quantity,
                    'line_total' => $line['lineTotal'],
                ]);
            }

            $order->delivery()->create([
                'delivery_zone_id' => $zone->id,
                'recipient_name' => $address->recipient_name,
                'recipient_phone' => $address->phone,
                'address_text' => $address->toSingleLine(),
                'notes' => $data['delivery_instructions'] ?? null,
            ]);

            $order->statusHistory()->create(['to_status' => OrderStatus::Pending, 'note' => 'Order placed', 'changed_by' => $user->id]);

            // Cash on delivery: no online payment to wait for, so the stock is sold now.
            if (! $method->isOnline()) {
                $this->inventory->commit($order);
                $order->update(['stock_committed' => true]);
            }

            $this->carts->clear($summary['cart']);

            return $order;
        });

        $this->orders->notifyPlaced($order);

        return $order->fresh(['items', 'delivery', 'statusHistory']);
    }

    private function nextOrderNumber(): string
    {
        do {
            $number = 'RF-'.now()->format('ymd').'-'.strtoupper(Str::random(5));
        } while (Order::where('order_number', $number)->exists());

        return $number;
    }
}
