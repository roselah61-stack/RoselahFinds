<?php

namespace App\Filament\Resources\Products\Pages;

use App\Filament\Resources\Products\ProductResource;
use App\Services\InventoryService;
use App\Services\ProductService;
use Filament\Resources\Pages\CreateRecord;

class CreateProduct extends CreateRecord
{
    protected static string $resource = ProductResource::class;

    protected function afterCreate(): void
    {
        app(ProductService::class)->normaliseVariants($this->record);

        // Opening stock is recorded as a normal "receive" movement.
        $inventory = app(InventoryService::class);
        foreach ($this->data['variants'] ?? [] as $row) {
            $qty = (int) ($row['opening_stock'] ?? 0);
            if ($qty > 0 && ($variant = $this->record->variants()->where('sku', $row['sku'])->first())) {
                $inventory->receive($variant, $qty, auth()->user(), 'Opening stock');
            }
        }
    }
}
