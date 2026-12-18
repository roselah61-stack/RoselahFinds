<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * Production-safe: store structure and the owner account only.
     * Demo products are separate (DemoCatalogueSeeder) and refuse to run in production.
     */
    public function run(): void
    {
        $this->call(StoreSetupSeeder::class);
    }
}
