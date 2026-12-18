@php($ugx = fn ($n) => 'UGX '.number_format($n))
<x-filament-panels::page>
    <div style="display:flex;gap:12px;flex-wrap:wrap;align-items:center">
        <label>Range
            <select wire:model.live="range" style="margin-left:6px;border-radius:8px">
                <option value="7">Last 7 days</option><option value="30">Last 30 days</option>
                <option value="90">Last 90 days</option><option value="365">Last 12 months</option><option value="all">All time</option>
            </select>
        </label>
        <label>Group sales by
            <select wire:model.live="period" style="margin-left:6px;border-radius:8px">
                <option value="day">Day</option><option value="week">Week</option><option value="month">Month</option><option value="year">Year</option>
            </select>
        </label>
    </div>

    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:16px">
        <x-filament::section heading="Revenue">{{ $ugx($totals['revenue']) }}</x-filament::section>
        <x-filament::section heading="Paid orders">{{ $totals['orders'] }}</x-filament::section>
        <x-filament::section heading="Average order">{{ $ugx($totals['average']) }}</x-filament::section>
        <x-filament::section heading="Stock value (at selling price)">{{ $ugx($inventory['stock_value']) }}</x-filament::section>
    </div>

    @php($table = function (string $heading, array $cols, array $rows) { return compact('heading', 'cols', 'rows'); })
    @foreach ([
        $table('Sales by '.$period, ['Period', 'Orders', 'Revenue'], array_map(fn ($r) => [$r['label'], $r['orders'], $ugx($r['revenue'])], $sales)),
        $table('Best-selling products', ['Product', 'Units', 'Revenue'], array_map(fn ($r) => [$r['name'], $r['units'], $ugx($r['revenue'])], $bestSellers)),
        $table('Sales by category', ['Category', 'Units', 'Revenue'], array_map(fn ($r) => [$r['name'], $r['units'], $ugx($r['revenue'])], $byCategory)),
        $table('Sales by collection', ['Collection', 'Units', 'Revenue'], array_map(fn ($r) => [$r['name'], $r['units'], $ugx($r['revenue'])], $byCollection)),
        $table('Orders by status (placed in range)', ['Status', 'Orders', 'Value'], array_map(fn ($r) => [$r['status'], $r['orders'], $ugx($r['value'])], $byStatus)),
        $table('Inventory', ['Measure', 'Value', ''], [
            ['SKUs', $inventory['skus'], ''], ['Units on hand', $inventory['on_hand'], ''], ['Units reserved for unpaid orders', $inventory['reserved'], ''],
            ['Low stock SKUs', $inventory['low_stock'], ''], ['Out of stock SKUs', $inventory['out_of_stock'], ''],
        ]),
    ] as $t)
        <x-filament::section :heading="$t['heading']">
            @if (count($t['rows']))
                <table style="width:100%;font-size:14px;border-collapse:collapse">
                    <thead><tr>@foreach ($t['cols'] as $i => $c)<th style="text-align:{{ $i ? 'right' : 'left' }};padding:6px 4px;border-bottom:1px solid rgba(0,0,0,.1)">{{ $c }}</th>@endforeach</tr></thead>
                    <tbody>
                        @foreach ($t['rows'] as $row)
                            <tr>@foreach ($row as $i => $cell)<td style="text-align:{{ $i ? 'right' : 'left' }};padding:6px 4px;border-bottom:1px solid rgba(0,0,0,.05)">{{ $cell }}</td>@endforeach</tr>
                        @endforeach
                    </tbody>
                </table>
            @else
                <p style="opacity:.7">No data for this range yet.</p>
            @endif
        </x-filament::section>
    @endforeach
</x-filament-panels::page>
