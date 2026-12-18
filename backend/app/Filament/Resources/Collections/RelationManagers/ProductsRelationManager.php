<?php

namespace App\Filament\Resources\Collections\RelationManagers;

use App\Filament\Support\Fields;
use Filament\Actions\AttachAction;
use Filament\Actions\DetachAction;
use Filament\Actions\DetachBulkAction;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

/** Add, remove and drag-to-reorder the products in a collection. */
class ProductsRelationManager extends RelationManager
{
    protected static string $relationship = 'products';

    public function table(Table $table): Table
    {
        return $table
            ->recordTitleAttribute('name')
            ->reorderable('collection_product.sort_order')
            ->defaultSort('collection_product.sort_order')
            ->columns([
                Fields::imageColumn('primaryImage.url')->label(''),
                TextColumn::make('name')->searchable(),
                Fields::ugxColumn('price')->label('Price'),
                TextColumn::make('status')->badge(),
            ])
            ->headerActions([
                AttachAction::make()->label('Add products')->multiple()->preloadRecordSelect()
                    ->recordSelectSearchColumns(['name', 'slug']),
            ])
            ->recordActions([DetachAction::make()->label('Remove')])
            ->toolbarActions([DetachBulkAction::make()->label('Remove selected')]);
    }
}
