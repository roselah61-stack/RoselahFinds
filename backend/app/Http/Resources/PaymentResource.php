<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class PaymentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'reference' => $this->reference,
            'method' => $this->method->value,
            'method_label' => $this->method->label(),
            'amount' => Money::make($this->amount),
            'status' => $this->status->value,
            'is_final' => $this->status->isFinal(),
            'redirect_url' => $this->status->isFinal() ? null : $this->redirect_url,
            'message' => $this->failure_reason,
            'created_at' => $this->created_at->toIso8601String(),
        ];
    }
}
