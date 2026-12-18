<?php

namespace App\Payments\Data;

final class WebhookNotice
{
    public function __construct(
        public readonly string $eventId,
        public readonly ?string $reference,
    ) {}
}
