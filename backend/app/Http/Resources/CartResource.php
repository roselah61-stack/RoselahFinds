<?php

namespace App\Http\Resources;

use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Wraps CartService::summary(). */
class CartResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $s = $this->resource;

        return [
            'items' => array_map(fn ($l) => [
                'id' => $l['item']->id,
                'quantity' => $l['item']->quantity,
                'variant_id' => $l['variant']->id,
                'product_id' => $l['variant']->product_id,
                'product_slug' => $l['variant']->product->slug,
                'name' => $l['variant']->product->name,
                'variant' => $l['variant']->product->has_variants ? $l['variant']->displayName() : null,
                'options' => $l['variant']->product->has_variants ? ($l['variant']->options ?? null) : null,
                'image_url' => Media::url($l['variant']->product->primaryImage?->url),
                'unit_price' => Money::make($l['price']['unit_price']),
                'original_price' => Money::make($l['price']['original_price']),
                'line_total' => Money::make($l['lineTotal']),
                'available_quantity' => $l['available'],
                'issue' => $l['issue'],
            ], $s['lines']),
            'item_count' => $s['item_count'],
            'subtotal' => Money::make($s['subtotal']),
            'discount_total' => Money::make($s['discount_total']),
            'delivery_fee' => Money::make($s['delivery_fee']),
            'total' => Money::make($s['total']),
            'can_checkout' => $s['is_valid'],
        ];
    }
}
