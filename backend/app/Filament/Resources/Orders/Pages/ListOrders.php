<?php

namespace App\Filament\Resources\Orders\Pages;

use App\Enums\OrderStatus;
use App\Filament\Resources\Orders\OrderResource;
use Filament\Resources\Pages\ListRecords;
use Filament\Schemas\Components\Tabs\Tab;
use Illuminate\Database\Eloquent\Builder;

class ListOrders extends ListRecords
{
    protected static string $resource = OrderResource::class;

    public function getTabs(): array
    {
        $in = fn (array $s) => fn (Builder $query) => $query->whereIn('status', array_map(fn ($x) => $x->value, $s));

        return [
            'all' => Tab::make('All'),
            'new' => Tab::make('New')->modifyQueryUsing($in([OrderStatus::Pending, OrderStatus::Confirmed])),
            'in_progress' => Tab::make('In progress')->modifyQueryUsing($in([OrderStatus::Processing, OrderStatus::ReadyForDelivery, OrderStatus::Shipped])),
            'delivered' => Tab::make('Delivered')->modifyQueryUsing($in([OrderStatus::Delivered])),
            'cancelled' => Tab::make('Cancelled')->modifyQueryUsing($in([OrderStatus::Cancelled])),
        ];
    }
}
