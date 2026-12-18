<?php

namespace Tests;

use App\Models\Address;
use App\Models\DeliveryZone;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use Laravel\Sanctum\Sanctum;

abstract class TestCase extends BaseTestCase
{
    protected function customer(array $attrs = []): User
    {
        $user = User::factory()->create($attrs);
        Sanctum::actingAs($user, ['customer']);

        return $user;
    }

    protected function addressFor(User $user, int $fee = 5000): Address
    {
        return Address::factory()->for($user)->for(DeliveryZone::factory()->state(['fee' => $fee]))->create();
    }

    protected function product(int $stock = 10, array $attrs = []): Product
    {
        return Product::factory()->withStock($stock)->create($attrs);
    }
}
