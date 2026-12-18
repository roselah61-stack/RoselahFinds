<?php

namespace Tests\Feature\Api;

use App\Models\Category;
use App\Models\Collection;
use App\Models\Product;
use App\Models\Promotion;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CatalogueTest extends TestCase
{
    use RefreshDatabase;

    public function test_only_published_products_are_listed(): void
    {
        $this->product(5, ['name' => 'Visible Dress']);
        Product::factory()->draft()->withStock(5)->create(['name' => 'Hidden Draft']);

        $this->getJson('/api/v1/products')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Visible Dress')
            ->assertJsonPath('data.0.in_stock', true)
            ->assertJsonStructure(['data' => [['price' => ['amount', 'currency', 'formatted']]], 'meta' => ['current_page', 'total']]);
    }

    public function test_product_search_by_name_category_and_sku(): void
    {
        $bags = Category::factory()->create(['name' => 'Handbags']);
        $p = $this->product(5, ['name' => 'Coral Tote', 'category_id' => $bags->id]);
        $this->product(5, ['name' => 'Silver Earrings']);

        $this->getJson('/api/v1/products?search=tote')->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $p->id);
        $this->getJson('/api/v1/products?search=handbag')->assertJsonCount(1, 'data');
        $sku = $p->variants()->first()->sku;
        $this->getJson('/api/v1/products?search='.$sku)->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/products?search=zzzz')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_category_filter_includes_subcategories(): void
    {
        $fashion = Category::factory()->create(['name' => 'Fashion']);
        $dresses = Category::factory()->create(['name' => 'Dresses', 'parent_id' => $fashion->id]);
        $this->product(1, ['category_id' => $dresses->id]);
        $this->product(1);

        $this->getJson('/api/v1/products?category='.$fashion->slug)->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/categories')->assertOk()->assertJsonPath('data.0.children.0.name', 'Dresses');
    }

    public function test_collection_filter_and_unpublished_collections_hidden(): void
    {
        $c = Collection::factory()->create(['name' => 'Holiday Collection']);
        $hidden = Collection::factory()->create(['is_published' => false]);
        $p = $this->product(3);
        $c->products()->attach($p, ['sort_order' => 1]);
        $hidden->products()->attach($this->product(3));

        $this->getJson('/api/v1/products?collection=holiday-collection')->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $p->id);
        $this->getJson('/api/v1/collections')->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/collections/'.$hidden->slug)->assertNotFound();
    }

    public function test_price_sort_and_filter(): void
    {
        $this->product(1, ['price' => 80000]);
        $this->product(1, ['price' => 20000]);
        $this->product(1, ['price' => 45000]);

        $this->getJson('/api/v1/products?sort=price_asc')->assertJsonPath('data.0.price.amount', 20000);
        $this->getJson('/api/v1/products?max_price=50000')->assertJsonCount(2, 'data');
    }

    public function test_product_details_include_variants_stock_and_related(): void
    {
        $p = Product::factory()->withSizes(['S', 'M'], 4)->create(['name' => 'Linen Shirt']);
        $this->product(1, ['category_id' => $p->category_id]);

        $this->getJson('/api/v1/products/'.$p->slug)->assertOk()
            ->assertJsonPath('data.name', 'Linen Shirt')
            ->assertJsonCount(2, 'data.variants')
            ->assertJsonPath('data.options.0.name', 'Size')
            ->assertJsonPath('data.variants.0.available_quantity', 4)
            ->assertJsonCount(1, 'related');
    }

    public function test_promotion_lowers_price_and_shows_original(): void
    {
        $p = $this->product(5, ['price' => 100000]);
        $promo = Promotion::create(['name' => 'Festive 20%', 'discount_type' => 'percentage', 'discount_value' => 20, 'applies_to' => 'products', 'is_active' => true]);
        $promo->products()->attach($p);

        $this->getJson('/api/v1/products/'.$p->slug)
            ->assertJsonPath('data.price.amount', 80000)
            ->assertJsonPath('data.original_price.amount', 100000)
            ->assertJsonPath('data.discount_percent', 20);
    }

    public function test_home_endpoint_returns_all_sections(): void
    {
        Collection::factory()->create(['is_featured' => true]);
        $this->product(2);
        $this->getJson('/api/v1/home')->assertOk()->assertJsonStructure(['data' => [
            'banners', 'categories', 'featured_collections', 'new_arrivals', 'trending', 'best_sellers', 'special_offers', 'recommended',
        ]]);
    }
}
