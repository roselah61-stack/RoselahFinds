<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ProductImage extends Model
{
    use HasFactory;

    protected $fillable = ['url', 'public_id', 'alt', 'width', 'height', 'sort_order'];

    public function product(): BelongsTo { return $this->belongsTo(Product::class); }
}
