<?php

namespace App\Filament\Resources\Promotions;

use App\Models\Promotion;
use BackedEnum;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ToggleColumn;
use Filament\Tables\Table;
use UnitEnum;

class PromotionResource extends Resource
{
    protected static ?string $model = Promotion::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedTag;

    protected static string|UnitEnum|null $navigationGroup = 'Marketing';

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->description('Running promotions lower prices automatically in the app. When several apply, the customer gets the biggest discount.')->schema([
                TextInput::make('name')->required()->maxLength(120)->helperText('Shown on product cards, e.g. "Festive 20% off".'),
                Toggle::make('is_active')->default(true)->inline(false),
                Select::make('discount_type')->options(['percentage' => 'Percentage off', 'fixed' => 'Fixed amount off (UGX)'])->required()->live()->native(false),
                TextInput::make('discount_value')->required()->integer()->minValue(1)
                    ->maxValue(fn (Get $get) => $get('discount_type') === 'percentage' ? 100 : 100_000_000)
                    ->suffix(fn (Get $get) => $get('discount_type') === 'percentage' ? '%' : 'UGX'),
                DateTimePicker::make('starts_at')->seconds(false),
                DateTimePicker::make('ends_at')->seconds(false)->after('starts_at'),
                Select::make('applies_to')->options(['products' => 'Selected products', 'categories' => 'Selected categories', 'all' => 'Everything in the store'])
                    ->required()->default('products')->live()->native(false)->columnSpanFull(),
                Select::make('products')->relationship('products', 'name')->multiple()->searchable()->preload()
                    ->visible(fn (Get $get) => $get('applies_to') === 'products')->columnSpanFull(),
                Select::make('categories')->relationship('categories', 'name')->multiple()->searchable()->preload()
                    ->visible(fn (Get $get) => $get('applies_to') === 'categories')->columnSpanFull(),
                Textarea::make('description')->rows(2)->columnSpanFull(),
            ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->columns([
                TextColumn::make('name')->searchable()->weight('bold'),
                TextColumn::make('discount_value')->label('Discount')
                    ->formatStateUsing(fn ($state, Promotion $r) => $r->discount_type === 'percentage' ? "{$state}%" : 'UGX '.number_format($state)),
                TextColumn::make('applies_to')->formatStateUsing(fn ($state) => ucfirst($state)),
                TextColumn::make('starts_at')->dateTime('d M Y')->placeholder('Now'),
                TextColumn::make('ends_at')->dateTime('d M Y')->placeholder('No end'),
                ToggleColumn::make('is_active')->label('Active'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListPromotions::route('/'),
            'create' => Pages\CreatePromotion::route('/create'),
            'edit' => Pages\EditPromotion::route('/{record}/edit'),
        ];
    }
}
