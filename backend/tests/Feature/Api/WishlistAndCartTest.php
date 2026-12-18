<?php

namespace Tests\Feature\Api;

use App\Models\Product;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class WishlistAndCartTest extends TestCase
{
    use RefreshDatabase;

    public function test_wishlist_add_list_remove_without_duplicates(): void
    {
        $this->customer();
        $p = $this->product(3);

        $this->postJson('/api/v1/wishlist', ['product_id' => $p->id])->assertCreated();
        $this->postJson('/api/v1/wishlist', ['product_id' => $p->id])->assertCreated(); // idempotent
        $this->getJson('/api/v1/wishlist')->assertJsonCount(1, 'data')->assertJsonPath('data.0.in_wishlist', true);
        $this->getJson('/api/v1/products/'.$p->slug)->assertJsonPath('data.in_wishlist', true);

        $this->deleteJson('/api/v1/wishlist/'.$p->id)->assertOk();
        $this->getJson('/api/v1/wishlist')->assertJsonCount(0, 'data');
    }

    public function test_cart_add_update_remove_and_totals(): void
    {
        $this->customer();
        $a = $this->product(10, ['price' => 25000]);
        $b = Product::factory()->withSizes(['M', 'L'], 3)->create(['price' => 40000]);
        $bVariant = $b->variants()->where('name', 'L')->first();

        $this->postJson('/api/v1/cart/items', ['product_id' => $a->id, 'quantity' => 2])->assertOk()->assertJsonPath('data.subtotal.amount', 50000);
        $res = $this->postJson('/api/v1/cart/items', ['variant_id' => $bVariant->id, 'quantity' => 1])->assertOk();
        $res->assertJsonPath('data.subtotal.amount', 90000)->assertJsonPath('data.item_count', 3)->assertJsonPath('data.items.1.variant', 'L');

        $itemId = $res->json('data.items.0.id');
        $this->patchJson("/api/v1/cart/items/{$itemId}", ['quantity' => 4])->assertOk()->assertJsonPath('data.subtotal.amount', 140000);
        $this->deleteJson("/api/v1/cart/items/{$itemId}")->assertOk()->assertJsonPath('data.subtotal.amount', 40000);
    }

    public function test_cart_rejects_more_than_available_stock(): void
    {
        $this->customer();
        $p = $this->product(2);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 3])
            ->assertUnprocessable()->assertJsonPath('message', 'Only 2 left in stock.');
    }

    public function test_cart_rejects_unpublished_products(): void
    {
        $this->customer();
        $p = Product::factory()->draft()->withStock(5)->create();
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1])->assertUnprocessable();
    }

    public function test_customer_cannot_touch_another_customers_cart_item(): void
    {
        $this->customer();
        $p = $this->product(5);
        $itemId = $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1])->json('data.items.0.id');

        $this->customer(); // switch to someone else
        $this->patchJson("/api/v1/cart/items/{$itemId}", ['quantity' => 2])->assertForbidden();
        $this->deleteJson("/api/v1/cart/items/{$itemId}")->assertForbidden();
    }
}
