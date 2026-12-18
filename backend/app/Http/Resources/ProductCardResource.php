<?php

namespace App\Http\Resources;

use App\Services\PricingService;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Compact product for grids and carousels. */
class ProductCardResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $price = app(PricingService::class)->forProduct($this->resource);
        $available = $this->relationLoaded('inventory')
            ? $this->inventory->sum(fn ($i) => $i->available())
            : null;

        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'image_url' => Media::url($this->primaryImage?->url),
            'price' => Money::make($price['unit_price']),
            'original_price' => Money::make($price['original_price']),
            'discount_percent' => $price['original_price'] ? (int) round(100 - $price['unit_price'] * 100 / $price['original_price']) : null,
            'promotion' => $price['promotion'],
            'category' => $this->whenLoaded('category', fn () => $this->category ? ['id' => $this->category->id, 'name' => $this->category->name, 'slug' => $this->category->slug] : null),
            'in_stock' => $available === null ? null : $available > 0,
            'is_featured' => $this->is_featured,
            'has_variants' => $this->has_variants,
            'in_wishlist' => $this->when(isset($this->in_wishlist), fn () => (bool) $this->in_wishlist),
        ];
    }
}
