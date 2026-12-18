<?php

namespace App\Payments\Contracts;

use App\Models\Payment;
use App\Payments\Data\InitiationResult;
use App\Payments\Data\VerificationResult;
use App\Payments\Data\WebhookNotice;
use Illuminate\Http\Request;

/**
 * A payment provider. Add a provider by implementing this interface and registering
 * it in config/payments.php; checkout and order code never change.
 */
interface PaymentGateway
{
    public function name(): string;

    /** True when credentials are present, so the method can be offered to customers. */
    public function isConfigured(): bool;

    /** @return string[] PaymentMethod values this gateway can take */
    public function supportedMethods(): array;

    /** Ask the provider to start collecting the payment (push prompt, hosted card page...). */
    public function initiate(Payment $payment): InitiationResult;

    /** Ask the provider, server to server, what really happened. The only source of truth. */
    public function verify(Payment $payment): VerificationResult;

    /** Check that a webhook really came from the provider. */
    public function verifyWebhookSignature(Request $request): bool;

    /** Pull our reference and the provider's event id out of a webhook body. */
    public function parseWebhook(Request $request): WebhookNotice;
}
