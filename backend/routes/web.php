<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

/*
 * Flutterwave sends the customer here after its hosted payment page (FLUTTERWAVE_REDIRECT_URL).
 * The app's in-app browser closes as soon as it sees this URL. This page only says "return to
 * the app": the query string is never trusted, and the order is marked paid only after the
 * server verifies the transaction with Flutterwave.
 */
Route::get('/payments/complete', fn () => response()->view('payments.complete'))->name('payments.complete');
