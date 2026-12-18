<?php

namespace App\Payments;

use App\Payments\Contracts\PaymentGateway;
use App\Payments\Gateways\FlutterwaveGateway;
use InvalidArgumentException;

class PaymentGatewayManager
{
    /** @var array<string, PaymentGateway> */
    private array $resolved = [];

    public function gateway(string $name): PaymentGateway
    {
        return $this->resolved[$name] ??= match (config("payments.gateways.{$name}.driver")) {
            'flutterwave' => new FlutterwaveGateway(config("payments.gateways.{$name}")),
            default => throw new InvalidArgumentException("Unknown payment gateway [{$name}]."),
        };
    }

    /** The configured gateway for a payment method, e.g. mtn_momo => flutterwave. */
    public function forMethod(string $method): PaymentGateway
    {
        $name = config("payments.methods.{$method}");
        if (! $name) {
            throw new InvalidArgumentException("No gateway configured for [{$method}].");
        }

        return $this->gateway($name);
    }

    public function supports(string $method): bool
    {
        try {
            $gw = $this->forMethod($method);

            return $gw->isConfigured() && in_array($method, $gw->supportedMethods(), true);
        } catch (InvalidArgumentException) {
            return false;
        }
    }

    /** Swap in a fake gateway (tests). */
    public function extend(string $name, PaymentGateway $gateway): void
    {
        $this->resolved[$name] = $gateway;
    }
}
