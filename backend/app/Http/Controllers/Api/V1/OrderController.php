<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\OrderStatus;
use App\Exceptions\BusinessRuleException;
use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Services\OrderService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class OrderController extends Controller
{
    /** GET /orders?filter=active|completed|cancelled */
    public function index(Request $request)
    {
        $request->validate(['filter' => ['nullable', Rule::in(['all', 'active', 'completed', 'cancelled'])]]);
        $q = $request->user()->orders()->with(['items', 'payments'])->latest();

        match ($request->input('filter', 'all')) {
            'active' => $q->whereNotIn('status', [OrderStatus::Delivered->value, OrderStatus::Cancelled->value]),
            'completed' => $q->where('status', OrderStatus::Delivered->value),
            'cancelled' => $q->where('status', OrderStatus::Cancelled->value),
            default => null,
        };

        return OrderResource::collection($q->paginate(15));
    }

    public function show(Request $request, Order $order): OrderResource
    {
        $this->authorize('viewOwn', $order);

        return new OrderResource($order->load(['items.product', 'statusHistory', 'delivery', 'payments']));
    }

    /** Customers may cancel only before the store confirms the order. */
    public function cancel(Request $request, Order $order, OrderService $orders): OrderResource
    {
        $this->authorize('viewOwn', $order);
        if ($order->status !== OrderStatus::Pending) {
            throw new BusinessRuleException('This order has already been confirmed. Please contact us to change it.');
        }
        $orders->cancel($order, $request->input('reason') ?: 'Cancelled by customer', $request->user());

        return new OrderResource($order->fresh()->load(['items.product', 'statusHistory', 'delivery', 'payments']));
    }
}
