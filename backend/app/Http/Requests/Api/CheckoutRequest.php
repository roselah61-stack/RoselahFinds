<?php

namespace App\Http\Requests\Api;

use App\Enums\PaymentMethod;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class CheckoutRequest extends FormRequest
{
    public function rules(): array
    {
        // Prices and totals are never accepted from the app; the server computes them.
        return [
            'address_id' => ['required', 'integer'],
            'payment_method' => ['required', Rule::enum(PaymentMethod::class)],
            'contact_name' => ['nullable', 'string', 'max:120'],
            'contact_phone' => ['nullable', 'string', 'regex:/^\+?[0-9 ]{9,15}$/'],
            'delivery_instructions' => ['nullable', 'string', 'max:500'],
        ];
    }
}
