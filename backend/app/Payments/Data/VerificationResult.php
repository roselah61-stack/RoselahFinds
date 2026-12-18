<?php

namespace App\Payments\Data;

use App\Enums\PaymentStatus;

final class VerificationResult
{
    public function __construct(
        public readonly PaymentStatus $status,
        public readonly ?int $amount = null,
        public readonly ?string $currency = null,
        public readonly ?string $reference = null,
        public readonly ?string $providerReference = null,
        public readonly ?string $message = null,
        public readonly array $raw = [],
    ) {}
}
