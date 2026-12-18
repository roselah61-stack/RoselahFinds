<?php

namespace Tests\Feature\Admin;

use App\Enums\OrderStatus;
use App\Filament\Pages\Reports;
use App\Filament\Pages\Settings;
use App\Filament\Resources\Categories\CategoryResource;
use App\Filament\Resources\Categories\Pages\CreateCategory;
use App\Filament\Resources\Collections\CollectionResource;
use App\Filament\Resources\Customers\CustomerResource;
use App\Filament\Resources\Inventory\InventoryResource;
use App\Filament\Resources\Orders\OrderResource;
use App\Filament\Resources\Orders\Pages\ViewOrder;
use App\Filament\Resources\Payments\PaymentResource;
use App\Filament\Resources\Products\Pages\CreateProduct;
use App\Filament\Resources\Products\ProductResource;
use App\Filament\Resources\Promotions\PromotionResource;
use App\Filament\Resources\StaffUsers\StaffUserResource;
use App\Models\Category;
use App\Models\Collection;
use App\Models\Order;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Livewire\Livewire;
use Tests\TestCase;

class AdminDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_customers_cannot_open_the_dashboard(): void
    {
        $this->get('/admin')->assertRedirect('/admin/login');
        $this->actingAs(User::factory()->create(), 'web')->get('/admin')->assertForbidden();
    }

    public function test_admin_can_open_every_screen(): void
    {
        $this->actingAs(User::factory()->admin()->create(), 'web');
        $this->product(3);
        foreach ([
            '/admin', ProductResource::getUrl(), ProductResource::getUrl('create'), CategoryResource::getUrl(), CollectionResource::getUrl(),
            InventoryResource::getUrl(), OrderResource::getUrl(), CustomerResource::getUrl(), PaymentResource::getUrl(),
            PromotionResource::getUrl(), StaffUserResource::getUrl(), Settings::getUrl(), Reports::getUrl(),
        ] as $url) {
            $this->get($url)->assertOk();
        }
    }

    public function test_staff_cannot_open_owner_only_screens(): void
    {
        $this->actingAs(User::factory()->staff()->create(), 'web');
        $this->get(ProductResource::getUrl())->assertOk();
        $this->get(OrderResource::getUrl())->assertOk();
        foreach ([Settings::getUrl(), Reports::getUrl(), PaymentResource::getUrl(), StaffUserResource::getUrl()] as $url) {
            $this->get($url)->assertForbidden();
        }
    }

    public function test_admin_creates_category_and_product_which_appear_in_the_api(): void
    {
        $admin = User::factory()->admin()->create();
        $this->actingAs($admin, 'web');

        Livewire::test(CreateCategory::class)
            ->fillForm(['name' => 'Handbags', 'slug' => 'handbags', 'is_active' => true, 'sort_order' => 1])
            ->call('create')->assertHasNoFormErrors();
        $category = Category::firstWhere('slug', 'handbags');
        $collection = Collection::factory()->create(['name' => 'Holiday Collection']);

        Livewire::test(CreateProduct::class)
            ->fillForm([
                'name' => 'Coral Crossbody Bag', 'slug' => 'coral-crossbody-bag', 'price' => 85000, 'compare_at_price' => 95000,
                'category_id' => $category->id, 'collections' => [$collection->id], 'status' => 'published', 'has_variants' => false,
            ])
            ->set('data.images', [])
            ->set('data.variants', [['sku' => 'RF-BAG-001', 'opening_stock' => 7, 'is_active' => true]])
            ->call('create')->assertHasNoFormErrors();

        $product = Product::firstWhere('slug', 'coral-crossbody-bag');
        $this->assertSame(7, $product->variants->first()->inventory->quantity_on_hand);
        $this->assertDatabaseHas('inventory_movements', ['type' => 'receive', 'quantity' => 7, 'user_id' => $admin->id]);
        $this->assertDatabaseHas('admin_activity_logs', ['action' => 'product.created', 'user_id' => $admin->id]);

        // The mobile app sees it through the API, in its category and collection.
        auth('web')->logout();
        $this->getJson('/api/v1/products?category=handbags')->assertJsonPath('data.0.name', 'Coral Crossbody Bag');
        $this->getJson('/api/v1/products?collection=holiday-collection')->assertJsonPath('data.0.price.amount', 85000)
            ->assertJsonPath('data.0.original_price.amount', 95000);

        // Unpublishing hides it.
        $product->update(['status' => 'draft']);
        $this->getJson('/api/v1/products?collection=holiday-collection')->assertJsonCount(0, 'data');
    }

    public function test_admin_order_status_update_reaches_the_customer_and_is_audited(): void
    {
        $customer = $this->customer();
        $address = $this->addressFor($customer);
        $p = $this->product(3);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'cash_on_delivery'])->json('data.id');

        $admin = User::factory()->admin()->create();
        $this->actingAs($admin, 'web');
        auth()->shouldUse('web');
        $this->get(OrderResource::getUrl())->assertOk()->assertSee(Order::find($orderId)->order_number);

        Livewire::test(ViewOrder::class, ['record' => $orderId])
            ->callAction('updateStatus', data: ['status' => 'confirmed', 'note' => 'Packing today'])
            ->assertHasNoActionErrors();

        $this->assertSame(OrderStatus::Confirmed, Order::find($orderId)->status);
        $this->assertDatabaseHas('admin_activity_logs', ['action' => 'order.status_changed', 'user_id' => $admin->id]);
        $this->assertSame(1, $customer->notifications()->where('data->title', 'Order Confirmed')->count());
    }

    public function test_unpaid_online_order_cannot_be_confirmed_by_admin(): void
    {
        $customer = $this->customer();
        $address = $this->addressFor($customer);
        $p = $this->product(3);
        $this->postJson('/api/v1/cart/items', ['product_id' => $p->id, 'quantity' => 1]);
        $orderId = $this->postJson('/api/v1/checkout', ['address_id' => $address->id, 'payment_method' => 'mtn_momo'])->json('data.id');

        $this->actingAs(User::factory()->admin()->create(), 'web');
        try {
            app(\App\Services\OrderService::class)->transition(Order::find($orderId), OrderStatus::Confirmed, auth()->user());
            $this->fail('Expected a business rule exception');
        } catch (\App\Exceptions\BusinessRuleException) {
            $this->assertSame(OrderStatus::Pending, Order::find($orderId)->status);
        }
    }
}
