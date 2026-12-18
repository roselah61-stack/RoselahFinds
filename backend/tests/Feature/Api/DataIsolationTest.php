<?php

namespace Tests\Feature\Api;

use App\Models\Address;
use App\Models\Order;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DataIsolationTest extends TestCase
{
    use RefreshDatabase;

    public function test_customers_cannot_see_each_others_orders_or_addresses(): void
    {
        $alice = $this->customer();
        $address = $this->addressFor($alice);
        $p = $this->product(3);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])->json('data.id');

        $bob = $this->customer();
        $this->getJson('/api/v1/orders')->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/orders/{$orderId}")->assertForbidden();
        $this->postJson("/api/v1/orders/{$orderId}/cancel")->assertForbidden();
        $this->getJson('/api/v1/addresses')->assertJsonCount(0, 'data');
        $this->patchJson("/api/v1/addresses/{$address->id}", ['city' => 'Jinja'])->assertForbidden();
        $this->deleteJson("/api/v1/addresses/{$address->id}")->assertForbidden();
        $this->assertSame('Kampala', $address->fresh()->city);
    }

    public function test_address_book_crud_and_default_handling(): void
    {
        $this->customer();
        $zone = \App\Models\DeliveryZone::factory()->create();
        $payload = ['recipient_name' => 'Amina', 'phone' => '0772000111', 'city' => 'Kampala', 'area' => 'Kololo', 'delivery_zone_id' => $zone->id];

        $first = $this->postJson('/api/v1/addresses', $payload)->assertCreated()->assertJsonPath('data.is_default', true)->json('data.id');
        $second = $this->postJson('/api/v1/addresses', $payload + ['is_default' => true])->assertCreated()->json('data.id');
        $this->assertFalse(Address::find($first)->is_default);

        $this->patchJson("/api/v1/addresses/{$first}", ['label' => 'Work'])->assertOk()->assertJsonPath('data.label', 'Work');
        $this->deleteJson("/api/v1/addresses/{$second}")->assertOk();
        $this->assertTrue(Address::find($first)->is_default);
    }

    public function test_notifications_are_private_and_can_be_marked_read(): void
    {
        $alice = $this->customer();
        $alice->notify(new \App\Notifications\StoreAnnouncement('Hello', 'New stock is in'));
        $id = $alice->notifications()->first()->id;

        $this->getJson('/api/v1/notifications')->assertJsonCount(1, 'data')->assertJsonPath('meta.unread_count', 1);
        $this->customer();
        $this->patchJson("/api/v1/notifications/{$id}/read")->assertNotFound();

        \Laravel\Sanctum\Sanctum::actingAs($alice);
        $this->patchJson("/api/v1/notifications/{$id}/read")->assertOk();
        $this->getJson('/api/v1/notifications')->assertJsonPath('meta.unread_count', 0);
    }

    public function test_order_status_updates_reach_the_customer(): void
    {
        $alice = $this->customer();
        $address = $this->addressFor($alice);
        $p = $this->product(3);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])->json('data.id');

        $admin = User::factory()->admin()->create();
        app(\App\Services\OrderService::class)->transition(Order::find($orderId), \App\Enums\OrderStatus::Confirmed, $admin);

        $this->getJson("/api/v1/orders/{$orderId}")->assertJsonPath('data.status', 'confirmed')
            ->assertJsonPath('data.timeline.1.done', true);
        $this->getJson('/api/v1/notifications')->assertJsonFragment(['title' => 'Order Confirmed', 'type' => 'order']);
    }
}
