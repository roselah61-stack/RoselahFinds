<?php

namespace App\Filament\Resources\Banners;

use App\Filament\Support\Fields;
use App\Models\Banner;
use BackedEnum;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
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

class BannerResource extends Resource
{
    protected static ?string $model = Banner::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedPhoto;

    protected static string|UnitEnum|null $navigationGroup = 'Marketing';

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->schema([
                TextInput::make('title')->required()->maxLength(80),
                TextInput::make('subtitle')->maxLength(140),
                Fields::image('image_url', 'banners')->label('Banner image (wide, about 1200×600)')->required()->columnSpanFull(),
                TextInput::make('cta_label')->label('Button text')->placeholder('Shop now')->maxLength(30),
                Select::make('link_type')->label('Opens')->native(false)->live()->default('none')->options([
                    'none' => 'Nothing', 'collection' => 'A collection', 'category' => 'A category', 'product' => 'A product', 'url' => 'A web link',
                ]),
                Select::make('link_value')->label('Collection')->visible(fn (Get $get) => $get('link_type') === 'collection')
                    ->options(fn () => \App\Models\Collection::pluck('name', 'slug'))->searchable(),
                Select::make('link_value')->label('Category')->visible(fn (Get $get) => $get('link_type') === 'category')
                    ->options(fn () => \App\Models\Category::pluck('name', 'slug'))->searchable(),
                Select::make('link_value')->label('Product')->visible(fn (Get $get) => $get('link_type') === 'product')
                    ->getSearchResultsUsing(fn (string $s) => \App\Models\Product::where('name', 'ilike', "%{$s}%")->limit(20)->pluck('name', 'slug'))
                    ->getOptionLabelUsing(fn ($value) => \App\Models\Product::firstWhere('slug', $value)?->name)->searchable(),
                TextInput::make('link_value')->label('Web link')->url()->visible(fn (Get $get) => $get('link_type') === 'url'),
                DateTimePicker::make('starts_at')->seconds(false),
                DateTimePicker::make('ends_at')->seconds(false)->after('starts_at'),
                TextInput::make('sort_order')->label('Display order')->integer()->default(0),
                Toggle::make('is_active')->default(true)->inline(false),
            ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('sort_order')->reorderable('sort_order')
            ->columns([
                Fields::imageColumn('image_url')->label('')->imageWidth(120)->imageHeight(56),
                TextColumn::make('title')->weight('bold')->description(fn (Banner $r) => $r->subtitle),
                TextColumn::make('link_type')->label('Opens')->formatStateUsing(fn ($state, Banner $r) => $state === 'none' ? '—' : ucfirst($state).': '.$r->link_value),
                TextColumn::make('ends_at')->label('Ends')->dateTime('d M Y')->placeholder('—'),
                ToggleColumn::make('is_active')->label('Active'),
            ])
            ->recordActions([EditAction::make(), DeleteAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListBanners::route('/'),
            'create' => Pages\CreateBanner::route('/create'),
            'edit' => Pages\EditBanner::route('/{record}/edit'),
        ];
    }
}
