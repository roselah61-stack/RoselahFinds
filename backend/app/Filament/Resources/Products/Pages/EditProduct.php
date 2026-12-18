<?php

namespace App\Filament\Resources\Products\Pages;

use App\Filament\Resources\Products\ProductResource;
use App\Services\ProductService;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditProduct extends EditRecord
{
    protected static string $resource = ProductResource::class;

    protected function getHeaderActions(): array
    {
        return [ProductResource::receiveStockAction(), DeleteAction::make()];
    }

    protected function afterSave(): void
    {
        app(ProductService::class)->normaliseVariants($this->record);
    }
}
