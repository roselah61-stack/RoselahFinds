<?php

namespace App\Models;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Order extends Model
{
    use HasFactory;

    protected $guarded = ['id'];

    protected $casts = [
        'status' => OrderStatus::class,
        'payment_status' => OrderPaymentStatus::class,
        'payment_method' => PaymentMethod::class,
        'shipping_address' => 'array',
        'subtotal' => 'integer',
        'discount_total' => 'integer',
        'delivery_fee' => 'integer',
        'total' => 'integer',
        'stock_committed' => 'boolean',
        'reservation_expires_at' => 'datetime',
        'paid_at' => 'datetime',
        'cancelled_at' => 'datetime',
    ];

    public function user(): BelongsTo { return $this->belongsTo(User::class)->withTrashed(); }
    public function items(): HasMany { return $this->hasMany(OrderItem::class); }
    public function payments(): HasMany { return $this->hasMany(Payment::class)->latest('id'); }
    public function statusHistory(): HasMany { return $this->hasMany(OrderStatusHistory::class)->orderBy('id'); }
    public function delivery(): HasOne { return $this->hasOne(Delivery::class); }
    public function deliveryZone(): BelongsTo { return $this->belongsTo(DeliveryZone::class); }

    public function isAwaitingOnlinePayment(): bool
    {
        return $this->payment_method->isOnline()
            && $this->payment_status !== OrderPaymentStatus::Paid
            && $this->status === OrderStatus::Pending;
    }
}
