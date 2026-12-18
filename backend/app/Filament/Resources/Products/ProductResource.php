<?php

namespace App\Filament\Resources\Products;

use App\Enums\ProductStatus;
use App\Filament\Support\Fields;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Services\InventoryService;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\ActionGroup;
use Filament\Actions\BulkAction;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Actions\RestoreAction;
use Filament\Forms\Components\KeyValue;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TagsInput;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ToggleColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TrashedFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection as EloquentCollection;
use Illuminate\Database\Eloquent\SoftDeletingScope;
use Illuminate\Support\Str;
use UnitEnum;

class ProductResource extends Resource
{
    protected static ?string $model = Product::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedShoppingBag;

    protected static string|UnitEnum|null $navigationGroup = 'Catalogue';

    protected static ?int $navigationSort = 1;

    protected static ?string $recordTitleAttribute = 'name';

    public static function form(Schema $schema): Schema
    {
        return $schema->columns(3)->components([
            Grid::make(1)->columnSpan(2)->schema([
                Section::make('Product')->columns(2)->schema([
                    TextInput::make('name')->required()->maxLength(190)->live(onBlur: true)
                        ->afterStateUpdated(fn ($state, $set, $operation) => $operation === 'create' ? $set('slug', Str::slug($state)) : null),
                    TextInput::make('slug')->required()->alphaDash()->unique(ignoreRecord: true),
                    TextInput::make('short_description')->maxLength(500)->columnSpanFull()->helperText('One line shown under the name.'),
                    Textarea::make('description')->rows(6)->columnSpanFull(),
                ]),
                Section::make('Photos')->description('The first photo is the main one. Drag to reorder. JPG, PNG or WebP up to 5 MB.')->schema([
                    Repeater::make('images')->relationship()->hiddenLabel()
                        ->orderColumn('sort_order')->reorderable()->collapsible()->grid(3)
                        ->addActionLabel('Add photo')
                        ->schema([
                            Fields::image('url', 'products')->hiddenLabel()->required(),
                            TextInput::make('alt')->placeholder('Short description (optional)')->maxLength(190),
                        ]),
                ]),
                Section::make('Options and stock')->schema([
                    Toggle::make('has_variants')->label('This product comes in options (e.g. sizes or colours)')->live(),
                    TagsInput::make('option_names')->label('Option names')->placeholder('Size, Colour')
                        ->visible(fn (Get $get) => $get('has_variants'))->requiredIf('has_variants', true),
                    Repeater::make('variants')->relationship()->label(fn (Get $get) => $get('has_variants') ? 'Variants' : 'Stock keeping unit')
                        ->orderColumn('sort_order')->minItems(1)
                        ->maxItems(fn (Get $get) => $get('has_variants') ? 100 : 1)
                        ->defaultItems(1)->columns(4)->addActionLabel('Add variant')
                        ->itemLabel(fn (array $state) => trim(($state['name'] ?? '').' '.($state['sku'] ?? '')) ?: null)
                        ->schema([
                            TextInput::make('sku')->label('SKU')->required()->maxLength(64)
                                ->unique('product_variants', 'sku', ignoreRecord: true)
                                ->default(fn () => 'RF-'.Str::upper(Str::random(6))),
                            TextInput::make('name')->label('Variant name')->placeholder('M / Coral')
                                ->visible(fn (Get $get) => $get('../../has_variants')),
                            Fields::ugx('price')->label('Price override')->placeholder('Same as product')
                                ->visible(fn (Get $get) => $get('../../has_variants')),
                            TextInput::make('opening_stock')->label('Opening stock')->integer()->minValue(0)->default(0)
                                ->dehydrated(false)->visibleOn('create')
                                ->helperText('Later changes go through Inventory, so every movement is recorded.'),
                            KeyValue::make('options')->keyLabel('Option')->valueLabel('Value')->columnSpanFull()
                                ->visible(fn (Get $get) => $get('../../has_variants')),
                            Toggle::make('is_active')->label('Available')->default(true),
                        ]),
                ]),
            ]),
            Grid::make(1)->columnSpan(1)->schema([
                Section::make('Status')->schema([
                    Select::make('status')->options([
                        ProductStatus::Draft->value => 'Draft (hidden)',
                        ProductStatus::Published->value => 'Published',
                        ProductStatus::Archived->value => 'Archived (hidden)',
                    ])->default(ProductStatus::Draft->value)->required()->native(false),
                    Toggle::make('is_featured')->label('Featured'),
                ]),
                Section::make('Pricing')->schema([
                    Fields::ugx('price')->label('Selling price')->required(),
                    Fields::ugx('compare_at_price')->label('Original price')->helperText('Shown crossed out when higher than the selling price.')
                        ->gt('price')->nullable(),
                ]),
                Section::make('Organisation')->schema([
                    Select::make('category_id')->relationship('category', 'name')->searchable()->preload()->required()
                        ->createOptionForm([TextInput::make('name')->required()]),
                    Select::make('collections')->relationship('collections', 'name')->multiple()->preload()->searchable(),
                ]),
            ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->modifyQueryUsing(fn (Builder $query) => $query->with(['primaryImage', 'category', 'inventory']))
            ->columns([
                Fields::imageColumn('primaryImage.url')->label(''),
                TextColumn::make('name')->searchable()->sortable()->weight('bold')
                    ->description(fn (Product $r) => $r->category?->name),
                Fields::ugxColumn('price')->label('Price')->sortable(),
                TextColumn::make('stock')->label('Available')->alignEnd()
                    ->state(fn (Product $r) => $r->inventory->sum(fn ($i) => $i->available()))
                    ->badge()->color(fn ($state) => $state <= 0 ? 'danger' : ($state <= 3 ? 'warning' : 'success')),
                TextColumn::make('status')->badge()->formatStateUsing(fn ($state) => ucfirst($state->value))
                    ->color(fn ($state) => match ($state) { ProductStatus::Published => 'success', ProductStatus::Draft => 'gray', default => 'warning' }),
                ToggleColumn::make('is_featured')->label('Featured'),
                TextColumn::make('sales_count')->label('Sold')->sortable()->alignEnd()->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                SelectFilter::make('status')->options(collect(ProductStatus::cases())->mapWithKeys(fn ($c) => [$c->value => ucfirst($c->value)])),
                SelectFilter::make('category_id')->label('Category')->relationship('category', 'name')->searchable()->preload(),
                SelectFilter::make('collections')->relationship('collections', 'name')->searchable()->preload(),
                Filter::make('low_stock')->label('Low or out of stock')
                    ->query(fn (Builder $query) => $query->whereHas('inventory', fn ($i) => $i->whereRaw('quantity_on_hand - quantity_reserved <= low_stock_threshold'))),
                TrashedFilter::make(),
            ])
            ->recordActions([
                EditAction::make(),
                ActionGroup::make([
                    static::receiveStockAction(),
                    Action::make('publish')->icon(Heroicon::OutlinedEye)
                        ->visible(fn (Product $r) => $r->status !== ProductStatus::Published)
                        ->action(fn (Product $r) => $r->update(['status' => ProductStatus::Published])),
                    Action::make('archive')->icon(Heroicon::OutlinedArchiveBox)->color('warning')->requiresConfirmation()
                        ->modalDescription('Archived products disappear from the app but stay in old orders and reports.')
                        ->visible(fn (Product $r) => $r->status !== ProductStatus::Archived)
                        ->action(fn (Product $r) => $r->update(['status' => ProductStatus::Archived])),
                    DeleteAction::make()->modalDescription('The product is hidden and can be restored. Past orders keep their own copy of its details.'),
                    RestoreAction::make(),
                ]),
            ])
            ->toolbarActions([
                BulkAction::make('publish')->icon(Heroicon::OutlinedEye)
                    ->action(fn (EloquentCollection $records) => $records->each->update(['status' => ProductStatus::Published])),
                BulkAction::make('unpublish')->label('Move to draft')
                    ->action(fn (EloquentCollection $records) => $records->each->update(['status' => ProductStatus::Draft])),
            ]);
    }

    public static function receiveStockAction(): Action
    {
        return Action::make('receiveStock')->label('Receive stock')->icon(Heroicon::OutlinedArrowDownTray)
            ->schema(fn (Product $record) => [
                Select::make('variant_id')->label('Variant')->required()
                    ->options($record->variants()->get()->mapWithKeys(fn (ProductVariant $v) => [$v->id => ($v->displayName() ?? 'Standard').' · '.$v->sku]))
                    ->default($record->variants()->value('id')),
                TextInput::make('quantity')->integer()->minValue(1)->required(),
                TextInput::make('note')->placeholder('Supplier, delivery note… (optional)'),
            ])
            ->action(function (Product $record, array $data) {
                $variant = $record->variants()->findOrFail($data['variant_id']);
                app(InventoryService::class)->receive($variant, (int) $data['quantity'], auth()->user(), $data['note'] ?? null);
                Notification::make()->title('Stock received')->success()->send();
            });
    }

    public static function getGloballySearchableAttributes(): array
    {
        return ['name', 'slug', 'variants.sku'];
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListProducts::route('/'),
            'create' => Pages\CreateProduct::route('/create'),
            'edit' => Pages\EditProduct::route('/{record}/edit'),
        ];
    }

    public static function getRecordRouteBindingEloquentQuery(): Builder
    {
        return parent::getRecordRouteBindingEloquentQuery()->withoutGlobalScopes([SoftDeletingScope::class]);
    }
}
