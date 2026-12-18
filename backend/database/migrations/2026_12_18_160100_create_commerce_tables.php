<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Shopping and fulfilment: carts, wishlists, orders, payments, deliveries,
 * marketing (banners, promotions), reviews, audit logs, settings, device tokens.
 * All money columns are integer UGX.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('carts', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete(); // one active cart per customer
            $table->timestamps();
        });

        Schema::create('cart_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('cart_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_variant_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('quantity');
            $table->timestamps();
            $table->unique(['cart_id', 'product_variant_id']);
        });

        Schema::create('wishlists', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->timestamps();
        });

        Schema::create('wishlist_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('wishlist_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->timestamps();
            $table->unique(['wishlist_id', 'product_id']);
        });

        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('order_number', 32)->unique();
            $table->foreignId('user_id')->constrained()->restrictOnDelete();
            $table->string('status', 30)->default('pending')->index();
            $table->string('payment_status', 20)->default('unpaid')->index();
            $table->string('payment_method', 30);
            $table->string('currency', 3)->default('UGX');
            $table->unsignedBigInteger('subtotal');
            $table->unsignedBigInteger('discount_total')->default(0);
            $table->unsignedBigInteger('delivery_fee')->default(0);
            $table->unsignedBigInteger('total');
            $table->string('contact_name');
            $table->string('contact_phone', 20);
            $table->string('contact_email')->nullable();
            $table->jsonb('shipping_address'); // snapshot, never changes with the address book
            $table->foreignId('delivery_zone_id')->nullable()->constrained()->nullOnDelete();
            $table->text('delivery_instructions')->nullable();
            $table->boolean('stock_committed')->default(false); // true once reserved stock became a sale
            $table->timestamp('reservation_expires_at')->nullable()->index();
            $table->timestamp('paid_at')->nullable();
            $table->timestamp('cancelled_at')->nullable();
            $table->string('cancellation_reason')->nullable();
            $table->timestamps();
            $table->index(['user_id', 'created_at']);
            $table->index('created_at');
        });

        Schema::create('order_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignId('product_variant_id')->nullable()->constrained()->nullOnDelete();
            // Snapshot columns: history must survive catalogue edits.
            $table->string('product_name');
            $table->string('variant_name')->nullable();
            $table->string('sku', 64);
            $table->jsonb('options')->nullable();
            $table->string('image_url')->nullable();
            $table->unsignedBigInteger('unit_price');
            $table->unsignedBigInteger('original_unit_price');
            $table->unsignedInteger('quantity');
            $table->unsignedBigInteger('line_total');
            $table->timestamps();
            $table->index('product_id');
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->restrictOnDelete();
            $table->string('provider', 30); // flutterwave|pesapal|cash
            $table->string('method', 30); // mtn_momo|airtel_money|card|cash_on_delivery
            $table->string('reference', 64)->unique(); // our tx_ref sent to the provider
            $table->string('provider_reference')->nullable()->index(); // provider transaction id
            $table->string('idempotency_key', 100)->unique();
            $table->unsignedBigInteger('amount');
            $table->string('currency', 3)->default('UGX');
            $table->string('status', 20)->default('pending')->index(); // pending|processing|successful|failed|cancelled|expired
            $table->string('phone', 20)->nullable();
            $table->string('redirect_url', 1000)->nullable(); // hosted card page
            $table->string('failure_reason')->nullable();
            $table->jsonb('provider_response')->nullable();
            $table->timestamp('verified_at')->nullable();
            $table->foreignId('reconciled_by')->nullable()->constrained('users')->nullOnDelete();
            $table->text('reconciliation_note')->nullable();
            $table->timestamps();
            $table->index(['order_id', 'status']);
        });

        Schema::create('payment_webhook_events', function (Blueprint $table) {
            $table->id();
            $table->string('provider', 30);
            $table->string('event_id');
            $table->string('reference')->nullable()->index();
            $table->jsonb('payload');
            $table->boolean('signature_valid')->default(false);
            $table->timestamp('processed_at')->nullable();
            $table->string('result')->nullable();
            $table->timestamps();
            $table->unique(['provider', 'event_id']);
        });

        Schema::create('order_status_history', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->string('from_status', 30)->nullable();
            $table->string('to_status', 30);
            $table->text('note')->nullable();
            $table->foreignId('changed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['order_id', 'created_at']);
        });

        Schema::create('deliveries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->unique()->constrained()->cascadeOnDelete();
            $table->foreignId('delivery_zone_id')->nullable()->constrained()->nullOnDelete();
            $table->string('status', 30)->default('pending');
            $table->string('recipient_name');
            $table->string('recipient_phone', 20);
            $table->text('address_text');
            $table->string('courier_name')->nullable();
            $table->string('courier_phone', 20)->nullable();
            $table->string('tracking_number')->nullable();
            $table->timestamp('scheduled_for')->nullable();
            $table->timestamp('dispatched_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->text('notes')->nullable();
            $table->timestamps();
        });

        Schema::create('banners', function (Blueprint $table) {
            $table->id();
            $table->string('title');
            $table->string('subtitle')->nullable();
            $table->string('image_url');
            $table->string('cta_label', 50)->nullable();
            $table->string('link_type', 20)->default('none'); // none|product|collection|category|url
            $table->string('link_value')->nullable();
            $table->unsignedInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->timestamps();
            $table->index(['is_active', 'sort_order']);
        });

        Schema::create('promotions', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->text('description')->nullable();
            $table->string('discount_type', 20); // percentage|fixed
            $table->unsignedBigInteger('discount_value'); // percent (1-100) or UGX
            $table->string('applies_to', 20)->default('products'); // all|products|categories
            $table->boolean('is_active')->default(true);
            $table->timestamp('starts_at')->nullable();
            $table->timestamp('ends_at')->nullable();
            $table->timestamps();
            $table->softDeletes();
            $table->index(['is_active', 'starts_at', 'ends_at']);
        });

        Schema::create('promotion_products', function (Blueprint $table) {
            $table->foreignId('promotion_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->primary(['promotion_id', 'product_id']);
        });

        Schema::create('promotion_categories', function (Blueprint $table) {
            $table->foreignId('promotion_id')->constrained()->cascadeOnDelete();
            $table->foreignId('category_id')->constrained()->cascadeOnDelete();
            $table->primary(['promotion_id', 'category_id']);
        });

        Schema::create('reviews', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('order_item_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedSmallInteger('rating');
            $table->string('title')->nullable();
            $table->text('body')->nullable();
            $table->boolean('is_approved')->default(false);
            $table->timestamps();
            $table->unique(['product_id', 'user_id']);
            $table->index(['product_id', 'is_approved']);
        });

        Schema::create('admin_activity_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('action', 50);
            $table->nullableMorphs('subject');
            $table->string('description')->nullable();
            $table->jsonb('properties')->nullable();
            $table->string('ip_address', 45)->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['action', 'created_at']);
        });

        Schema::create('store_settings', function (Blueprint $table) {
            $table->id();
            $table->string('group', 50)->default('general');
            $table->string('key')->unique();
            $table->jsonb('value')->nullable();
            $table->timestamps();
        });

        Schema::create('device_tokens', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('token', 500)->unique();
            $table->string('platform', 20)->nullable(); // android|ios
            $table->timestamp('last_used_at')->nullable();
            $table->timestamps();
        });

        $checks = [
            'products' => ['price >= 0', 'compare_at_price IS NULL OR compare_at_price >= 0'],
            'product_variants' => ['price IS NULL OR price >= 0'],
            'delivery_zones' => ['fee >= 0'],
            'cart_items' => ['quantity > 0'],
            'order_items' => ['quantity > 0', 'unit_price >= 0', 'line_total >= 0'],
            'orders' => ['subtotal >= 0', 'total >= 0', 'delivery_fee >= 0', 'discount_total >= 0'],
            'payments' => ['amount > 0'],
            'reviews' => ['rating BETWEEN 1 AND 5'],
            'promotions' => ["discount_value > 0", "discount_type <> 'percentage' OR discount_value <= 100"],
        ];
        foreach ($checks as $table => $rules) {
            foreach ($rules as $i => $rule) {
                DB::statement("ALTER TABLE {$table} ADD CONSTRAINT {$table}_check_{$i} CHECK ({$rule})");
            }
        }
    }

    public function down(): void
    {
        foreach (['device_tokens', 'store_settings', 'admin_activity_logs', 'reviews', 'promotion_categories', 'promotion_products', 'promotions', 'banners', 'deliveries', 'order_status_history', 'payment_webhook_events', 'payments', 'order_items', 'orders', 'wishlist_items', 'wishlists', 'cart_items', 'carts'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
