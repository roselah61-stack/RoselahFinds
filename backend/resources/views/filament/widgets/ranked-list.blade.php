<x-filament-widgets::widget>
    <x-filament::section :heading="$heading">
        @forelse ($rows as $row)
            <div style="display:flex;justify-content:space-between;gap:12px;padding:8px 0;border-bottom:1px solid rgba(0,0,0,.06)">
                <div>
                    <div style="font-weight:600">{{ $row['label'] }}</div>
                    <div style="font-size:12px;opacity:.65">{{ $row['sub'] }}</div>
                </div>
                <div style="font-size:13px;white-space:nowrap">{{ $row['value'] }}</div>
            </div>
        @empty
            <p style="font-size:14px;opacity:.7">{{ $empty }}</p>
        @endforelse
    </x-filament::section>
</x-filament-widgets::widget>
