<?php

namespace App\Filament\Resources\DeliveryZones;

use App\Filament\Support\Fields;
use App\Models\DeliveryZone;
use BackedEnum;
use Filament\Actions\EditAction;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Columns\ToggleColumn;
use Filament\Tables\Table;
use UnitEnum;

class DeliveryZoneResource extends Resource
{
    protected static ?string $model = DeliveryZone::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedMapPin;

    protected static string|UnitEnum|null $navigationGroup = 'Settings';

    protected static ?string $navigationLabel = 'Delivery areas';

    protected static ?string $modelLabel = 'delivery area';

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->schema([
                TextInput::make('name')->required()->maxLength(120)->placeholder('Kampala Central'),
                Fields::ugx('fee')->label('Delivery fee')->required()->default(0),
                TextInput::make('estimated_delivery')->placeholder('Same day / 1–2 days')->maxLength(60),
                TextInput::make('sort_order')->integer()->default(0),
                Textarea::make('description')->rows(2)->placeholder('Areas covered: Nakasero, Kololo, Bugolobi…')->columnSpanFull(),
                Toggle::make('is_active')->default(true),
            ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('sort_order')->reorderable('sort_order')
            ->columns([
                TextColumn::make('name')->weight('bold')->description(fn (DeliveryZone $r) => $r->description),
                Fields::ugxColumn('fee')->label('Fee'),
                TextColumn::make('estimated_delivery')->label('Delivery time')->placeholder('—'),
                ToggleColumn::make('is_active')->label('Active'),
            ])
            ->recordActions([EditAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListDeliveryZones::route('/'),
            'create' => Pages\CreateDeliveryZone::route('/create'),
            'edit' => Pages\EditDeliveryZone::route('/{record}/edit'),
        ];
    }
}
