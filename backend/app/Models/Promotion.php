<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Promotion extends Model
{
    use SoftDeletes;

    protected $fillable = ['name', 'description', 'discount_type', 'discount_value', 'applies_to', 'is_active', 'starts_at', 'ends_at'];

    protected $casts = ['discount_value' => 'integer', 'is_active' => 'boolean', 'starts_at' => 'datetime', 'ends_at' => 'datetime'];

    public function products(): BelongsToMany { return $this->belongsToMany(Product::class, 'promotion_products'); }
    public function categories(): BelongsToMany { return $this->belongsToMany(Category::class, 'promotion_categories'); }

    public function scopeRunning(Builder $q): Builder
    {
        return $q->where('is_active', true)
            ->where(fn ($w) => $w->whereNull('starts_at')->orWhere('starts_at', '<=', now()))
            ->where(fn ($w) => $w->whereNull('ends_at')->orWhere('ends_at', '>=', now()));
    }

    /** Discount in UGX for one unit at the given price. Never more than the price. */
    public function discountFor(int $price): int
    {
        $discount = $this->discount_type === 'percentage'
            ? intdiv($price * $this->discount_value, 100)
            : $this->discount_value;

        return min($price, max(0, $discount));
    }
}
