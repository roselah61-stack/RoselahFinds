<?php

namespace App\Filament\Resources\Inventory;

use App\Exceptions\InsufficientStockException;
use App\Models\Inventory;
use App\Services\InventoryService;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\TextInputColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use UnitEnum;

class InventoryResource extends Resource
{
    protected static ?string $model = Inventory::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedArchiveBox;

    protected static string|UnitEnum|null $navigationGroup = 'Catalogue';

    protected static ?int $navigationSort = 4;

    protected static ?string $navigationLabel = 'Inventory';

    protected static ?string $slug = 'inventory';

    protected static ?string $pluralModelLabel = 'Inventory';

    public static function getNavigationBadge(): ?string
    {
        $n = Inventory::whereRaw('quantity_on_hand - quantity_reserved <= low_stock_threshold')
            ->whereHas('variant', fn ($v) => $v->where('is_active', true)->whereHas('product', fn ($p) => $p->where('status', 'published')))->count();

        return $n ?: null;
    }

    public static function getNavigationBadgeColor(): ?string
    {
        return 'warning';
    }

    public static function table(Table $table): Table
    {
        return $table
            ->modifyQueryUsing(fn (Builder $query) => $query->with('variant.product')
                ->whereHas('variant.product')
                ->select('inventory.*')->selectRaw('quantity_on_hand - quantity_reserved as available'))
            ->defaultSort('available')
            ->columns([
                TextColumn::make('variant.product.name')->label('Product')->searchable()->weight('bold')
                    ->description(fn (Inventory $r) => $r->variant?->displayName()),
                TextColumn::make('variant.sku')->label('SKU')->searchable()->fontFamily('mono'),
                TextColumn::make('quantity_on_hand')->label('On hand')->alignEnd()->sortable(),
                TextColumn::make('quantity_reserved')->label('Reserved')->alignEnd()->sortable()
                    ->tooltip('Held for orders waiting for payment'),
                TextColumn::make('available')->label('Available')->alignEnd()->sortable()->badge()
                    ->color(fn (Inventory $r) => $r->available() <= 0 ? 'danger' : ($r->isLow() ? 'warning' : 'success')),
                TextInputColumn::make('low_stock_threshold')->label('Alert at')->type('number')->rules(['integer', 'min:0', 'max:10000']),
            ])
            ->filters([
                Filter::make('low')->label('Low stock')->query(fn (Builder $query) => $query->whereRaw('quantity_on_hand - quantity_reserved between 1 and low_stock_threshold')),
                Filter::make('out')->label('Out of stock')->query(fn (Builder $query) => $query->whereRaw('quantity_on_hand - quantity_reserved <= 0')),
            ])
            ->recordActions([
                Action::make('receive')->label('Receive')->icon(Heroicon::OutlinedArrowDownTray)
                    ->schema([TextInput::make('quantity')->integer()->minValue(1)->required(), TextInput::make('note')])
                    ->action(function (Inventory $record, array $data) {
                        app(InventoryService::class)->receive($record->variant, (int) $data['quantity'], auth()->user(), $data['note'] ?? null);
                        Notification::make()->title('Stock received')->success()->send();
                    }),
                Action::make('adjust')->label('Adjust')->icon(Heroicon::OutlinedAdjustmentsHorizontal)->color('gray')
                    ->schema([
                        TextInput::make('counted')->label('Counted on the shelf')->integer()->minValue(0)->required()
                            ->default(fn (Inventory $record) => $record->quantity_on_hand),
                        TextInput::make('note')->label('Reason')->required()->placeholder('Stock count, damaged item…'),
                    ])
                    ->action(function (Inventory $record, array $data) {
                        try {
                            app(InventoryService::class)->adjust($record->variant, (int) $data['counted'] - $record->quantity_on_hand, auth()->user(), $data['note']);
                            Notification::make()->title('Stock adjusted')->success()->send();
                        } catch (InsufficientStockException $e) {
                            Notification::make()->title($e->getMessage())->danger()->send();
                        }
                    }),
                Action::make('history')->label('History')->icon(Heroicon::OutlinedClock)->color('gray')
                    ->modalSubmitAction(false)->modalCancelActionLabel('Close')
                    ->modalContent(fn (Inventory $record) => view('filament.inventory-history', [
                        'movements' => $record->variant->movements()->with('user')->latest('id')->limit(50)->get(),
                    ])),
            ]);
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return ['index' => Pages\ListInventory::route('/')];
    }
}
