<?php

namespace Database\Seeders;

use App\Enums\UserRole;
use App\Models\Category;
use App\Models\Collection;
use App\Models\DeliveryZone;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

/**
 * The starting structure the owner then edits in the dashboard: top-level categories,
 * the collections the home screen expects, starter delivery areas, and the owner login.
 * Safe to run more than once.
 */
class StoreSetupSeeder extends Seeder
{
    public function run(): void
    {
        foreach (['Fashion', 'Accessories', 'Beauty', 'Lifestyle'] as $i => $name) {
            Category::firstOrCreate(['slug' => Str::slug($name)], ['name' => $name, 'sort_order' => $i, 'is_active' => true]);
        }

        $collections = [
            ['New Arrivals', true], ['Trending Finds', true], ['Best Sellers', true],
            ['Under UGX 50,000', true], ['Holiday Collection', false], ['Exclusive Finds', false],
        ];
        foreach ($collections as $i => [$name, $featured]) {
            Collection::firstOrCreate(['slug' => Str::slug($name)], ['name' => $name, 'sort_order' => $i, 'is_featured' => $featured, 'is_published' => true]);
        }

        // Starter fees: placeholders for the owner to correct in Settings → Delivery areas.
        $zones = [
            ['Kampala Central', 5000, 'Same day'], ['Greater Kampala (Wakiso, Mukono, Entebbe)', 10000, '1–2 days'],
            ['Upcountry (via bus/courier)', 15000, '2–4 days'],
        ];
        foreach ($zones as $i => [$name, $fee, $eta]) {
            DeliveryZone::firstOrCreate(['name' => $name], ['fee' => $fee, 'estimated_delivery' => $eta, 'sort_order' => $i, 'is_active' => true]);
        }

        $email = env('ADMIN_EMAIL');
        $password = env('ADMIN_PASSWORD');
        if ($email && $password && ! User::where('email', $email)->exists()) {
            $owner = new User(['name' => env('ADMIN_NAME', 'Store Owner'), 'email' => $email, 'password' => $password]);
            $owner->forceFill(['role' => UserRole::Admin, 'is_active' => true, 'email_verified_at' => now()])->save();
            $this->command?->info("Owner account created for {$email}. Remove ADMIN_PASSWORD from .env now.");
        } elseif (! $email) {
            $this->command?->warn('No ADMIN_EMAIL/ADMIN_PASSWORD set: create the owner with `php artisan store:create-admin`.');
        }
    }
}
