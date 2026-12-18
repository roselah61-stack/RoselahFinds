<?php

namespace App\Http\Resources;

use App\Services\PricingService;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Full product for the details screen, with variants, stock and images. */
class ProductResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $pricing = app(PricingService::class);
        $price = $pricing->forProduct($this->resource);
        $variants = $this->activeVariants->map(function ($v) use ($pricing) {
            $vp = $pricing->forVariant($v->setRelation('product', $this->resource));
            $available = $v->availableQuantity();

            return [
                'id' => $v->id,
                'sku' => $v->sku,
                'name' => $v->displayName(),
                'options' => $v->options ?? (object) [],
                'price' => Money::make($vp['unit_price']),
                'original_price' => Money::make($vp['original_price']),
                'available_quantity' => $available,
                'in_stock' => $available > 0,
                'low_stock' => $v->inventory?->isLow() ?? false,
                'is_default' => $v->is_default,
            ];
        })->values();

        // Option choices in display order, e.g. {"Size": ["S","M","L"]}
        $optionValues = [];
        foreach ($this->option_names ?? [] as $name) {
            $optionValues[] = ['name' => $name, 'values' => $variants->pluck("options.{$name}")->filter()->unique()->values()];
        }

        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'short_description' => $this->short_description,
            'description' => $this->description,
            'price' => Money::make($price['unit_price']),
            'original_price' => Money::make($price['original_price']),
            'discount_percent' => $price['original_price'] ? (int) round(100 - $price['unit_price'] * 100 / $price['original_price']) : null,
            'promotion' => $price['promotion'],
            'images' => $this->images->map(fn ($i) => ['id' => $i->id, 'url' => Media::url($i->url), 'alt' => $i->alt ?? $this->name]),
            'category' => $this->category ? ['id' => $this->category->id, 'name' => $this->category->name, 'slug' => $this->category->slug] : null,
            'collections' => $this->collections->where('is_published', true)->map(fn ($c) => ['id' => $c->id, 'name' => $c->name, 'slug' => $c->slug])->values(),
            'has_variants' => $this->has_variants,
            'options' => $optionValues,
            'variants' => $variants,
            'in_stock' => $variants->contains('in_stock', true),
            'rating' => ['average' => $this->reviews_avg_rating ? round((float) $this->reviews_avg_rating, 1) : null, 'count' => (int) ($this->reviews_count ?? 0)],
            'in_wishlist' => (bool) ($this->in_wishlist ?? false),
        ];
    }
}
