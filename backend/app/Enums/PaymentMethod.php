<?php

namespace App\Enums;

enum PaymentMethod: string
{
    case MtnMomo = 'mtn_momo';
    case AirtelMoney = 'airtel_money';
    case Card = 'card';
    case CashOnDelivery = 'cash_on_delivery';

    public function label(): string
    {
        return match ($this) {
            self::MtnMomo => 'MTN Mobile Money',
            self::AirtelMoney => 'Airtel Money',
            self::Card => 'Card',
            self::CashOnDelivery => 'Cash on delivery',
        };
    }

    public function isOnline(): bool
    {
        return $this !== self::CashOnDelivery;
    }

    public function isMobileMoney(): bool
    {
        return in_array($this, [self::MtnMomo, self::AirtelMoney], true);
    }
}
