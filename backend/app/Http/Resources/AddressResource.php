<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class AddressResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'label' => $this->label,
            'recipient_name' => $this->recipient_name,
            'phone' => $this->phone,
            'district' => $this->district,
            'city' => $this->city,
            'area' => $this->area,
            'street' => $this->street,
            'landmark' => $this->landmark,
            'is_default' => $this->is_default,
            'summary' => $this->toSingleLine(),
            'delivery_zone' => $this->deliveryZone ? new DeliveryZoneResource($this->deliveryZone) : null,
        ];
    }
}
