<?php

namespace App\Models;

use App\Enums\ProductStatus;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasManyThrough;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class Product extends Model
{
    use HasFactory, HasSlug, SoftDeletes;

    protected $fillable = ['category_id', 'name', 'slug', 'short_description', 'description', 'price', 'compare_at_price', 'option_names', 'has_variants', 'is_featured', 'status', 'published_at'];

    protected $casts = [
        'price' => 'integer',
        'compare_at_price' => 'integer',
        'option_names' => 'array',
        'has_variants' => 'boolean',
        'is_featured' => 'boolean',
        'status' => ProductStatus::class,
        'published_at' => 'datetime',
    ];

    protected static function booted(): void
    {
        static::saving(function (Product $p) {
            if ($p->status === ProductStatus::Published && ! $p->published_at) {
                $p->published_at = now();
            }
        });
    }

    public function category(): BelongsTo { return $this->belongsTo(Category::class); }
    public function images(): HasMany { return $this->hasMany(ProductImage::class)->orderBy('sort_order'); }
    public function primaryImage(): HasOne { return $this->hasOne(ProductImage::class)->orderBy('sort_order'); }
    public function variants(): HasMany { return $this->hasMany(ProductVariant::class)->orderBy('sort_order'); }
    public function activeVariants(): HasMany { return $this->variants()->where('is_active', true); }
    public function inventory(): HasManyThrough { return $this->hasManyThrough(Inventory::class, ProductVariant::class); }
    public function collections(): BelongsToMany { return $this->belongsToMany(Collection::class)->withPivot('sort_order')->withTimestamps(); }
    public function promotions(): BelongsToMany { return $this->belongsToMany(Promotion::class, 'promotion_products'); }
    public function reviews(): HasMany { return $this->hasMany(Review::class); }
    public function orderItems(): HasMany { return $this->hasMany(OrderItem::class); }

    public function scopePublished(Builder $q): Builder
    {
        return $q->where('status', ProductStatus::Published->value)
            ->where(fn ($w) => $w->whereNull('published_at')->orWhere('published_at', '<=', now()));
    }

    public function isPurchasable(): bool
    {
        return $this->status === ProductStatus::Published && ! $this->trashed();
    }
}
