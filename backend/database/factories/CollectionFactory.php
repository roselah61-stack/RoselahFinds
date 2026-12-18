<?php

namespace Database\Factories;

use Illuminate\Database\Eloquent\Factories\Factory;

class CollectionFactory extends Factory
{
    public function definition(): array
    {
        return ['name' => ucfirst(fake()->unique()->words(2, true)), 'is_published' => true, 'is_featured' => false];
    }
}
