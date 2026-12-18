<?php

namespace App\Services;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use App\Enums\PaymentStatus;
use App\Exceptions\BusinessRuleException;
use App\Models\Order;
use App\Models\User;
use App\Notifications\OrderPlaced;
use App\Notifications\OrderStatusUpdated;
use App\Notifications\PaymentStatusUpdated;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/** Order lifecycle: status transitions, cancellation, payment outcome, expiry. */
class OrderService
{
    public function __construct(private InventoryService $inventory, private ActivityLogger $activity) {}

    public function transition(Order $order, OrderStatus $to, ?User $by = null, ?string $note = null): Order
    {
        if ($to === OrderStatus::Cancelled) {
            return $this->cancel($order, $note ?? 'Cancelled by the store', $by);
        }

        $order = DB::transaction(function () use ($order, $to, $by, $note) {
            /** @var Order $order */
            $order = Order::lockForUpdate()->findOrFail($order->id);
            $from = $order->status;
            if (! $from->canTransitionTo($to)) {
                throw new BusinessRuleException("An order that is {$from->label()} cannot be moved to {$to->label()}.");
            }
            if ($to === OrderStatus::Confirmed && $order->payment_method->isOnline() && $order->payment_status !== OrderPaymentStatus::Paid) {
                throw new BusinessRuleException('This order cannot be confirmed until its online payment is verified.');
            }

            $order->status = $to;
            $order->save();
            $order->statusHistory()->create(['from_status' => $from, 'to_status' => $to, 'note' => $note, 'changed_by' => $by?->id]);

            if ($delivery = $order->delivery) {
                $delivery->status = $to->value;
                if ($to === OrderStatus::Shipped) {
                    $delivery->dispatched_at ??= now();
                }
                if ($to === OrderStatus::Delivered) {
                    $delivery->delivered_at = now();
                }
                $delivery->save();
            }

            // Cash on delivery is collected on delivery.
            if ($to === OrderStatus::Delivered && ! $order->payment_method->isOnline() && $order->payment_status !== OrderPaymentStatus::Paid) {
                $order->update(['payment_status' => OrderPaymentStatus::Paid, 'paid_at' => now()]);
            }
            if ($to === OrderStatus::Delivered) {
                foreach ($order->items as $item) {
                    $item->product?->increment('sales_count', $item->quantity);
                }
            }

            return $order;
        });

        if ($by) {
            $this->activity->log('order.status_changed', $order, "Order {$order->order_number} moved to {$to->label()}", ['note' => $note], $by);
        }
        $this->notify($order, fn () => new OrderStatusUpdated($order));

        return $order;
    }

    public function cancel(Order $order, string $reason, ?User $by = null): Order
    {
        $order = DB::transaction(function () use ($order, $reason, $by) {
            $order = Order::lockForUpdate()->findOrFail($order->id);
            if (! $order->status->canTransitionTo(OrderStatus::Cancelled)) {
                throw new BusinessRuleException("An order that is {$order->status->label()} cannot be cancelled.");
            }
            $from = $order->status;
            $order->stock_committed ? $this->inventory->restock($order, $by) : $this->inventory->release($order);

            $order->update([
                'status' => OrderStatus::Cancelled,
                'cancelled_at' => now(),
                'cancellation_reason' => $reason,
                'stock_committed' => false,
                'reservation_expires_at' => null,
            ]);
            $order->payments()->whereIn('status', [PaymentStatus::Pending->value, PaymentStatus::Processing->value])
                ->update(['status' => PaymentStatus::Cancelled->value, 'failure_reason' => 'Order cancelled']);
            $order->statusHistory()->create(['from_status' => $from, 'to_status' => OrderStatus::Cancelled, 'note' => $reason, 'changed_by' => $by?->id]);

            return $order;
        });

        if ($by?->isStaff()) {
            $this->activity->log('order.cancelled', $order, "Order {$order->order_number} cancelled", ['reason' => $reason], $by);
        }
        $this->notify($order, fn () => new OrderStatusUpdated($order));

        return $order;
    }

    /** Called only by PaymentService after the provider has confirmed the transaction. */
    public function markPaid(Order $order): Order
    {
        $order = DB::transaction(function () use ($order) {
            $order = Order::lockForUpdate()->findOrFail($order->id);
            if ($order->payment_status === OrderPaymentStatus::Paid) {
                return $order; // idempotent
            }
            $order->payment_status = OrderPaymentStatus::Paid;
            $order->paid_at = now();

            if ($order->status === OrderStatus::Cancelled) {
                // Money arrived after the reservation expired. Never silently lose it: flag for the owner.
                $order->save();
                $order->statusHistory()->create([
                    'from_status' => OrderStatus::Cancelled, 'to_status' => OrderStatus::Cancelled,
                    'note' => 'Payment was confirmed after this order had been cancelled. Refund the customer or re-create the order.',
                ]);
                Log::warning('Late payment on cancelled order', ['order' => $order->order_number]);

                return $order;
            }

            if (! $order->stock_committed) {
                $this->inventory->commit($order);
                $order->stock_committed = true;
            }
            $order->reservation_expires_at = null;
            $from = $order->status;
            if ($from === OrderStatus::Pending) {
                $order->status = OrderStatus::Confirmed;
                $order->statusHistory()->create(['from_status' => $from, 'to_status' => OrderStatus::Confirmed, 'note' => 'Payment received']);
            }
            $order->save();

            return $order;
        });

        $this->notify($order, fn () => new PaymentStatusUpdated($order, 'successful'));

        return $order;
    }

    public function markPaymentFailed(Order $order, ?string $reason = null): void
    {
        if ($order->payment_status !== OrderPaymentStatus::Paid) {
            $order->update(['payment_status' => OrderPaymentStatus::Failed]);
            $this->notify($order, fn () => new PaymentStatusUpdated($order, 'failed', $reason));
        }
    }

    /** Cancel online orders whose payment window closed; frees their reserved stock. */
    public function expireStaleReservations(): int
    {
        $count = 0;
        Order::where('status', OrderStatus::Pending->value)
            ->where('payment_status', '!=', OrderPaymentStatus::Paid->value)
            ->whereNotNull('reservation_expires_at')
            ->where('reservation_expires_at', '<', now())
            ->each(function (Order $order) use (&$count) {
                try {
                    $this->cancel($order, 'Payment was not completed in time');
                    $order->payments()->where('status', PaymentStatus::Cancelled->value)
                        ->update(['status' => PaymentStatus::Expired->value, 'failure_reason' => 'Payment window expired']);
                    $count++;
                } catch (\Throwable $e) {
                    Log::error('Failed to expire order', ['order' => $order->id, 'error' => $e->getMessage()]);
                }
            });

        return $count;
    }

    public function notifyPlaced(Order $order): void
    {
        $this->notify($order, fn () => new OrderPlaced($order));
    }

    private function notify(Order $order, callable $make): void
    {
        try {
            $order->user?->notify($make());
        } catch (\Throwable $e) {
            Log::error('Order notification failed', ['order' => $order->id, 'error' => $e->getMessage()]);
        }
    }
}
