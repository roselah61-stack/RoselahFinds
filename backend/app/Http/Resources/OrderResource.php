<?php

namespace App\Http\Resources;

use App\Enums\OrderStatus;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class OrderResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $latestPayment = $this->relationLoaded('payments') ? $this->payments->first() : null;

        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $this->status->value,
            'status_label' => $this->status->label(),
            'is_active' => $this->status->isActive(),
            'payment_status' => $this->payment_status->value,
            'payment_method' => $this->payment_method->value,
            'payment_method_label' => $this->payment_method->label(),
            'can_pay' => $this->isAwaitingOnlinePayment(),
            'pay_before' => $this->reservation_expires_at?->toIso8601String(),
            'subtotal' => Money::make($this->subtotal),
            'discount_total' => Money::make($this->discount_total),
            'delivery_fee' => Money::make($this->delivery_fee),
            'total' => Money::make($this->total),
            'item_count' => $this->whenLoaded('items', fn () => $this->items->sum('quantity'), $this->items_count ?? null),
            'preview_image' => $this->whenLoaded('items', fn () => Media::url($this->items->first()?->image_url)),
            'contact' => ['name' => $this->contact_name, 'phone' => $this->contact_phone, 'email' => $this->contact_email],
            'shipping_address' => $this->shipping_address,
            'delivery_instructions' => $this->delivery_instructions,
            'items' => $this->whenLoaded('items', fn () => $this->items->map(fn ($i) => [
                'id' => $i->id,
                'product_id' => $i->product_id,
                'product_slug' => $i->product?->slug,
                'name' => $i->product_name,
                'variant' => $i->variant_name,
                'sku' => $i->sku,
                'options' => $i->options,
                'image_url' => Media::url($i->image_url),
                'unit_price' => Money::make($i->unit_price),
                'quantity' => $i->quantity,
                'line_total' => Money::make($i->line_total),
            ])),
            'timeline' => $this->whenLoaded('statusHistory', fn () => $this->timeline()),
            'delivery' => $this->whenLoaded('delivery', fn () => $this->delivery ? [
                'status' => $this->delivery->status,
                'courier_name' => $this->delivery->courier_name,
                'courier_phone' => $this->delivery->courier_phone,
                'tracking_number' => $this->delivery->tracking_number,
                'scheduled_for' => $this->delivery->scheduled_for?->toIso8601String(),
                'delivered_at' => $this->delivery->delivered_at?->toIso8601String(),
            ] : null),
            'latest_payment' => $latestPayment ? new PaymentResource($latestPayment) : null,
            'cancellation_reason' => $this->cancellation_reason,
            'placed_at' => $this->created_at->toIso8601String(),
        ];
    }

    /** Progress steps for the tracking screen, with the time each was reached. */
    private function timeline(): array
    {
        $reached = $this->statusHistory->keyBy(fn ($h) => $h->to_status->value);
        $steps = [OrderStatus::Pending, OrderStatus::Confirmed, OrderStatus::Processing, OrderStatus::ReadyForDelivery, OrderStatus::Shipped, OrderStatus::Delivered];
        $currentIndex = array_search($this->status, $steps, true);

        $out = array_map(fn (OrderStatus $s, int $i) => [
            'status' => $s->value,
            'label' => $s === OrderStatus::Pending ? 'Order placed' : $s->label(),
            'reached_at' => $reached->get($s->value)?->created_at?->toIso8601String(),
            'done' => $currentIndex !== false && $i <= $currentIndex,
            'note' => $reached->get($s->value)?->note,
        ], $steps, array_keys($steps));

        if ($this->status === OrderStatus::Cancelled) {
            $out = array_values(array_filter($out, fn ($s) => $s['reached_at']));
            $out[] = ['status' => 'cancelled', 'label' => 'Cancelled', 'reached_at' => $this->cancelled_at?->toIso8601String(), 'done' => true, 'note' => $this->cancellation_reason];
        }

        return $out;
    }
}
