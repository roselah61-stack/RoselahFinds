<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Catalogue: categories, products, images, variants, inventory, collections.
 *
 * Every product has at least one variant. A product "without variants" has a single
 * default variant (is_default = true). Inventory, cart lines and order lines always
 * reference a variant, so products with and without options share one code path.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('delivery_zones', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->text('description')->nullable();
            $table->unsignedBigInteger('fee')->default(0); // UGX, integer
            $table->string('estimated_delivery')->nullable(); // e.g. "Same day"
            $table->boolean('is_active')->default(true)->index();
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
        });

        Schema::create('addresses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('delivery_zone_id')->nullable()->constrained()->nullOnDelete();
            $table->string('label', 50)->nullable(); // Home, Work
            $table->string('recipient_name');
            $table->string('phone', 20);
            $table->string('district', 100)->nullable();
            $table->string('city', 100);
            $table->string('area')->nullable();
            $table->string('street')->nullable();
            $table->string('landmark')->nullable();
            $table->boolean('is_default')->default(false);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['user_id', 'is_default']);
        });

        Schema::create('categories', function (Blueprint $table) {
            $table->id();
            $table->foreignId('parent_id')->nullable()->constrained('categories')->nullOnDelete();
            $table->string('name');
            $table->string('slug')->unique();
            $table->text('description')->nullable();
            $table->string('image_url')->nullable();
            $table->string('image_public_id')->nullable();
            $table->unsignedInteger('sort_order')->default(0);
            $table->boolean('is_active')->default(true);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['parent_id', 'is_active', 'sort_order']);
        });

        Schema::create('products', function (Blueprint $table) {
            $table->id();
            $table->foreignId('category_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name');
            $table->string('slug')->unique();
            $table->string('short_description', 500)->nullable();
            $table->text('description')->nullable();
            $table->unsignedBigInteger('price'); // UGX selling price
            $table->unsignedBigInteger('compare_at_price')->nullable(); // original price
            $table->jsonb('option_names')->nullable(); // e.g. ["Size","Colour"]
            $table->boolean('has_variants')->default(false);
            $table->boolean('is_featured')->default(false);
            $table->string('status', 20)->default('draft'); // draft|published|archived
            $table->timestamp('published_at')->nullable();
            $table->unsignedInteger('sales_count')->default(0);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['status', 'published_at']);
            $table->index(['category_id', 'status']);
            $table->index(['is_featured', 'status']);
        });
        DB::statement("CREATE INDEX products_search_idx ON products USING gin (to_tsvector('simple', coalesce(name,'') || ' ' || coalesce(short_description,'') || ' ' || coalesce(description,'')))");

        Schema::create('product_images', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->string('url');
            $table->string('public_id')->nullable(); // Cloudinary/S3 key
            $table->string('alt')->nullable();
            $table->unsignedInteger('width')->nullable();
            $table->unsignedInteger('height')->nullable();
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
            $table->index(['product_id', 'sort_order']);
        });

        Schema::create('product_variants', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->string('sku', 64)->unique();
            $table->string('name')->nullable(); // "M / Red"
            $table->jsonb('options')->nullable(); // {"Size":"M","Colour":"Red"}
            $table->unsignedBigInteger('price')->nullable(); // overrides product price
            $table->unsignedBigInteger('compare_at_price')->nullable();
            $table->boolean('is_default')->default(false);
            $table->boolean('is_active')->default(true);
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['product_id', 'is_active']);
        });

        Schema::create('inventory', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_variant_id')->unique()->constrained()->cascadeOnDelete();
            $table->integer('quantity_on_hand')->default(0);
            $table->integer('quantity_reserved')->default(0);
            $table->unsignedInteger('low_stock_threshold')->default(3);
            $table->timestamps();
        });
        DB::statement('ALTER TABLE inventory ADD CONSTRAINT inventory_on_hand_non_negative CHECK (quantity_on_hand >= 0)');
        DB::statement('ALTER TABLE inventory ADD CONSTRAINT inventory_reserved_non_negative CHECK (quantity_reserved >= 0)');
        DB::statement('ALTER TABLE inventory ADD CONSTRAINT inventory_reserved_le_on_hand CHECK (quantity_reserved <= quantity_on_hand)');

        Schema::create('inventory_movements', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_variant_id')->constrained()->cascadeOnDelete();
            $table->string('type', 20); // receive|adjust|reserve|release|sale|return
            $table->integer('quantity'); // signed change to the affected bucket
            $table->integer('on_hand_after');
            $table->integer('reserved_after');
            $table->nullableMorphs('reference'); // e.g. Order
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('note')->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index(['product_variant_id', 'created_at']);
            $table->index('type');
        });

        Schema::create('collections', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('slug')->unique();
            $table->text('description')->nullable();
            $table->string('banner_url')->nullable();
            $table->string('cover_url')->nullable();
            $table->boolean('is_featured')->default(false);
            $table->boolean('is_published')->default(false);
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
            $table->softDeletes();
            $table->index(['is_published', 'is_featured', 'sort_order']);
        });

        Schema::create('collection_product', function (Blueprint $table) {
            $table->foreignId('collection_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('sort_order')->default(0);
            $table->timestamps();
            $table->primary(['collection_id', 'product_id']);
            $table->index('product_id');
        });
    }

    public function down(): void
    {
        foreach (['collection_product', 'collections', 'inventory_movements', 'inventory', 'product_variants', 'product_images', 'products', 'categories', 'addresses', 'delivery_zones'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
