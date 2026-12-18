<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Inventory extends Model
{
    protected $table = 'inventory';

    protected $fillable = ['low_stock_threshold'];

    protected $casts = ['quantity_on_hand' => 'integer', 'quantity_reserved' => 'integer', 'low_stock_threshold' => 'integer'];

    public function variant(): BelongsTo { return $this->belongsTo(ProductVariant::class, 'product_variant_id'); }

    public function available(): int
    {
        return max(0, $this->quantity_on_hand - $this->quantity_reserved);
    }

    public function isLow(): bool
    {
        return $this->available() > 0 && $this->available() <= $this->low_stock_threshold;
    }
}
