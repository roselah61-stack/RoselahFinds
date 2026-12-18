<?php

namespace App\Services;

use App\Models\StoreSetting;
use Illuminate\Support\Facades\Cache;

/** Key/value store settings managed from the admin dashboard, cached for reads. */
class SettingsService
{
    public const DEFAULTS = [
        'store.name' => 'Roselah Finds',
        'store.slogan' => 'Discover Something You Love.',
        'store.email' => null,
        'store.phone' => null,
        'store.whatsapp' => null,
        'store.address' => 'Kampala, Uganda',
        'store.logo_url' => null,
        'store.about' => 'Roselah Finds is a Ugandan store for fashion, accessories, beauty and lifestyle finds.',
        'store.currency' => 'UGX',
        'checkout.minimum_order' => 0,
        'payments.enabled_methods' => ['mtn_momo', 'airtel_money', 'card', 'cash_on_delivery'],
        'notifications.push_enabled' => true,
        'notifications.notify_admin_email' => null,
    ];

    public function get(string $key, mixed $default = null): mixed
    {
        $all = $this->all();

        return array_key_exists($key, $all) && $all[$key] !== null ? $all[$key] : ($default ?? self::DEFAULTS[$key] ?? null);
    }

    public function set(string $key, mixed $value): void
    {
        StoreSetting::updateOrCreate(['key' => $key], ['group' => explode('.', $key)[0], 'value' => $value]);
        Cache::forget('store_settings');
    }

    public function all(): array
    {
        return Cache::rememberForever('store_settings', fn () => array_merge(
            self::DEFAULTS,
            StoreSetting::pluck('value', 'key')->all(),
        ));
    }

    public function enabledPaymentMethods(): array
    {
        $enabled = (array) $this->get('payments.enabled_methods', []);

        // An online method is only offered when its gateway has credentials configured.
        return array_values(array_filter($enabled, function ($m) {
            if ($m === 'cash_on_delivery') {
                return true;
            }

            return app(\App\Payments\PaymentGatewayManager::class)->supports($m);
        }));
    }

    public function publicSettings(): array
    {
        return [
            'store_name' => $this->get('store.name'),
            'slogan' => $this->get('store.slogan'),
            'email' => $this->get('store.email'),
            'phone' => $this->get('store.phone'),
            'whatsapp' => $this->get('store.whatsapp'),
            'address' => $this->get('store.address'),
            'logo_url' => \App\Support\Media::url($this->get('store.logo_url')),
            'about' => $this->get('store.about'),
            'currency' => $this->get('store.currency'),
            'minimum_order' => (int) $this->get('checkout.minimum_order', 0),
            'payment_methods' => $this->enabledPaymentMethods(),
        ];
    }
}
