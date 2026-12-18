<?php

namespace App\Models;

use App\Enums\InventoryMovementType;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\MorphTo;

class InventoryMovement extends Model
{
    public const UPDATED_AT = null;

    protected $fillable = ['product_variant_id', 'type', 'quantity', 'on_hand_after', 'reserved_after', 'reference_type', 'reference_id', 'user_id', 'note'];

    protected $casts = ['type' => InventoryMovementType::class];

    public function variant(): BelongsTo { return $this->belongsTo(ProductVariant::class, 'product_variant_id')->withTrashed(); }
    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function reference(): MorphTo { return $this->morphTo(); }
}
