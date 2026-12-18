<?php

namespace App\Filament\Widgets;

use App\Enums\OrderStatus;
use App\Filament\Resources\Orders\OrderResource;
use App\Models\Order;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Filament\Widgets\TableWidget;

class RecentOrders extends TableWidget
{
    protected static ?int $sort = 3;

    protected int|string|array $columnSpan = 'full';

    public function table(Table $table): Table
    {
        return $table
            ->heading('Recent orders')
            ->query(Order::query()->latest()->limit(8))
            ->paginated(false)
            ->recordUrl(fn (Order $r) => OrderResource::getUrl('view', ['record' => $r]))
            ->columns([
                TextColumn::make('order_number')->fontFamily('mono'),
                TextColumn::make('contact_name')->label('Customer'),
                TextColumn::make('created_at')->since()->label('Placed'),
                TextColumn::make('total')->formatStateUsing(fn ($state) => 'UGX '.number_format($state))->alignEnd(),
                TextColumn::make('status')->badge()->formatStateUsing(fn (OrderStatus $state) => $state->label())
                    ->color(fn (OrderStatus $state) => OrderResource::statusColor($state)),
            ]);
    }
}
