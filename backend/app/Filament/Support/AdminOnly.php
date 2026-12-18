<?php

namespace App\Filament\Support;

/** Resources and pages only the owner (admin role) can open; staff cannot. */
trait AdminOnly
{
    public static function canAccess(): bool
    {
        return auth()->user()?->isAdmin() ?? false;
    }

    public static function canViewAny(): bool
    {
        return auth()->user()?->isAdmin() ?? false;
    }
}
