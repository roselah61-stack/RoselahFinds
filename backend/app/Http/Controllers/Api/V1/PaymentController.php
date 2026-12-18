<?php

namespace App\Http\Controllers\Api\V1;

use App\Enums\PaymentMethod;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\InitiatePaymentRequest;
use App\Http\Resources\PaymentResource;
use App\Models\Order;
use App\Models\Payment;
use App\Services\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function __construct(private PaymentService $payments) {}

    public function initiate(InitiatePaymentRequest $request): JsonResponse
    {
        $order = Order::findOrFail($request->integer('order_id'));
        $this->authorize('viewOwn', $order);

        $payment = $this->payments->initiate(
            $order,
            PaymentMethod::from($request->input('method')),
            $request->input('phone'),
            $request->input('idempotency_key'),
        );

        return (new PaymentResource($payment))->response()->setStatusCode(201);
    }

    /** The app polls this. Each call re-checks with the provider; the app's own view is never trusted. */
    public function show(Request $request, Payment $payment): PaymentResource
    {
        $this->authorize('viewOwn', $payment->order);

        return new PaymentResource($this->payments->refresh($payment));
    }

    public function webhook(Request $request, string $provider): JsonResponse
    {
        abort_unless(array_key_exists($provider, config('payments.gateways')), 404);
        $ok = $this->payments->handleWebhook($provider, $request);

        return response()->json(['received' => $ok], $ok ? 200 : 401);
    }
}
