<?php

namespace App\Filament\Widgets;

use App\Enums\OrderStatus;
use App\Enums\ProductStatus;
use App\Models\Order;
use App\Models\Product;
use App\Services\ReportService;
use Carbon\CarbonImmutable;
use Filament\Widgets\StatsOverviewWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class StoreStats extends StatsOverviewWidget
{
    protected static ?int $sort = 1;

    protected function getStats(): array
    {
        $r = app(ReportService::class);
        $tz = config('app.display_timezone');
        $all = $r->totals();
        $month = $r->totals(CarbonImmutable::now($tz)->startOfMonth());
        $today = $r->totals(CarbonImmutable::now($tz)->startOfDay());
        $inv = $r->inventory();
        $series = array_values($r->dailySeries(14));
        $ugx = fn ($n) => 'UGX '.number_format($n);

        return [
            Stat::make('Total sales', $ugx($all['revenue']))->description($all['orders'].' paid orders')->chart($series)->color('primary'),
            Stat::make('This month', $ugx($month['revenue']))->description('Today: '.$ugx($today['revenue'])),
            Stat::make('Pending orders', Order::whereIn('status', [OrderStatus::Pending->value, OrderStatus::Confirmed->value])->count())
                ->description('Waiting to be processed')->color('warning'),
            Stat::make('Total orders', Order::count()),
            Stat::make('Products', Product::where('status', ProductStatus::Published->value)->count())
                ->description(Product::count().' including drafts'),
            Stat::make('Low or out of stock', $inv['low_stock'] + $inv['out_of_stock'])
                ->description($inv['out_of_stock'].' out of stock')->color($inv['out_of_stock'] ? 'danger' : 'success'),
        ];
    }
}
