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

Artisan::command('store:create-admin {email} {--name=Store Owner}', function (string $email) {
    $password = $this->secret('Password (min 10 characters, letters and numbers)');
    if (strlen((string) $password) < 10 || ! preg_match('/[A-Za-z]/', $password) || ! preg_match('/\d/', $password)) {
        return $this->error('Password too weak.');
    }
    $user = \App\Models\User::firstOrNew(['email' => $email]);
    $user->fill(['name' => $user->name ?: $this->option('name'), 'password' => $password]);
    $user->forceFill(['role' => \App\Enums\UserRole::Admin, 'is_active' => true, 'email_verified_at' => now()])->save();
    $this->info("Admin {$email} is ready. Sign in at ".url(config('shop.admin_path')));
})->purpose('Create or promote the store owner account');
