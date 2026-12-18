<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductCardResource;
use App\Models\Product;
use App\Models\Wishlist;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class WishlistController extends Controller
{
    public function index(Request $request)
    {
        $wishlist = Wishlist::firstOrCreate(['user_id' => $request->user()->id]);
        $products = $wishlist->products()->published()->with(['primaryImage', 'category', 'inventory'])
            ->orderByDesc('wishlist_items.created_at')->paginate(30);
        $products->getCollection()->each(fn ($p) => $p->in_wishlist = true);

        return ProductCardResource::collection($products);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['product_id' => ['required', 'integer']]);
        $product = Product::published()->findOrFail($data['product_id']);
        $wishlist = Wishlist::firstOrCreate(['user_id' => $request->user()->id]);
        $wishlist->items()->firstOrCreate(['product_id' => $product->id]); // unique index prevents duplicates

        return response()->json(['message' => 'Saved to your wishlist.', 'data' => ['product_id' => $product->id, 'in_wishlist' => true]], 201);
    }

    public function destroy(Request $request, int $product): JsonResponse
    {
        $wishlist = Wishlist::firstOrCreate(['user_id' => $request->user()->id]);
        $wishlist->items()->where('product_id', $product)->delete();

        return response()->json(['message' => 'Removed from your wishlist.', 'data' => ['product_id' => $product, 'in_wishlist' => false]]);
    }
}
