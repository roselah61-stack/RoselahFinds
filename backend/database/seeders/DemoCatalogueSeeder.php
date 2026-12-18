<?php

namespace Database\Seeders;

use App\Enums\ProductStatus;
use App\Models\Banner;
use App\Models\Category;
use App\Models\Collection;
use App\Models\Product;
use App\Services\InventoryService;
use App\Support\Media;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

/**
 * Sample products built from the Stitch design mock-ups, so the app can be tried end to end
 * on a developer machine. NOT the real catalogue: the owner adds real products in the dashboard.
 *   php artisan db:seed --class=DemoCatalogueSeeder
 */
class DemoCatalogueSeeder extends Seeder
{
    public function run(InventoryService $inventory): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('Demo data must not be loaded in production.');
        }
        $this->call(StoreSetupSeeder::class);

        $img = function (string $name): string {
            $path = "demo/{$name}.jpg";
            Storage::disk(Media::disk())->put($path, file_get_contents(__DIR__."/demo-images/{$name}.jpg"));

            return $path;
        };

        $cat = fn (string $slug) => Category::where('slug', $slug)->value('id');
        $col = fn (string $slug) => Collection::where('slug', $slug)->first();

        $items = [
            ['Classic Everyday Bag', 'accessories', 85000, 105000, 'everyday-bag', 'Structured pebbled vegan leather crossbody bag with brushed gold clasp, adjustable strap and an inner zip pocket.', ['Colour' => ['Coral', 'Sage', 'Cream']], 7, ['new-arrivals', 'trending-finds']],
            ['Sage Belted Linen Dress', 'fashion', 110000, 130000, 'linen-dress', 'Breathable midi linen dress with a self-tie belt, made for warm Kampala afternoons.', ['Size' => ['S', 'M', 'L']], 4, ['new-arrivals', 'best-sellers']],
            ['Coral Heel Sandals', 'fashion', 95000, null, 'heel-sandals', 'Block-heel sandals in coral suede with a cushioned footbed.', ['Size' => ['37', '38', '39', '40']], 3, ['trending-finds']],
            ['Tortoise Sunnies', 'accessories', 45000, null, 'tortoise-shades', 'Retro tortoiseshell sunglasses with UV400 lenses.', [], 12, ['trending-finds', 'under-ugx-50000']],
            ['Botanical Glow Serum', 'beauty', 48000, null, 'glow-serum', '30ml vitamin C serum with botanical extracts for an even, glowing complexion.', [], 20, ['trending-finds', 'best-sellers', 'under-ugx-50000']],
            ['Marigold Mug & Saucer', 'lifestyle', 42000, null, 'mug-saucer', 'Hand-glazed ceramic mug and saucer in sunny marigold.', [], 9, ['best-sellers', 'under-ugx-50000']],
        ];

        foreach ($items as [$name, $category, $price, $compare, $image, $desc, $options, $stock, $collections]) {
            if (Product::where('name', $name)->exists()) {
                continue;
            }
            $product = Product::create([
                'name' => $name, 'category_id' => $cat($category), 'price' => $price, 'compare_at_price' => $compare,
                'short_description' => strtok($desc, '.').'.', 'description' => $desc, 'status' => ProductStatus::Published,
                'is_featured' => true, 'has_variants' => (bool) $options, 'option_names' => $options ? array_keys($options) : null,
            ]);
            $product->images()->create(['url' => $img($image), 'alt' => $name]);
            $code = strtoupper(substr(preg_replace('/[^A-Za-z]/', '', $name), 0, 3));
            if ($options) {
                [$opt, $values] = [array_key_first($options), reset($options)];
                foreach ($values as $i => $value) {
                    $v = $product->variants()->create(['sku' => "RF-{$code}-".strtoupper($value), 'name' => $value, 'options' => [$opt => $value], 'is_default' => $i === 0, 'sort_order' => $i]);
                    $inventory->receive($v, $stock, null, 'Demo stock');
                }
            } else {
                $v = $product->variants()->create(['sku' => "RF-{$code}-001", 'is_default' => true]);
                $inventory->receive($v, $stock, null, 'Demo stock');
            }
            foreach ($collections as $i => $slug) {
                $col($slug)?->products()->syncWithoutDetaching([$product->id => ['sort_order' => $i]]);
            }
        }

        $col('trending-finds')?->update(['banner_url' => $img('collection-trending'), 'cover_url' => $img('collection-trending'), 'description' => 'Silk scarves, gold hoops and glow essentials loved across Kampala.']);
        Banner::firstOrCreate(['title' => 'Fresh Kampala Arrivals'], [
            'subtitle' => 'Curated fashion & accessories from UGX 35,000.', 'image_url' => $img('banner-new-season'),
            'cta_label' => 'Shop New Arrivals', 'link_type' => 'collection', 'link_value' => 'new-arrivals', 'is_active' => true,
        ]);
        $this->command?->info('Demo catalogue loaded (6 products).');
    }
}
