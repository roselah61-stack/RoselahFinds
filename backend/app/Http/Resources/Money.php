<?php

namespace App\Http\Resources;

/** Integer UGX plus a display string ("UGX 85,000") so the app never formats money itself wrongly. */
final class Money
{
    public static function make(?int $amount): ?array
    {
        return $amount === null ? null : ['amount' => $amount, 'currency' => 'UGX', 'formatted' => 'UGX '.number_format($amount)];
    }
}
