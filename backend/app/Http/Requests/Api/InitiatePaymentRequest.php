<?php

namespace App\Http\Requests\Api;

use App\Enums\PaymentMethod;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class InitiatePaymentRequest extends FormRequest
{
    public function rules(): array
    {
        return [
            'order_id' => ['required', 'integer'],
            'method' => ['required', Rule::enum(PaymentMethod::class)->except([PaymentMethod::CashOnDelivery])],
            'phone' => ['nullable', 'string', 'regex:/^\+?[0-9 ]{9,15}$/'],
            'idempotency_key' => ['required', 'string', 'min:8', 'max:64'],
        ];
    }
}
