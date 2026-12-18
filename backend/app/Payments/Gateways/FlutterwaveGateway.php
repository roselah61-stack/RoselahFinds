<?php

namespace App\Payments\Gateways;

use App\Enums\PaymentMethod;
use App\Enums\PaymentStatus;
use App\Models\Payment;
use App\Payments\Contracts\PaymentGateway;
use App\Payments\Data\InitiationResult;
use App\Payments\Data\VerificationResult;
use App\Payments\Data\WebhookNotice;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;

/**
 * Flutterwave v3: MTN and Airtel Mobile Money Uganda (direct charge) and cards (hosted checkout).
 * Docs: https://developer.flutterwave.com/v3.0/docs/uganda
 */
class FlutterwaveGateway implements PaymentGateway
{
    public function __construct(private array $config) {}

    public function name(): string
    {
        return 'flutterwave';
    }

    public function isConfigured(): bool
    {
        return filled($this->config['secret_key'] ?? null) && filled($this->config['webhook_hash'] ?? null);
    }

    public function supportedMethods(): array
    {
        return [PaymentMethod::MtnMomo->value, PaymentMethod::AirtelMoney->value, PaymentMethod::Card->value];
    }

    public function initiate(Payment $payment): InitiationResult
    {
        $order = $payment->order;
        $customer = [
            'email' => $order->contact_email ?: $order->user->email,
            'phonenumber' => $payment->phone ?? $order->contact_phone,
            'name' => $order->contact_name,
        ];

        if ($payment->method === PaymentMethod::Card) {
            $res = $this->http()->post('/payments', [
                'tx_ref' => $payment->reference,
                'amount' => $payment->amount,
                'currency' => $payment->currency,
                'redirect_url' => $this->config['redirect_url'],
                'payment_options' => 'card',
                'customer' => $customer,
                'customizations' => ['title' => config('app.name'), 'description' => "Order {$order->order_number}"],
                'meta' => ['order_number' => $order->order_number],
            ]);
            $body = $res->json() ?? [];

            return new InitiationResult(
                accepted: $res->successful() && ($body['status'] ?? null) === 'success',
                redirectUrl: $body['data']['link'] ?? null,
                message: $body['message'] ?? null,
                raw: $body,
            );
        }

        $res = $this->http()->post('/charges?type=mobile_money_uganda', [
            'tx_ref' => $payment->reference,
            'amount' => $payment->amount,
            'currency' => $payment->currency,
            'network' => $payment->method === PaymentMethod::MtnMomo ? 'MTN' : 'AIRTEL',
            'phone_number' => $this->normalisePhone($payment->phone ?? $order->contact_phone),
            'email' => $customer['email'],
            'fullname' => $customer['name'],
            'meta' => ['order_number' => $order->order_number],
        ]);
        $body = $res->json() ?? [];

        return new InitiationResult(
            accepted: $res->successful() && ($body['status'] ?? null) === 'success',
            providerReference: isset($body['data']['id']) ? (string) $body['data']['id'] : null,
            redirectUrl: $body['meta']['authorization']['redirect'] ?? null,
            message: $body['message'] ?? null,
            raw: $body,
        );
    }

    public function verify(Payment $payment): VerificationResult
    {
        $res = $this->http()->get('/transactions/verify_by_reference', ['tx_ref' => $payment->reference]);
        $body = $res->json() ?? [];
        $data = $body['data'] ?? [];

        if (! $res->successful() || ($body['status'] ?? null) !== 'success' || ! $data) {
            // "No transaction was found" means the customer has not finished yet.
            return new VerificationResult(PaymentStatus::Pending, message: $body['message'] ?? 'Not yet confirmed', raw: $body);
        }

        $status = match (strtolower((string) ($data['status'] ?? ''))) {
            'successful' => PaymentStatus::Successful,
            'failed' => PaymentStatus::Failed,
            'cancelled' => PaymentStatus::Cancelled,
            default => PaymentStatus::Processing,
        };

        return new VerificationResult(
            status: $status,
            amount: isset($data['amount']) ? (int) round((float) $data['amount']) : null,
            currency: $data['currency'] ?? null,
            reference: $data['tx_ref'] ?? null,
            providerReference: isset($data['id']) ? (string) $data['id'] : null,
            message: $data['processor_response'] ?? ($body['message'] ?? null),
            raw: $body,
        );
    }

    public function verifyWebhookSignature(Request $request): bool
    {
        $expected = (string) ($this->config['webhook_hash'] ?? '');
        $given = (string) $request->header('verif-hash', '');

        return $expected !== '' && hash_equals($expected, $given);
    }

    public function parseWebhook(Request $request): WebhookNotice
    {
        $data = $request->input('data', []);

        return new WebhookNotice(
            eventId: (string) ($data['id'] ?? $request->input('id') ?? sha1($request->getContent())),
            reference: $data['tx_ref'] ?? $data['txRef'] ?? $request->input('txRef'),
        );
    }

    private function http(): PendingRequest
    {
        return Http::baseUrl(rtrim($this->config['base_url'], '/'))
            ->withToken($this->config['secret_key'])
            ->acceptJson()->asJson()
            ->timeout(30)->retry(2, 500, throw: false);
    }

    /** Flutterwave expects 2567XXXXXXXX for Uganda. */
    private function normalisePhone(string $phone): string
    {
        $digits = preg_replace('/\D+/', '', $phone);
        if (str_starts_with($digits, '0')) {
            $digits = '256'.substr($digits, 1);
        }

        return $digits;
    }
}
