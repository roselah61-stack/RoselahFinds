<?php

use App\Http\Controllers\Api\V1\AddressController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CartController;
use App\Http\Controllers\Api\V1\CatalogueController;
use App\Http\Controllers\Api\V1\CheckoutController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\OrderController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Controllers\Api\V1\WishlistController;
use App\Http\Middleware\EnsureCustomerToken;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->name('api.v1.')->group(function () {
    // Authentication
    Route::middleware('throttle:auth')->group(function () {
        Route::post('register', [AuthController::class, 'register'])->name('register');
        Route::post('login', [AuthController::class, 'login'])->name('login');
        Route::post('forgot-password', [AuthController::class, 'forgotPassword'])->name('password.forgot');
        Route::post('reset-password', [AuthController::class, 'resetPassword'])->name('password.reset');
    });

    // Public catalogue (a token, if sent, adds wishlist flags)
    Route::middleware('throttle:catalogue')->group(function () {
        Route::get('settings', [CatalogueController::class, 'settings']);
        Route::get('home', [CatalogueController::class, 'home']);
        Route::get('categories', [CatalogueController::class, 'categories']);
        Route::get('categories/{slug}', [CatalogueController::class, 'category']);
        Route::get('collections', [CatalogueController::class, 'collections']);
        Route::get('collections/{slug}', [CatalogueController::class, 'collection']);
        Route::get('products', [CatalogueController::class, 'products']);
        Route::get('products/{slug}', [CatalogueController::class, 'product']);
        Route::get('delivery-zones', [CatalogueController::class, 'deliveryZones']);
    });

    // Payment provider callbacks: verified by signature + server-side lookup, no user token.
    Route::post('payments/webhook/{provider}', [PaymentController::class, 'webhook'])
        ->middleware('throttle:webhooks')->name('payments.webhook');

    // Signed-in customers
    Route::middleware(['auth:sanctum', EnsureCustomerToken::class, 'throttle:api'])->group(function () {
        Route::post('logout', [AuthController::class, 'logout']);
        Route::get('me', [AuthController::class, 'me']);

        Route::get('profile', [ProfileController::class, 'show']);
        Route::patch('profile', [ProfileController::class, 'update']);
        Route::post('profile/password', [ProfileController::class, 'changePassword']);
        Route::delete('profile', [ProfileController::class, 'destroy']);

        Route::get('addresses', [AddressController::class, 'index']);
        Route::post('addresses', [AddressController::class, 'store']);
        Route::patch('addresses/{address}', [AddressController::class, 'update']);
        Route::delete('addresses/{address}', [AddressController::class, 'destroy']);

        Route::get('wishlist', [WishlistController::class, 'index']);
        Route::post('wishlist', [WishlistController::class, 'store']);
        Route::delete('wishlist/{product}', [WishlistController::class, 'destroy'])->whereNumber('product');

        Route::get('cart', [CartController::class, 'show']);
        Route::post('cart/items', [CartController::class, 'store']);
        Route::patch('cart/items/{item}', [CartController::class, 'update']);
        Route::delete('cart/items/{item}', [CartController::class, 'destroy']);

        Route::post('checkout', [CheckoutController::class, 'store'])->middleware('throttle:checkout');

        Route::get('orders', [OrderController::class, 'index']);
        Route::get('orders/{order}', [OrderController::class, 'show']);
        Route::post('orders/{order}/cancel', [OrderController::class, 'cancel']);

        Route::post('payments/initiate', [PaymentController::class, 'initiate'])->middleware('throttle:checkout');
        Route::get('payments/{payment}', [PaymentController::class, 'show']);

        Route::get('notifications', [NotificationController::class, 'index']);
        Route::patch('notifications/{id}/read', [NotificationController::class, 'markRead']);
        Route::post('notifications/read-all', [NotificationController::class, 'markAllRead']);
        Route::post('devices', [NotificationController::class, 'registerDevice']);
    });
});
