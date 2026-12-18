<?php

namespace App\Filament\Widgets;

use App\Services\ReportService;
use Carbon\Carbon;
use Filament\Widgets\ChartWidget;

class SalesChart extends ChartWidget
{
    protected static ?int $sort = 2;

    protected ?string $heading = 'Sales, last 30 days (UGX)';

    protected int|string|array $columnSpan = 'full';

    protected ?string $maxHeight = '260px';

    protected function getData(): array
    {
        $series = app(ReportService::class)->dailySeries(30);

        return [
            'datasets' => [[
                'label' => 'Sales',
                'data' => array_values($series),
                'borderColor' => '#FF6B81',
                'backgroundColor' => 'rgba(255,107,129,0.15)',
                'fill' => true,
                'tension' => 0.3,
            ]],
            'labels' => array_map(fn ($d) => Carbon::parse($d)->format('d M'), array_keys($series)),
        ];
    }

    protected function getType(): string
    {
        return 'line';
    }
}
