<?php

use App\Services\OrderService;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('orders:expire-reservations', function (OrderService $orders) {
    $n = $orders->expireStaleReservations();
    $this->info("Cancelled {$n} unpaid order(s) and released their stock.");
})->purpose('Cancel unpaid online orders whose payment window closed');

Schedule::command('orders:expire-reservations')->everyFiveMinutes()->withoutOverlapping();
Schedule::command('sanctum:prune-expired --hours=24')->daily();
Schedule::command('queue:prune-failed --hours=168')->daily();
