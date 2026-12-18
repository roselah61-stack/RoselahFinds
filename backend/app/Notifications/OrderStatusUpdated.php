<?php

namespace App\Notifications;

use App\Enums\OrderStatus;
use App\Models\Order;

class OrderStatusUpdated extends StoreNotification
{
    public function __construct(public Order $order) {}

    protected function type(): string { return 'order'; }

    protected function title(): string
    {
        return 'Order '.$this->order->status->label();
    }

    protected function body(): string
    {
        $n = $this->order->order_number;

        return match ($this->order->status) {
            OrderStatus::Confirmed => "Your order {$n} is confirmed.",
            OrderStatus::Processing => "We're preparing your order {$n}.",
            OrderStatus::ReadyForDelivery => "Your order {$n} is packed and ready for delivery.",
            OrderStatus::Shipped => "Your order {$n} is on its way.",
            OrderStatus::Delivered => "Your order {$n} has been delivered. Enjoy your finds!",
            OrderStatus::Cancelled => "Your order {$n} was cancelled. ".($this->order->cancellation_reason ?? ''),
            default => "Your order {$n} has been updated.",
        };
    }

    protected function data(): array
    {
        return ['order_id' => $this->order->id, 'order_number' => $this->order->order_number, 'status' => $this->order->status->value];
    }
}
