<?php

namespace App\Services;

use App\Models\Product;

class ProductService
{
    /** Exactly one default variant; a product without options keeps a single plain variant. */
    public function normaliseVariants(Product $product): void
    {
        $variants = $product->variants()->get();
        if ($variants->isEmpty()) {
            return;
        }
        if (! $product->has_variants) {
            $variants->each(fn ($v) => $v->forceFill(['name' => null, 'options' => null])->save());
        }
        $default = $variants->firstWhere('is_default', true) ?? $variants->first();
        $product->variants()->whereKeyNot($default->id)->where('is_default', true)->update(['is_default' => false]);
        if (! $default->is_default) {
            $default->forceFill(['is_default' => true])->save();
        }
    }
}
