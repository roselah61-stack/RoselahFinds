<?php

return [
    // Which gateway takes each payment method. Change the mapping to move a method
    // to another provider (e.g. a future "pesapal" gateway) without touching checkout.
    'methods' => [
        'mtn_momo' => env('PAYMENTS_MTN_GATEWAY', 'flutterwave'),
        'airtel_money' => env('PAYMENTS_AIRTEL_GATEWAY', 'flutterwave'),
        'card' => env('PAYMENTS_CARD_GATEWAY', 'flutterwave'),
    ],

    'gateways' => [
        'flutterwave' => [
            'driver' => 'flutterwave',
            'base_url' => env('FLUTTERWAVE_BASE_URL', 'https://api.flutterwave.com/v3'),
            'secret_key' => env('FLUTTERWAVE_SECRET_KEY'),
            'public_key' => env('FLUTTERWAVE_PUBLIC_KEY'),
            'webhook_hash' => env('FLUTTERWAVE_WEBHOOK_HASH'),
            // Where Flutterwave sends the customer after the hosted page. The app closes its browser on this URL.
            'redirect_url' => env('FLUTTERWAVE_REDIRECT_URL', env('APP_URL').'/payments/complete'),
        ],
    ],
];
