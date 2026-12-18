<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\SoftDeletes;

class Address extends Model
{
    use HasFactory, SoftDeletes;

    protected $fillable = ['delivery_zone_id', 'label', 'recipient_name', 'phone', 'district', 'city', 'area', 'street', 'landmark', 'is_default'];

    protected $casts = ['is_default' => 'boolean'];

    public function user(): BelongsTo { return $this->belongsTo(User::class); }
    public function deliveryZone(): BelongsTo { return $this->belongsTo(DeliveryZone::class); }

    public function toSnapshot(): array
    {
        return [
            'recipient_name' => $this->recipient_name,
            'phone' => $this->phone,
            'district' => $this->district,
            'city' => $this->city,
            'area' => $this->area,
            'street' => $this->street,
            'landmark' => $this->landmark,
            'label' => $this->label,
        ];
    }

    public function toSingleLine(): string
    {
        return collect([$this->street, $this->area, $this->city, $this->district, $this->landmark ? "Near {$this->landmark}" : null])
            ->filter()->implode(', ');
    }
}
