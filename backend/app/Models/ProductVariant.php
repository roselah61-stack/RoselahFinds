<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;

class ProductVariant extends Model
{
    use HasFactory, SoftDeletes;

    protected $fillable = ['sku', 'name', 'options', 'price', 'compare_at_price', 'is_default', 'is_active', 'sort_order'];

    protected $casts = [
        'options' => 'array',
        'price' => 'integer',
        'compare_at_price' => 'integer',
        'is_default' => 'boolean',
        'is_active' => 'boolean',
    ];

    protected static function booted(): void
    {
        // Every variant gets an inventory row so stock queries never miss one.
        static::created(fn (ProductVariant $v) => $v->inventory()->firstOrCreate([]));
    }

    public function product(): BelongsTo { return $this->belongsTo(Product::class)->withTrashed(); }
    public function inventory(): HasOne { return $this->hasOne(Inventory::class); }
    public function movements(): HasMany { return $this->hasMany(InventoryMovement::class); }

    /** Base price before promotions: variant override or product price. */
    public function basePrice(): int
    {
        return $this->price ?? $this->product->price;
    }

    public function compareAtPrice(): ?int
    {
        return $this->compare_at_price ?? $this->product->compare_at_price;
    }

    public function availableQuantity(): int
    {
        return $this->inventory?->available() ?? 0;
    }

    public function displayName(): ?string
    {
        if ($this->name) {
            return $this->name;
        }

        return $this->options ? implode(' / ', array_values($this->options)) : null;
    }
}
