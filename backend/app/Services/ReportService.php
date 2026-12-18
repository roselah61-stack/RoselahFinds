<?php

namespace App\Services;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Sales figures for the dashboard and reports. "Sales" = paid orders that were not
 * cancelled, dated by when payment was received, in the store's local time zone.
 */
class ReportService
{
    private function tz(): string
    {
        return config('app.display_timezone');
    }

    private function paid()
    {
        return DB::table('orders')
            ->where('payment_status', OrderPaymentStatus::Paid->value)
            ->where('status', '!=', OrderStatus::Cancelled->value);
    }

    public function totals(?CarbonImmutable $from = null, ?CarbonImmutable $to = null): array
    {
        $q = $this->paid()->when($from, fn ($q) => $q->where('paid_at', '>=', $from->utc()))->when($to, fn ($q) => $q->where('paid_at', '<', $to->utc()));
        $row = $q->selectRaw('count(*) as orders, coalesce(sum(total),0) as revenue')->first();

        return ['orders' => (int) $row->orders, 'revenue' => (int) $row->revenue, 'average' => $row->orders ? intdiv((int) $row->revenue, (int) $row->orders) : 0];
    }

    /** @param 'day'|'week'|'month'|'year' $period */
    public function salesBy(string $period, int $limit = 30): array
    {
        $tz = $this->tz();
        $bucket = "date_trunc('{$period}', paid_at AT TIME ZONE 'UTC' AT TIME ZONE '{$tz}')";

        return $this->paid()->whereNotNull('paid_at')
            ->selectRaw("{$bucket} as bucket, count(*) as orders, sum(total) as revenue")
            ->groupByRaw($bucket)->orderByRaw("{$bucket} desc")->limit($limit)->get()
            ->map(fn ($r) => ['period' => CarbonImmutable::parse($r->bucket), 'orders' => (int) $r->orders, 'revenue' => (int) $r->revenue])
            ->all();
    }

    /** Daily revenue for the last $days days, zero-filled, oldest first (for charts). */
    public function dailySeries(int $days = 30): array
    {
        $byDay = collect($this->salesBy('day', $days))->keyBy(fn ($r) => $r['period']->format('Y-m-d'));
        $today = CarbonImmutable::now($this->tz())->startOfDay();
        $out = [];
        for ($i = $days - 1; $i >= 0; $i--) {
            $d = $today->subDays($i)->format('Y-m-d');
            $out[$d] = $byDay[$d]['revenue'] ?? 0;
        }

        return $out;
    }

    public function bestSellers(int $limit = 10, ?CarbonImmutable $from = null): array
    {
        return DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->where('orders.payment_status', OrderPaymentStatus::Paid->value)
            ->where('orders.status', '!=', OrderStatus::Cancelled->value)
            ->when($from, fn ($q) => $q->where('orders.paid_at', '>=', $from->utc()))
            ->selectRaw('order_items.product_id, max(order_items.product_name) as name, sum(order_items.quantity) as units, sum(order_items.line_total) as revenue')
            ->groupBy('order_items.product_id')->orderByDesc('units')->limit($limit)->get()
            ->map(fn ($r) => ['name' => $r->name, 'units' => (int) $r->units, 'revenue' => (int) $r->revenue])->all();
    }

    public function salesByCategory(?CarbonImmutable $from = null): array
    {
        return DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->leftJoin('products', 'products.id', '=', 'order_items.product_id')
            ->leftJoin('categories', 'categories.id', '=', 'products.category_id')
            ->where('orders.payment_status', OrderPaymentStatus::Paid->value)
            ->where('orders.status', '!=', OrderStatus::Cancelled->value)
            ->when($from, fn ($q) => $q->where('orders.paid_at', '>=', $from->utc()))
            ->selectRaw("coalesce(categories.name, 'Uncategorised') as name, sum(order_items.quantity) as units, sum(order_items.line_total) as revenue")
            ->groupByRaw("coalesce(categories.name, 'Uncategorised')")->orderByDesc('revenue')->get()
            ->map(fn ($r) => ['name' => $r->name, 'units' => (int) $r->units, 'revenue' => (int) $r->revenue])->all();
    }

    public function salesByCollection(?CarbonImmutable $from = null): array
    {
        return DB::table('order_items')
            ->join('orders', 'orders.id', '=', 'order_items.order_id')
            ->join('collection_product', 'collection_product.product_id', '=', 'order_items.product_id')
            ->join('collections', 'collections.id', '=', 'collection_product.collection_id')
            ->where('orders.payment_status', OrderPaymentStatus::Paid->value)
            ->where('orders.status', '!=', OrderStatus::Cancelled->value)
            ->when($from, fn ($q) => $q->where('orders.paid_at', '>=', $from->utc()))
            ->selectRaw('collections.name as name, sum(order_items.quantity) as units, sum(order_items.line_total) as revenue')
            ->groupBy('collections.name')->orderByDesc('revenue')->get()
            ->map(fn ($r) => ['name' => $r->name, 'units' => (int) $r->units, 'revenue' => (int) $r->revenue])->all();
    }

    public function ordersByStatus(?CarbonImmutable $from = null): array
    {
        return DB::table('orders')->when($from, fn ($q) => $q->where('created_at', '>=', $from->utc()))
            ->selectRaw('status, count(*) as orders, sum(total) as value')->groupBy('status')->get()
            ->map(fn ($r) => ['status' => OrderStatus::from($r->status)->label(), 'orders' => (int) $r->orders, 'value' => (int) $r->value])->all();
    }

    public function inventory(): array
    {
        $rows = DB::table('inventory')
            ->join('product_variants', 'product_variants.id', '=', 'inventory.product_variant_id')
            ->join('products', 'products.id', '=', 'product_variants.product_id')
            ->whereNull('products.deleted_at')->whereNull('product_variants.deleted_at')
            ->selectRaw('sum(inventory.quantity_on_hand) as on_hand, sum(inventory.quantity_reserved) as reserved,
                sum(inventory.quantity_on_hand * coalesce(product_variants.price, products.price)) as stock_value,
                sum(case when inventory.quantity_on_hand - inventory.quantity_reserved <= 0 then 1 else 0 end) as out_of_stock,
                sum(case when inventory.quantity_on_hand - inventory.quantity_reserved between 1 and inventory.low_stock_threshold then 1 else 0 end) as low_stock,
                count(*) as skus')
            ->first();

        return array_map('intval', (array) $rows);
    }
}
