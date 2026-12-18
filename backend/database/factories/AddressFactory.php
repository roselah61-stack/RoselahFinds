<?php

namespace Database\Factories;

use App\Models\DeliveryZone;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

class AddressFactory extends Factory
{
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'delivery_zone_id' => DeliveryZone::factory(),
            'recipient_name' => fake()->name(),
            'phone' => '0772'.fake()->numerify('######'),
            'city' => 'Kampala',
            'area' => 'Ntinda',
            'street' => 'Plot '.fake()->numberBetween(1, 200),
            'is_default' => true,
        ];
    }
}
