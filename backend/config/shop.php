<?php

return [
    // Minutes an unpaid online order holds its stock before it is cancelled.
    'reservation_minutes' => (int) env('SHOP_RESERVATION_MINUTES', 30),
    'admin_path' => env('ADMIN_PATH', 'admin'),
];
