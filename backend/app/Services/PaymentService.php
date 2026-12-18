<?php

namespace App\Services;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Enums\PaymentStatus;
use App\Exceptions\BusinessRuleException;
use App\Models\Order;
use App\Models\Payment;
use App\Models\PaymentWebhookEvent;
use App\Models\User;
use App\Payments\PaymentGatewayManager;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

/**
 * Payment rules:
 *  - An order is only marked paid after a server-to-server verification with the provider
 *    that matches our reference, the order total and UGX. Webhooks and app callbacks only
 *    trigger that verification; their content is never trusted on its own.
 *  - Initiation is idempotent per (order, idempotency key); processing is idempotent per payment.
 */
class PaymentService
{
    public function __construct(private PaymentGatewayManager $gateways, private OrderService $orders, private ActivityLogger $activity) {}

    public function initiate(Order $order, PaymentMethod $method, ?string $phone, string $idempotencyKey): Payment
    {
        if (! $method->isOnline()) {
            throw new BusinessRuleException('Cash on delivery orders do not need an online payment.');
        }
        if (! $this->gateways->supports($method->value)) {
            throw new BusinessRuleException('This payment method is not available right now.');
        }
        if ($method->isMobileMoney() && blank($phone)) {
            throw new BusinessRuleException('Enter the mobile money number to charge.', ['phone' => ['A phone number is required.']]);
        }

        $scopedKey = "{$order->id}:{$idempotencyKey}";
        if ($existing = Payment::where('idempotency_key', $scopedKey)->first()) {
            return $existing; // same request retried: no second charge
        }

        $payment = DB::transaction(function () use ($order, $method, $phone, $scopedKey) {
            $order = Order::lockForUpdate()->findOrFail($order->id);
            if ($order->payment_status === OrderPaymentStatus::Paid) {
                throw new BusinessRuleException('This order has already been paid.');
            }
            if ($order->status !== OrderStatus::Pending) {
                throw new BusinessRuleException('This order can no longer be paid. It is '.$order->status->label().'.');
            }
            if ($order->payments()->whereIn('status', [PaymentStatus::Pending->value, PaymentStatus::Processing->value])->where('created_at', '>', now()->subMinutes(2))->exists()) {
                throw new BusinessRuleException('A payment for this order is already in progress. Check your phone, or try again in two minutes.');
            }
            // A new attempt replaces any older unfinished one.
            $order->payments()->whereIn('status', [PaymentStatus::Pending->value, PaymentStatus::Processing->value])
                ->update(['status' => PaymentStatus::Cancelled->value, 'failure_reason' => 'Replaced by a new attempt']);

            $gateway = $this->gateways->forMethod($method->value);
            $payment = $order->payments()->create([
                'provider' => $gateway->name(),
                'method' => $method,
                'reference' => $order->order_number.'-'.strtoupper(Str::random(6)),
                'idempotency_key' => $scopedKey,
                'amount' => $order->total,
                'currency' => $order->currency,
                'status' => PaymentStatus::Pending,
                'phone' => $phone,
            ]);
            $order->update([
                'payment_method' => $method,
                'payment_status' => OrderPaymentStatus::Pending,
                // Give the customer a full window for each fresh attempt.
                'reservation_expires_at' => now()->addMinutes(config('shop.reservation_minutes')),
            ]);

            return $payment;
        });

        try {
            $result = $this->gateways->forMethod($method->value)->initiate($payment->load('order.user'));
        } catch (\Throwable $e) {
            Log::error('Payment initiation error', ['payment' => $payment->reference, 'error' => $e->getMessage()]);
            $payment->update(['status' => PaymentStatus::Failed, 'failure_reason' => 'Could not reach the payment provider']);
            throw new BusinessRuleException('We could not reach the payment provider. Please try again.');
        }

        $payment->update([
            'status' => $result->accepted ? PaymentStatus::Processing : PaymentStatus::Failed,
            'provider_reference' => $result->providerReference,
            'redirect_url' => $result->redirectUrl,
            'failure_reason' => $result->accepted ? null : ($result->message ?? 'The provider declined the request'),
            'provider_response' => $result->raw,
        ]);

        return $payment->fresh();
    }

    /** Ask the provider for the real status and apply it. Safe to call any number of times. */
    public function refresh(Payment $payment): Payment
    {
        if ($payment->status->isFinal() || $payment->method === PaymentMethod::CashOnDelivery) {
            return $payment;
        }

        $result = $this->gateways->gateway($payment->provider)->verify($payment);

        return DB::transaction(function () use ($payment, $result) {
            /** @var Payment $payment */
            $payment = Payment::lockForUpdate()->findOrFail($payment->id);
            if ($payment->status->isFinal()) {
                return $payment; // another worker got here first
            }

            $payment->provider_response = $result->raw;
            if ($result->providerReference) {
                $payment->provider_reference = $result->providerReference;
            }

            if ($result->status === PaymentStatus::Successful) {
                $mismatch = match (true) {
                    $result->reference !== $payment->reference => 'Reference does not match',
                    $result->currency !== $payment->currency => 'Currency does not match',
                    $result->amount === null || $result->amount < $payment->amount => 'Amount paid is less than the order total',
                    default => null,
                };
                if ($mismatch) {
                    $payment->status = PaymentStatus::Failed;
                    $payment->failure_reason = "Verification failed: {$mismatch}";
                    $payment->save();
                    Log::alert('Payment verification mismatch', ['payment' => $payment->reference, 'reason' => $mismatch]);

                    return $payment;
                }
                $payment->status = PaymentStatus::Successful;
                $payment->verified_at = now();
                $payment->failure_reason = null;
                $payment->save();
                $this->orders->markPaid($payment->order);

                return $payment;
            }

            if (in_array($result->status, [PaymentStatus::Failed, PaymentStatus::Cancelled], true)) {
                $payment->status = $result->status;
                $payment->failure_reason = $result->message ?? 'Payment was not completed';
                $payment->save();
                $this->orders->markPaymentFailed($payment->order, $payment->failure_reason);

                return $payment;
            }

            $payment->save();

            return $payment;
        });
    }

    /** Store the webhook, then verify with the provider. Returns false for a bad signature. */
    public function handleWebhook(string $provider, Request $request): bool
    {
        $gateway = $this->gateways->gateway($provider);
        $valid = $gateway->verifyWebhookSignature($request);
        $notice = $gateway->parseWebhook($request);

        $event = PaymentWebhookEvent::firstOrCreate(
            ['provider' => $provider, 'event_id' => $notice->eventId],
            ['reference' => $notice->reference, 'payload' => $request->all(), 'signature_valid' => $valid],
        );

        if (! $valid) {
            Log::warning('Rejected payment webhook with a bad signature', ['provider' => $provider]);

            return false;
        }
        if ($event->processed_at) {
            return true; // duplicate delivery
        }

        $payment = $notice->reference ? Payment::where('reference', $notice->reference)->where('provider', $provider)->first() : null;
        if (! $payment) {
            $event->update(['processed_at' => now(), 'result' => 'unknown reference']);

            return true;
        }

        $payment = $this->refresh($payment);
        $event->update(['processed_at' => now(), 'result' => $payment->status->value]);

        return true;
    }

    /**
     * Admin reconciliation: re-checks with the provider and records who asked and why.
     * There is deliberately no way to force an online payment to "successful".
     */
    public function reconcile(Payment $payment, User $admin, string $note): Payment
    {
        $before = $payment->status;
        $payment = $this->refresh($payment);
        $payment->update(['reconciled_by' => $admin->id, 'reconciliation_note' => $note]);
        $this->activity->log('payment.reconciled', $payment, "Re-verified payment {$payment->reference}", [
            'before' => $before->value, 'after' => $payment->status->value, 'note' => $note,
        ], $admin);

        return $payment;
    }

    /** Cash collected on delivery, confirmed by staff. Audited. */
    public function recordCashCollected(Order $order, User $admin, ?string $note = null): void
    {
        if ($order->payment_method !== PaymentMethod::CashOnDelivery || $order->payment_status === OrderPaymentStatus::Paid) {
            return;
        }
        DB::transaction(function () use ($order, $admin, $note) {
            $order->payments()->create([
                'provider' => 'cash',
                'method' => PaymentMethod::CashOnDelivery,
                'reference' => $order->order_number.'-CASH',
                'idempotency_key' => "{$order->id}:cash",
                'amount' => $order->total,
                'currency' => $order->currency,
                'status' => PaymentStatus::Successful,
                'verified_at' => now(),
                'reconciled_by' => $admin->id,
                'reconciliation_note' => $note ?? 'Cash collected on delivery',
            ]);
            $order->update(['payment_status' => OrderPaymentStatus::Paid, 'paid_at' => now()]);
        });
        $this->activity->log('payment.cash_collected', $order, "Cash collected for {$order->order_number}", ['amount' => $order->total, 'note' => $note], $admin);
    }
}
