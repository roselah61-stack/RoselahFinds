<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Blocks disabled accounts from using the API even with a live token. */
class EnsureCustomerToken
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (! $user || ! $user->is_active) {
            $user?->currentAccessToken()?->delete();
            abort(401, 'Your session has ended. Please log in again.');
        }

        return $next($request);
    }
}
