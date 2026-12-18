<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\BannerResource;
use App\Http\Resources\CategoryResource;
use App\Http\Resources\CollectionResource;
use App\Http\Resources\DeliveryZoneResource;
use App\Http\Resources\ProductCardResource;
use App\Http\Resources\ProductResource;
use App\Models\Banner;
use App\Models\Category;
use App\Models\Collection;
use App\Models\DeliveryZone;
use App\Models\Product;
use App\Services\SettingsService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class CatalogueController extends Controller
{
    /** Everything the home screen needs in one request. */
    public function home(Request $request): JsonResponse
    {
        $cards = fn (Builder $q, int $n = 10) => ProductCardResource::collection(
            $this->withWishlistFlag($q->published()->with(['primaryImage', 'category', 'inventory']), $request)->limit($n)->get()
        );

        $featuredCollections = Collection::published()->where('is_featured', true)->orderBy('sort_order')
            ->withCount(['products' => fn ($q) => $q->published()])->limit(8)->get();

        $section = function (string $slug) use ($request) {
            $c = Collection::published()->where('slug', $slug)->first();
            if (! $c) {
                return null;
            }
            $products = $this->withWishlistFlag($c->products()->published()->with(['primaryImage', 'category', 'inventory']), $request)->limit(10)->get();

            return ['collection' => new CollectionResource($c), 'products' => ProductCardResource::collection($products)];
        };

        return response()->json(['data' => [
            'banners' => BannerResource::collection(Banner::live()->get()),
            'categories' => CategoryResource::collection(Category::active()->whereNull('parent_id')->orderBy('sort_order')->limit(12)->get()),
            'featured_collections' => CollectionResource::collection($featuredCollections),
            'new_arrivals' => $cards(Product::query()->latest('published_at')),
            'trending' => $section('trending-finds') ?? ['collection' => null, 'products' => $cards(Product::query()->orderByDesc('is_featured')->latest('updated_at'))],
            'best_sellers' => $cards(Product::query()->orderByDesc('sales_count')),
            'special_offers' => $cards(Product::query()->whereNotNull('compare_at_price')->whereColumn('compare_at_price', '>', 'price')),
            'recommended' => $cards(Product::query()->where('is_featured', true)->inRandomOrder()),
        ]]);
    }

    public function categories(): JsonResponse
    {
        $cats = Category::active()->whereNull('parent_id')->orderBy('sort_order')
            ->with(['children' => fn ($q) => $q->active()->withCount(['products' => fn ($p) => $p->published()])])
            ->withCount(['products' => fn ($p) => $p->published()])
            ->get();

        return response()->json(['data' => CategoryResource::collection($cats)]);
    }

    public function category(string $slug): CategoryResource
    {
        $cat = Category::active()->where('slug', $slug)->with(['children' => fn ($q) => $q->active()])->firstOrFail();

        return new CategoryResource($cat);
    }

    public function collections(Request $request)
    {
        $q = Collection::published()->orderBy('sort_order')->withCount(['products' => fn ($p) => $p->published()]);
        if ($request->boolean('featured')) {
            $q->where('is_featured', true);
        }

        return CollectionResource::collection($q->paginate(min((int) $request->input('per_page', 20), 50)));
    }

    public function collection(string $slug): CollectionResource
    {
        return new CollectionResource(Collection::published()->where('slug', $slug)->withCount(['products' => fn ($p) => $p->published()])->firstOrFail());
    }

    /** GET /products?search=&category=&collection=&min_price=&max_price=&in_stock=&sort=&page= */
    public function products(Request $request)
    {
        $f = $request->validate([
            'search' => ['nullable', 'string', 'max:100'],
            'category' => ['nullable', 'string', 'max:190'],
            'collection' => ['nullable', 'string', 'max:190'],
            'min_price' => ['nullable', 'integer', 'min:0'],
            'max_price' => ['nullable', 'integer', 'min:0'],
            'in_stock' => ['nullable', 'boolean'],
            'on_sale' => ['nullable', 'boolean'],
            'featured' => ['nullable', 'boolean'],
            'sort' => ['nullable', Rule::in(['newest', 'price_asc', 'price_desc', 'popular', 'name', 'relevance'])],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:50'],
        ]);

        $q = Product::published()->with(['primaryImage', 'category', 'inventory']);

        if ($term = trim($f['search'] ?? '')) {
            $like = '%'.str_replace(['%', '_'], ['\%', '\_'], $term).'%';
            $q->where(function ($w) use ($term, $like) {
                $w->where('name', 'ilike', $like)
                    ->orWhere('short_description', 'ilike', $like)
                    ->orWhereRaw("to_tsvector('simple', coalesce(name,'') || ' ' || coalesce(short_description,'') || ' ' || coalesce(description,'')) @@ plainto_tsquery('simple', ?)", [$term])
                    ->orWhereHas('category', fn ($c) => $c->where('name', 'ilike', $like))
                    ->orWhereHas('variants', fn ($v) => $v->where('sku', 'ilike', $like));
            });
        }
        if (! empty($f['category'])) {
            $cat = Category::active()->where('slug', $f['category'])->orWhere('id', ctype_digit($f['category']) ? (int) $f['category'] : 0)->first();
            $q->whereIn('category_id', $cat ? $cat->descendantIds() : [0]);
        }
        if (! empty($f['collection'])) {
            $q->whereHas('collections', fn ($c) => $c->published()->where('slug', $f['collection']));
        }
        if (isset($f['min_price'])) {
            $q->where('price', '>=', $f['min_price']);
        }
        if (isset($f['max_price'])) {
            $q->where('price', '<=', $f['max_price']);
        }
        if (! empty($f['in_stock'])) {
            $q->whereHas('inventory', fn ($i) => $i->whereColumn('quantity_on_hand', '>', 'quantity_reserved'));
        }
        if (! empty($f['on_sale'])) {
            $q->whereNotNull('compare_at_price')->whereColumn('compare_at_price', '>', 'price');
        }
        if (! empty($f['featured'])) {
            $q->where('is_featured', true);
        }

        match ($f['sort'] ?? ($term ? 'relevance' : 'newest')) {
            'price_asc' => $q->orderBy('price'),
            'price_desc' => $q->orderByDesc('price'),
            'popular' => $q->orderByDesc('sales_count'),
            'name' => $q->orderBy('name'),
            'relevance' => $q->orderByRaw('CASE WHEN name ILIKE ? THEN 0 ELSE 1 END', [($term ?? '').'%'])->orderByDesc('sales_count'),
            default => $q->latest('published_at'),
        };
        $q->orderBy('id');

        return ProductCardResource::collection(
            $this->withWishlistFlag($q, $request)->paginate($f['per_page'] ?? 20)->withQueryString()
        );
    }

    public function product(Request $request, string $slug): JsonResponse
    {
        $product = $this->withWishlistFlag(Product::published(), $request)
            ->where('slug', $slug)
            ->with(['images', 'category', 'collections', 'activeVariants.inventory'])
            ->withAvg(['reviews' => fn ($r) => $r->where('is_approved', true)], 'rating')
            ->withCount(['reviews' => fn ($r) => $r->where('is_approved', true)])
            ->firstOrFail();

        $related = $this->withWishlistFlag(Product::published(), $request)
            ->whereKeyNot($product->id)
            ->where(function ($w) use ($product) {
                $w->where('category_id', $product->category_id)
                    ->orWhereHas('collections', fn ($c) => $c->whereIn('collections.id', $product->collections->pluck('id')));
            })
            ->with(['primaryImage', 'category', 'inventory'])->inRandomOrder()->limit(8)->get();

        return response()->json(['data' => (new ProductResource($product))->resolve($request), 'related' => ProductCardResource::collection($related)->resolve($request)]);
    }

    public function deliveryZones(): JsonResponse
    {
        return response()->json(['data' => DeliveryZoneResource::collection(DeliveryZone::active()->get())]);
    }

    public function settings(SettingsService $settings): JsonResponse
    {
        return response()->json(['data' => $settings->publicSettings()]);
    }

    /** Adds an in_wishlist column for signed-in customers (token is optional on catalogue routes). */
    private function withWishlistFlag($query, Request $request)
    {
        $user = $request->user('sanctum');
        if ($user) {
            $query->addSelect(['in_wishlist' => \App\Models\WishlistItem::selectRaw('1')
                ->join('wishlists', 'wishlists.id', '=', 'wishlist_items.wishlist_id')
                ->whereColumn('wishlist_items.product_id', 'products.id')
                ->where('wishlists.user_id', $user->id)->limit(1)]);
        }

        return $query;
    }
}
