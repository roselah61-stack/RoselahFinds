<?php

namespace Tests\Feature\Api;

use App\Enums\OrderStatus;
use App\Models\Order;
use App\Models\ProductVariant;
use App\Services\OrderService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CheckoutTest extends TestCase
{
    use RefreshDatabase;

    private function stock(ProductVariant $v): array
    {
        $inv = $v->inventory()->first();

        return [$inv->quantity_on_hand, $inv->quantity_reserved];
    }

    public function test_mobile_money_checkout_creates_order_and_reserves_stock(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user, 7000);
        $p = $this->product(5, ['price' => 30000, 'name' => 'Beaded Necklace']);
        $variant = $p->variants()->first();
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 2]);

        $res = $this->postJson('/api/v1/checkout', [
            'address_id' => $address->id, 'payment_method' => 'mtn_momo', 'delivery_instructions' => 'Call on arrival',
        ])->assertCreated();

        $res->assertJsonPath('data.subtotal.amount', 60000)
            ->assertJsonPath('data.delivery_fee.amount', 7000)
            ->assertJsonPath('data.total.amount', 67000)
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.payment_status', 'unpaid')
            ->assertJsonPath('data.can_pay', true)
            ->assertJsonPath('data.items.0.name', 'Beaded Necklace');

        $this->assertSame([5, 2], $this->stock($variant)); // reserved, not yet sold
        $this->getJson('/api/v1/cart')->assertJsonCount(0, 'data.items');
        $this->assertDatabaseHas('inventory_movements', ['product_variant_id' => $variant->id, 'type' => 'reserve', 'quantity' => 2]);
    }

    public function test_cash_on_delivery_commits_stock_immediately(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user);
        $p = $this->product(5);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 3]);

        $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])
            ->assertCreated()->assertJsonPath('data.payment_status', 'pending')->assertJsonPath('data.can_pay', false);

        $this->assertSame([2, 0], $this->stock($p->variants()->first()));
    }

    public function test_client_cannot_set_prices(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user, 0);
        $p = $this->product(5, ['price' => 50000]);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);

        $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery', 'total' => 1, 'subtotal' => 1])
            ->assertCreated()->assertJsonPath('data.total.amount', 50000);
    }

    public function test_checkout_fails_and_rolls_back_when_stock_ran_out(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user);
        $p = $this->product(3);
        $variant = $p->variants()->first();
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 3]);

        // Someone else buys 2 in the meantime.
        app(\App\Services\InventoryService::class)->adjust($variant, -2, null, 'sold in shop');

        $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'mtn_momo'])->assertStatus(409);
        $this->assertSame(0, Order::count());
        $this->assertSame([1, 0], $this->stock($variant));
        $this->getJson('/api/v1/cart')->assertJsonCount(1, 'data.items')->assertJsonPath('data.can_checkout', false);
    }

    public function test_two_customers_cannot_oversell_the_last_unit(): void
    {
        $p = $this->product(1);
        $first = $this->customer();
        $a1 = $this->addressFor($first);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1])->assertOk();
        $second = $this->customer();
        $a2 = $this->addressFor($second);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1])->assertOk();

        \Laravel\Sanctum\Sanctum::actingAs($first);
        $this->postJson('/api/v1/checkout', ['address_id' => $a1->id, 'payment_method' => 'mtn_momo'])->assertCreated();
        \Laravel\Sanctum\Sanctum::actingAs($second);
        $this->postJson('/api/v1/checkout', ['address_id' => $a2->id, 'payment_method' => 'mtn_momo'])->assertStatus(409);

        $this->assertSame(1, Order::count());
    }

    public function test_cannot_checkout_with_someone_elses_address(): void
    {
        $other = \App\Models\User::factory()->create();
        $foreign = $this->addressFor($other);
        $this->customer();
        $p = $this->product(2);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $this->postJson('/api/v1/checkout', ['address_id' => $foreign->id, 'payment_method' => 'cash_on_delivery'])->assertNotFound();
    }

    public function test_order_items_are_snapshots(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user);
        $p = $this->product(5, ['name' => 'Original Name', 'price' => 20000]);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])->json('data.id');

        $p->update(['name' => 'Renamed', 'price' => 99000]);
        $p->delete();

        $this->getJson("/api/v1/orders/{$orderId}")->assertOk()
            ->assertJsonPath('data.items.0.name', 'Original Name')
            ->assertJsonPath('data.items.0.unit_price.amount', 20000);
    }

    public function test_expired_unpaid_order_releases_stock(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user);
        $p = $this->product(4);
        $variant = $p->variants()->first();
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 2]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'airtel_money'])->json('data.id');

        $this->travel(31)->minutes();
        $this->assertSame(1, app(OrderService::class)->expireStaleReservations());

        $this->assertSame(OrderStatus::Cancelled, Order::find($orderId)->status);
        $this->assertSame([4, 0], $this->stock($variant));
    }

    public function test_customer_can_cancel_pending_order_and_stock_returns(): void
    {
        $user = $this->customer();
        $address = $this->addressFor($user);
        $p = $this->product(4);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])->json('data.id');

        $this->postJson("/api/v1/orders/{$orderId}/cancel")->assertOk()->assertJsonPath('data.status', 'cancelled');
        $this->assertSame([4, 0], $this->stock($p->variants()->first()));
    }
}
