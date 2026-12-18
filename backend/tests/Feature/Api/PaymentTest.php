<?php

namespace Tests\Feature\Api;

use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\Payment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

/**
 * Flutterwave is faked at the HTTP level: these tests prove our verification rules,
 * not that real money moved. Sandbox verification still needs real test keys.
 */
class PaymentTest extends TestCase
{
    use RefreshDatabase;

    private const BASE = 'https://api.flutterwave.test/v3';

    private function placeOrder(int $price = 40000): Order
    {
        $user = $this->customer();
        $address = $this->addressFor($user, 0);
        $p = $this->product(5, ['price' => $price]);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);

        return Order::find($this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'mtn_momo'])->json('data.id'));
    }

    private array $verifyData = [];

    private bool $faked = false;

    /** Sets what the fake provider will answer on verification from now on. */
    private function fakeFlutterwave(array $verifyData): void
    {
        $this->verifyData = $verifyData;
        if ($this->faked) {
            return;
        }
        $this->faked = true;
        Http::fake([
            self::BASE.'/charges*' => Http::response(['status' => 'success', 'message' => 'Charge initiated', 'meta' => ['authorization' => ['redirect' => 'https://checkout.example/otp', 'mode' => 'redirect']]]),
            self::BASE.'/transactions/verify_by_reference*' => fn () => $this->verifyData
                ? Http::response(['status' => 'success', 'data' => $this->verifyData])
                : Http::response(['status' => 'error', 'message' => 'No transaction was found for this id', 'data' => null], 400),
        ]);
    }

    private function initiate(Order $order, string $key = 'key-12345678'): \Illuminate\Testing\TestResponse
    {
        return $this->postJson('/api/v1/payments/initiate', ['order_id' => $order->id, 'method' => 'mtn_momo', 'phone' => '0772123456', 'idempotency_key' => $key]);
    }

    public function test_initiation_sends_correct_charge_and_is_idempotent(): void
    {
        $order = $this->placeOrder();
        $this->fakeFlutterwave([]);

        $first = $this->initiate($order)->assertCreated()->assertJsonPath('data.status', 'processing')->assertJsonPath('data.redirect_url', 'https://checkout.example/otp');
        $this->initiate($order)->assertCreated()->assertJsonPath('data.id', $first->json('data.id'));
        $this->assertSame(1, Payment::count());

        Http::assertSent(fn ($req) => str_contains($req->url(), 'mobile_money_uganda')
            && $req['network'] === 'MTN' && $req['currency'] === 'UGX' && $req['amount'] === 40000 && $req['phone_number'] === '256772123456');
    }

    public function test_successful_verification_marks_order_paid_and_sells_stock(): void
    {
        $order = $this->placeOrder(40000);
        $this->fakeFlutterwave([]);
        $paymentId = $this->initiate($order)->json('data.id');
        $payment = Payment::find($paymentId);

        $this->fakeFlutterwave(['id' => 998877, 'tx_ref' => $payment->reference, 'status' => 'successful', 'amount' => 40000, 'currency' => 'UGX']);
        $this->getJson("/api/v1/payments/{$paymentId}")->assertOk()->assertJsonPath('data.status', 'successful');

        $order->refresh();
        $this->assertSame('paid', $order->payment_status->value);
        $this->assertSame(OrderStatus::Confirmed, $order->status);
        $inv = $order->items->first()->variant->inventory;
        $this->assertSame([4, 0], [$inv->quantity_on_hand, $inv->quantity_reserved]);
    }

    public function test_underpayment_is_rejected(): void
    {
        $order = $this->placeOrder(40000);
        $this->fakeFlutterwave([]);
        $payment = Payment::find($this->initiate($order)->json('data.id'));

        $this->fakeFlutterwave(['id' => 1, 'tx_ref' => $payment->reference, 'status' => 'successful', 'amount' => 100, 'currency' => 'UGX']);
        $this->getJson("/api/v1/payments/{$payment->id}")->assertJsonPath('data.status', 'failed');
        $this->assertNotSame('paid', $order->fresh()->payment_status->value);
    }

    public function test_wrong_currency_is_rejected(): void
    {
        $order = $this->placeOrder(40000);
        $this->fakeFlutterwave([]);
        $payment = Payment::find($this->initiate($order)->json('data.id'));

        $this->fakeFlutterwave(['id' => 1, 'tx_ref' => $payment->reference, 'status' => 'successful', 'amount' => 40000, 'currency' => 'USD']);
        $this->getJson("/api/v1/payments/{$payment->id}")->assertJsonPath('data.status', 'failed');
    }

    public function test_webhook_needs_valid_signature_and_still_verifies_with_provider(): void
    {
        $order = $this->placeOrder(40000);
        $this->fakeFlutterwave([]);
        $payment = Payment::find($this->initiate($order)->json('data.id'));

        // Forged webhook claiming success: rejected, order untouched.
        $body = ['event' => 'charge.completed', 'data' => ['id' => 555, 'tx_ref' => $payment->reference, 'status' => 'successful', 'amount' => 40000, 'currency' => 'UGX']];
        $this->postJson('/api/v1/payments/webhook/flutterwave', $body, ['verif-hash' => 'wrong'])->assertUnauthorized();
        $this->assertNotSame('paid', $order->fresh()->payment_status->value);

        // Signed webhook, but the provider says the charge failed: we believe the provider.
        $this->fakeFlutterwave(['id' => 555, 'tx_ref' => $payment->reference, 'status' => 'failed', 'amount' => 40000, 'currency' => 'UGX']);
        $this->postJson('/api/v1/payments/webhook/flutterwave', $body, ['verif-hash' => 'test-webhook-hash'])->assertOk();
        $this->assertSame('failed', $payment->fresh()->status->value);
        $this->assertNotSame('paid', $order->fresh()->payment_status->value);
    }

    public function test_duplicate_webhooks_are_processed_once(): void
    {
        $order = $this->placeOrder(40000);
        $this->fakeFlutterwave([]);
        $payment = Payment::find($this->initiate($order)->json('data.id'));
        $this->fakeFlutterwave(['id' => 777, 'tx_ref' => $payment->reference, 'status' => 'successful', 'amount' => 40000, 'currency' => 'UGX']);

        $body = ['event' => 'charge.completed', 'data' => ['id' => 777, 'tx_ref' => $payment->reference]];
        $this->postJson('/api/v1/payments/webhook/flutterwave', $body, ['verif-hash' => 'test-webhook-hash'])->assertOk();
        $this->postJson('/api/v1/payments/webhook/flutterwave', $body, ['verif-hash' => 'test-webhook-hash'])->assertOk();

        $this->assertSame('paid', $order->fresh()->payment_status->value);
        $this->assertSame(1, \App\Models\InventoryMovement::where('type', 'sale')->count());
    }

    public function test_cannot_pay_for_someone_elses_order(): void
    {
        $order = $this->placeOrder();
        $this->customer();
        $this->fakeFlutterwave([]);
        $this->initiate($order)->assertForbidden();
    }

    public function test_cash_on_delivery_cannot_be_initiated_online(): void
    {
        $order = $this->placeOrder();
        $this->postJson('/api/v1/payments/initiate', ['order_id' => $order->id, 'method' => 'cash_on_delivery', 'idempotency_key' => 'abcdefgh1'])->assertUnprocessable();
    }

    public function test_return_page_does_not_mark_anything_paid(): void
    {
        $order = $this->placeOrder();

        $this->get('/payments/complete?status=successful&tx_ref='.$order->order_number)
            ->assertOk()
            ->assertSee('Return to the');

        $this->assertNotSame('paid', $order->fresh()->payment_status->value);
    }
}
