<?php

namespace App\Providers;

use App\Payments\PaymentGatewayManager;
use App\Services\PricingService;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->singleton(PaymentGatewayManager::class);
        $this->app->scoped(PricingService::class); // promotions cached per request
    }

    public function boot(): void
    {
        foreach ([\App\Models\Product::class, \App\Models\Category::class, \App\Models\Collection::class, \App\Models\Promotion::class, \App\Models\Banner::class, \App\Models\DeliveryZone::class, \App\Models\ProductVariant::class] as $model) {
            $model::observe(\App\Observers\AdminAuditObserver::class);
        }

        // N+1 guard: strict for the mobile API (tests fail on a missed eager load), logged elsewhere.
        Model::preventLazyLoading(! $this->app->isProduction());
        Model::handleLazyLoadingViolationUsing(function (Model $model, string $relation) {
            if (request()->is('api/*')) {
                throw new \Illuminate\Database\LazyLoadingViolationException($model, $relation);
            }
            logger()->debug('Lazy loaded '.$model::class.'::'.$relation);
        });
        Model::preventSilentlyDiscardingAttributes(! $this->app->isProduction());

        RateLimiter::for('api', fn (Request $r) => Limit::perMinute(120)->by($r->user()?->id ?: $r->ip()));
        RateLimiter::for('catalogue', fn (Request $r) => Limit::perMinute(180)->by($r->user('sanctum')?->id ?: $r->ip()));
        RateLimiter::for('auth', fn (Request $r) => [
            Limit::perMinute(10)->by($r->ip()),
            Limit::perMinute(5)->by(strtolower((string) $r->input('email')).'|'.$r->ip()),
        ]);
        RateLimiter::for('checkout', fn (Request $r) => Limit::perMinute(10)->by($r->user()?->id ?: $r->ip()));
        RateLimiter::for('webhooks', fn (Request $r) => Limit::perMinute(300)->by($r->ip()));
    }
}
