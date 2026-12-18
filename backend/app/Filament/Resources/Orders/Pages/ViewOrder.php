<?php

namespace App\Filament\Resources\Orders\Pages;

use App\Filament\Resources\Orders\OrderResource;
use Filament\Resources\Pages\ViewRecord;

class ViewOrder extends ViewRecord
{
    protected static string $resource = OrderResource::class;

    protected function resolveRecord(int|string $key): \Illuminate\Database\Eloquent\Model
    {
        return \App\Models\Order::with(['items', 'statusHistory.changedBy', 'payments', 'delivery', 'user'])->findOrFail($key);
    }

    protected function getHeaderActions(): array
    {
        return OrderResource::orderActions();
    }

    public function getTitle(): string
    {
        return 'Order '.$this->record->order_number;
    }
}
