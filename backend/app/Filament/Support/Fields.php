<?php

namespace App\Filament\Support;

use App\Support\Media;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\TextInput;
use Filament\Tables\Columns\ImageColumn;
use Filament\Tables\Columns\TextColumn;

/** Shared admin field definitions so every screen validates images and money the same way. */
final class Fields
{
    public static function image(string $name, string $directory): FileUpload
    {
        return FileUpload::make($name)
            ->image()
            ->disk(Media::disk())
            ->directory($directory)
            ->visibility('public')
            ->acceptedFileTypes(['image/jpeg', 'image/png', 'image/webp'])
            ->maxSize(5120) // KB
            ->imageResizeMode('contain')
            ->imageResizeTargetWidth('1600')
            ->imageResizeUpscale(false)
            ->imageEditor();
    }

    public static function ugx(string $name): TextInput
    {
        return TextInput::make($name)->integer()->minValue(0)->maxValue(1_000_000_000)->prefix('UGX')->step(500);
    }

    public static function ugxColumn(string $name): TextColumn
    {
        return TextColumn::make($name)->formatStateUsing(fn ($state) => $state === null ? '—' : 'UGX '.number_format((int) $state))->alignEnd();
    }

    public static function imageColumn(string $name): ImageColumn
    {
        return ImageColumn::make($name)->disk(Media::disk())->square()->imageSize(44);
    }
}
