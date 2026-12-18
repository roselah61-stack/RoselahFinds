<?php

namespace App\Services;

use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Promotion;
use Illuminate\Support\Collection;

/**
 * Single source of truth for what a customer pays for one unit of a variant.
 * Applies the best running promotion (automatic, no coupon code). Integer UGX only.
 */
class PricingService
{
    private ?Collection $running = null;

    /** @return array{unit_price:int, original_price:int|null, discount:int, promotion:?string} */
    public function forVariant(ProductVariant $variant): array
    {
        $product = $variant->product;
        $base = $variant->basePrice();
        $discount = $this->bestDiscount($product, $base);
        $unit = $base - $discount;
        $compare = $variant->compareAtPrice();
        $original = $discount > 0 ? max($base, $compare ?? 0) : ($compare && $compare > $unit ? $compare : null);

        return [
            'unit_price' => $unit,
            'original_price' => $original,
            'discount' => $discount,
            'promotion' => $discount > 0 ? $this->bestPromotion($product, $base)?->name : null,
        ];
    }

    /** Price shown on product cards: the product's base price after promotions. */
    public function forProduct(Product $product): array
    {
        $base = $product->price;
        $promo = $this->bestPromotion($product, $base);
        $discount = $promo?->discountFor($base) ?? 0;
        $unit = $base - $discount;
        $compare = $product->compare_at_price;
        $original = $discount > 0 ? max($base, $compare ?? 0) : ($compare && $compare > $unit ? $compare : null);

        return ['unit_price' => $unit, 'original_price' => $original, 'discount' => $discount, 'promotion' => $promo?->name];
    }

    private function bestDiscount(Product $product, int $price): int
    {
        return $this->bestPromotion($product, $price)?->discountFor($price) ?? 0;
    }

    private function bestPromotion(Product $product, int $price): ?Promotion
    {
        return $this->runningPromotions()
            ->filter(fn (Promotion $p) => match ($p->applies_to) {
                'all' => true,
                'products' => $p->products->contains('id', $product->id),
                'categories' => $product->category_id && $p->categories->contains('id', $product->category_id),
                default => false,
            })
            ->sortByDesc(fn (Promotion $p) => $p->discountFor($price))
            ->first();
    }

    private function runningPromotions(): Collection
    {
        return $this->running ??= Promotion::running()->with(['products:id', 'categories:id'])->get();
    }

    public function flush(): void
    {
        $this->running = null;
    }
}
