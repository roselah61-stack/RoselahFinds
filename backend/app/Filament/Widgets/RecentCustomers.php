<?php

namespace App\Filament\Widgets;

use App\Enums\UserRole;
use App\Models\User;
use Filament\Widgets\Widget;

class RecentCustomers extends Widget
{
    protected static ?int $sort = 5;

    protected string $view = 'filament.widgets.ranked-list';

    protected function getViewData(): array
    {
        $users = User::where('role', UserRole::Customer->value)->latest()->limit(6)->get();

        return [
            'heading' => 'New customers',
            'rows' => $users->map(fn ($u) => ['label' => $u->name, 'value' => $u->created_at->diffForHumans(), 'sub' => $u->email])->all(),
            'empty' => 'No customers yet.',
        ];
    }
}
