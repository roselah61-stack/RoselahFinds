<?php

namespace App\Filament\Pages;

use App\Filament\Support\AdminOnly;
use App\Services\ReportService;
use BackedEnum;
use Carbon\CarbonImmutable;
use Filament\Pages\Page;
use Filament\Support\Icons\Heroicon;
use UnitEnum;

class Reports extends Page
{
    use AdminOnly;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedChartBar;

    protected static string|UnitEnum|null $navigationGroup = 'Sales';

    protected static ?int $navigationSort = 4;

    protected string $view = 'filament.pages.reports';

    /** day|week|month|year */
    public string $period = 'day';

    /** 7|30|90|365|all */
    public string $range = '30';

    protected function getViewData(): array
    {
        $r = app(ReportService::class);
        $from = $this->range === 'all' ? null : CarbonImmutable::now(config('app.display_timezone'))->startOfDay()->subDays((int) $this->range - 1);
        $fmt = ['day' => 'D d M Y', 'week' => '\W\e\e\k \o\f d M Y', 'month' => 'F Y', 'year' => 'Y'][$this->period];

        return [
            'totals' => $r->totals($from),
            'sales' => array_map(fn ($row) => $row + ['label' => $row['period']->format($fmt)], $r->salesBy($this->period, 24)),
            'bestSellers' => $r->bestSellers(10, $from),
            'byCategory' => $r->salesByCategory($from),
            'byCollection' => $r->salesByCollection($from),
            'byStatus' => $r->ordersByStatus($from),
            'inventory' => $r->inventory(),
        ];
    }
}
