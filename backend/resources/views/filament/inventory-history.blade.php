<div class="fi-ta-ctn" style="overflow-x:auto">
    <table style="width:100%;font-size:13px;border-collapse:collapse">
        <thead>
            <tr style="text-align:left;border-bottom:1px solid #e5e7eb">
                <th style="padding:6px">When</th><th>Type</th><th style="text-align:right">Change</th>
                <th style="text-align:right">On hand</th><th style="text-align:right">Reserved</th><th style="padding-left:12px">By / note</th>
            </tr>
        </thead>
        <tbody>
        @forelse ($movements as $m)
            <tr style="border-bottom:1px solid #f3f4f6">
                <td style="padding:6px;white-space:nowrap">{{ $m->created_at->timezone(config('app.display_timezone'))->format('d M Y H:i') }}</td>
                <td>{{ ucfirst($m->type->value) }}</td>
                <td style="text-align:right">{{ $m->quantity > 0 ? '+' : '' }}{{ $m->quantity }}</td>
                <td style="text-align:right">{{ $m->on_hand_after }}</td>
                <td style="text-align:right">{{ $m->reserved_after }}</td>
                <td style="padding-left:12px">{{ $m->user?->name ?? 'System' }}{{ $m->note ? ' · '.$m->note : '' }}</td>
            </tr>
        @empty
            <tr><td colspan="6" style="padding:12px">No stock movements yet.</td></tr>
        @endforelse
        </tbody>
    </table>
</div>
