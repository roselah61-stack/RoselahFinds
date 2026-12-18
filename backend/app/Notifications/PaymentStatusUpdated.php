<?php

namespace App\Notifications;

use App\Models\Order;

class PaymentStatusUpdated extends StoreNotification
{
    public function __construct(public Order $order, public string $outcome, public ?string $reason = null) {}

    protected function type(): string { return 'payment'; }

    protected function title(): string
    {
        return $this->outcome === 'successful' ? 'Payment received' : 'Payment not completed';
    }

    protected function body(): string
    {
        return $this->outcome === 'successful'
            ? 'We received UGX '.number_format($this->order->total)." for order {$this->order->order_number}."
            : "Your payment for order {$this->order->order_number} did not go through. You can try again from My Orders.";
    }

    protected function data(): array
    {
        return ['order_id' => $this->order->id, 'order_number' => $this->order->order_number, 'outcome' => $this->outcome];
    }
}
