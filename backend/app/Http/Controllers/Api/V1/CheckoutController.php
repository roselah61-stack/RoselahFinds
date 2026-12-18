<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\CheckoutRequest;
use App\Http\Resources\OrderResource;
use App\Services\CheckoutService;
use Illuminate\Http\JsonResponse;

class CheckoutController extends Controller
{
    public function store(CheckoutRequest $request, CheckoutService $checkout): JsonResponse
    {
        $order = $checkout->placeOrder($request->user(), $request->validated());
        $order->load(['items.product', 'statusHistory', 'delivery', 'payments']);

        return (new OrderResource($order))->additional(['message' => 'Order placed.'])->response()->setStatusCode(201);
    }
}
