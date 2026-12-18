<?php

namespace App\Payments\Data;

final class InitiationResult
{
    public function __construct(
        public readonly bool $accepted,
        public readonly ?string $providerReference = null,
        public readonly ?string $redirectUrl = null,
        public readonly ?string $message = null,
        public readonly array $raw = [],
    ) {}
}
