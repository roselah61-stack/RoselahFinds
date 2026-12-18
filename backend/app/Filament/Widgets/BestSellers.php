<?php

namespace App\Filament\Widgets;

use App\Services\ReportService;
use Filament\Widgets\Widget;

class BestSellers extends Widget
{
    protected static ?int $sort = 4;

    protected string $view = 'filament.widgets.ranked-list';

    protected function getViewData(): array
    {
        return [
            'heading' => 'Best-selling products',
            'rows' => array_map(fn ($r) => ['label' => $r['name'], 'value' => $r['units'].' sold', 'sub' => 'UGX '.number_format($r['revenue'])], app(ReportService::class)->bestSellers(6)),
            'empty' => 'No paid sales yet.',
        ];
    }
}
