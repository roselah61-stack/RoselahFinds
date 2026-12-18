<?php

namespace App\Http\Requests\Api;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class AddressRequest extends FormRequest
{
    public function rules(): array
    {
        $req = $this->isMethod('post') ? 'required' : 'sometimes';

        return [
            'label' => ['nullable', 'string', 'max:50'],
            'recipient_name' => [$req, 'string', 'max:120'],
            'phone' => [$req, 'string', 'regex:/^\+?[0-9 ]{9,15}$/'],
            'district' => ['nullable', 'string', 'max:100'],
            'city' => [$req, 'string', 'max:100'],
            'area' => ['nullable', 'string', 'max:190'],
            'street' => ['nullable', 'string', 'max:190'],
            'landmark' => ['nullable', 'string', 'max:190'],
            'delivery_zone_id' => [$req, Rule::exists('delivery_zones', 'id')->where('is_active', true)],
            'is_default' => ['sometimes', 'boolean'],
        ];
    }
}
