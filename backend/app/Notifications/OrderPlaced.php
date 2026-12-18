<?php

namespace App\Notifications;

use App\Models\Order;

class OrderPlaced extends StoreNotification
{
    public function __construct(public Order $order) {}

    protected function type(): string { return 'order'; }
    protected function title(): string { return 'Order received'; }

    protected function body(): string
    {
        return $this->order->payment_method->isOnline()
            ? "We've received order {$this->order->order_number}. Complete your payment to confirm it."
            : "We've received order {$this->order->order_number}. We'll confirm it shortly.";
    }

    protected function data(): array
    {
        return ['order_id' => $this->order->id, 'order_number' => $this->order->order_number];
    }
}
