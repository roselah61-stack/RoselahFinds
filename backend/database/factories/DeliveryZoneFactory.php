<?php

namespace Database\Factories;

use Illuminate\Database\Eloquent\Factories\Factory;

class DeliveryZoneFactory extends Factory
{
    public function definition(): array
    {
        return ['name' => fake()->unique()->city(), 'fee' => 5000, 'estimated_delivery' => 'Same day', 'is_active' => true];
    }
}
