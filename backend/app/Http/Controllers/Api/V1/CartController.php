<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\CartResource;
use App\Models\CartItem;
use App\Models\DeliveryZone;
use App\Models\ProductVariant;
use App\Services\CartService;
use Illuminate\Http\Request;

class CartController extends Controller
{
    public function __construct(private CartService $carts) {}

    public function show(Request $request): CartResource
    {
        $zone = $request->filled('delivery_zone_id') ? DeliveryZone::active()->find($request->integer('delivery_zone_id')) : null;

        return new CartResource($this->carts->summary($request->user(), $zone));
    }

    public function store(Request $request): CartResource
    {
        $data = $request->validate([
            'variant_id' => ['required_without:product_id', 'integer'],
            'product_id' => ['required_without:variant_id', 'integer'],
            'quantity' => ['required', 'integer', 'min:1', 'max:'.CartService::MAX_QTY_PER_LINE],
        ]);

        // product_id alone is allowed for products without options (their single default variant).
        $variant = isset($data['variant_id'])
            ? ProductVariant::findOrFail($data['variant_id'])
            : ProductVariant::where('product_id', $data['product_id'])->where('is_default', true)->firstOrFail();

        $this->carts->add($request->user(), $variant, $data['quantity']);

        return (new CartResource($this->carts->summary($request->user())))->additional(['message' => 'Added to your cart.']);
    }

    public function update(Request $request, CartItem $item): CartResource
    {
        $this->authorize('update', $item);
        $data = $request->validate(['quantity' => ['required', 'integer', 'min:1', 'max:'.CartService::MAX_QTY_PER_LINE]]);
        $this->carts->update($item, $data['quantity']);

        return new CartResource($this->carts->summary($request->user()));
    }

    public function destroy(Request $request, CartItem $item): CartResource
    {
        $this->authorize('delete', $item);
        $this->carts->remove($item);

        return new CartResource($this->carts->summary($request->user()));
    }
}
