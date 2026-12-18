<?php

namespace Database\Factories;

use App\Enums\ProductStatus;
use App\Models\Category;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Services\InventoryService;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

class ProductFactory extends Factory
{
    public function definition(): array
    {
        return [
            'category_id' => Category::factory(),
            'name' => ucfirst(fake()->unique()->words(3, true)),
            'short_description' => fake()->sentence(),
            'description' => fake()->paragraph(),
            'price' => fake()->numberBetween(10, 300) * 1000,
            'status' => ProductStatus::Published,
            'published_at' => now()->subDay(),
        ];
    }

    public function draft(): static
    {
        return $this->state(fn () => ['status' => ProductStatus::Draft, 'published_at' => null]);
    }

    /** A product without options: one default variant holding $stock units. */
    public function withStock(int $stock = 10): static
    {
        return $this->afterCreating(function (Product $p) use ($stock) {
            $v = $p->variants()->create(['sku' => 'SKU-'.Str::upper(Str::random(8)), 'is_default' => true]);
            if ($stock > 0) {
                app(InventoryService::class)->receive($v, $stock, null, 'factory');
            }
        });
    }

    /** A product with Size options, each with $stock units. */
    public function withSizes(array $sizes = ['S', 'M', 'L'], int $stock = 5): static
    {
        return $this->state(fn () => ['has_variants' => true, 'option_names' => ['Size']])
            ->afterCreating(function (Product $p) use ($sizes, $stock) {
                foreach ($sizes as $i => $size) {
                    $v = $p->variants()->create(['sku' => 'SKU-'.Str::upper(Str::random(8)), 'name' => $size, 'options' => ['Size' => $size], 'is_default' => $i === 0, 'sort_order' => $i]);
                    if ($stock > 0) {
                        app(InventoryService::class)->receive($v, $stock, null, 'factory');
                    }
                }
            });
    }

    public static function variantOf(Product $p): ProductVariant
    {
        return $p->variants()->orderBy('id')->first();
    }
}
