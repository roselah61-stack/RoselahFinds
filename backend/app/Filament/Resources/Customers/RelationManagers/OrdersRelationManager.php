<?php

namespace App\Filament\Resources\Customers\RelationManagers;

use App\Enums\OrderStatus;
use App\Filament\Resources\Orders\OrderResource;
use App\Filament\Support\Fields;
use Filament\Actions\Action;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class OrdersRelationManager extends RelationManager
{
    protected static string $relationship = 'orders';

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->columns([
                TextColumn::make('order_number')->fontFamily('mono'),
                TextColumn::make('created_at')->dateTime('d M Y'),
                Fields::ugxColumn('total'),
                TextColumn::make('status')->badge()->formatStateUsing(fn (OrderStatus $state) => $state->label())
                    ->color(fn (OrderStatus $state) => OrderResource::statusColor($state)),
            ])
            ->recordActions([Action::make('open')->url(fn ($record) => OrderResource::getUrl('view', ['record' => $record]))]);
    }
}
