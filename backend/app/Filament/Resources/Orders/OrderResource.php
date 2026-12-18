<?php

namespace App\Filament\Resources\Orders;

use App\Enums\OrderPaymentStatus;
use App\Enums\OrderStatus;
use App\Enums\PaymentMethod;
use App\Exceptions\BusinessRuleException;
use App\Filament\Support\Fields;
use App\Models\Order;
use App\Services\ActivityLogger;
use App\Services\OrderService;
use App\Services\PaymentService;
use App\Support\Media;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\ViewAction;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Infolists\Components\ImageEntry;
use Filament\Infolists\Components\RepeatableEntry;
use Filament\Infolists\Components\TextEntry;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Grid;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\Filter;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use UnitEnum;

class OrderResource extends Resource
{
    protected static ?string $model = Order::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedReceiptPercent;

    protected static string|UnitEnum|null $navigationGroup = 'Sales';

    protected static ?int $navigationSort = 1;

    protected static ?string $recordTitleAttribute = 'order_number';

    public static function getNavigationBadge(): ?string
    {
        $n = Order::whereIn('status', [OrderStatus::Pending->value, OrderStatus::Confirmed->value])->count();

        return $n ?: null;
    }

    public static function statusColor(OrderStatus $s): string
    {
        return match ($s) {
            OrderStatus::Pending => 'warning',
            OrderStatus::Confirmed, OrderStatus::Processing => 'info',
            OrderStatus::ReadyForDelivery, OrderStatus::Shipped => 'primary',
            OrderStatus::Delivered => 'success',
            OrderStatus::Cancelled => 'danger',
        };
    }

    public static function paymentColor(OrderPaymentStatus $s): string
    {
        return match ($s) {
            OrderPaymentStatus::Paid => 'success',
            OrderPaymentStatus::Failed => 'danger',
            OrderPaymentStatus::Pending => 'warning',
            default => 'gray',
        };
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->modifyQueryUsing(fn (Builder $query) => $query->with('user')->withSum('items as units', 'quantity'))
            ->columns([
                TextColumn::make('order_number')->label('Order')->searchable()->fontFamily('mono')->weight('bold')->copyable(),
                TextColumn::make('created_at')->label('Placed')->dateTime('d M Y, H:i')->sortable(),
                TextColumn::make('contact_name')->label('Customer')->searchable(['contact_name', 'contact_phone', 'contact_email'])
                    ->description(fn (Order $r) => $r->contact_phone),
                TextColumn::make('units')->label('Items')->alignEnd(),
                Fields::ugxColumn('total')->label('Total')->sortable(),
                TextColumn::make('payment_method')->label('Payment')->formatStateUsing(fn (PaymentMethod $state) => $state->label())
                    ->description(fn (Order $r) => ucfirst($r->payment_status->value)),
                TextColumn::make('status')->badge()->formatStateUsing(fn (OrderStatus $state) => $state->label())
                    ->color(fn (OrderStatus $state) => static::statusColor($state)),
            ])
            ->filters([
                SelectFilter::make('status')->options(OrderStatus::options())->multiple(),
                SelectFilter::make('payment_status')->options(collect(OrderPaymentStatus::cases())->mapWithKeys(fn ($c) => [$c->value => ucfirst($c->value)])),
                SelectFilter::make('payment_method')->options(collect(PaymentMethod::cases())->mapWithKeys(fn ($c) => [$c->value => $c->label()])),
                Filter::make('placed')->schema([DatePicker::make('from'), DatePicker::make('until')])
                    ->query(fn (Builder $query, array $data) => $query
                        ->when($data['from'] ?? null, fn ($q, $d) => $q->whereDate('created_at', '>=', $d))
                        ->when($data['until'] ?? null, fn ($q, $d) => $q->whereDate('created_at', '<=', $d))),
            ])
            ->recordActions([ViewAction::make()]);
    }

    public static function infolist(Schema $schema): Schema
    {
        return $schema->columns(3)->components([
            Grid::make(1)->columnSpan(2)->schema([
                Section::make('Items')->schema([
                    RepeatableEntry::make('items')->hiddenLabel()->columns(6)->schema([
                        ImageEntry::make('image_url')->hiddenLabel()->imageSize(48)
                            ->state(fn ($record) => Media::url($record->image_url)),
                        TextEntry::make('product_name')->label('Product')->columnSpan(2)
                            ->helperText(fn ($record) => trim(($record->variant_name ? $record->variant_name.' · ' : '').$record->sku)),
                        TextEntry::make('unit_price')->label('Unit')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                        TextEntry::make('quantity')->label('Qty'),
                        TextEntry::make('line_total')->label('Total')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                    ]),
                    Grid::make(4)->schema([
                        TextEntry::make('subtotal')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                        TextEntry::make('discount_total')->label('Discounts')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                        TextEntry::make('delivery_fee')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                        TextEntry::make('total')->weight('bold')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                    ]),
                ]),
                Section::make('Status history')->schema([
                    RepeatableEntry::make('statusHistory')->hiddenLabel()->columns(4)->schema([
                        TextEntry::make('to_status')->label('Status')->badge()->formatStateUsing(fn ($state) => $state->label()),
                        TextEntry::make('created_at')->label('When')->dateTime('d M Y, H:i'),
                        TextEntry::make('changedBy.name')->label('By')->placeholder('System / customer'),
                        TextEntry::make('note')->placeholder('—'),
                    ]),
                ]),
                Section::make('Payments')->schema([
                    RepeatableEntry::make('payments')->hiddenLabel()->columns(5)->placeholder('No payment attempts yet.')->schema([
                        TextEntry::make('reference')->fontFamily('mono')->copyable(),
                        TextEntry::make('method')->formatStateUsing(fn ($state) => $state->label()),
                        TextEntry::make('amount')->formatStateUsing(fn ($state) => 'UGX '.number_format($state)),
                        TextEntry::make('status')->badge(),
                        TextEntry::make('created_at')->dateTime('d M, H:i')->helperText(fn ($record) => $record->failure_reason),
                    ]),
                ]),
            ]),
            Grid::make(1)->columnSpan(1)->schema([
                Section::make('Order')->schema([
                    TextEntry::make('order_number')->fontFamily('mono')->copyable(),
                    TextEntry::make('status')->badge()->formatStateUsing(fn (OrderStatus $state) => $state->label())->color(fn (OrderStatus $state) => static::statusColor($state)),
                    TextEntry::make('payment_status')->badge()->formatStateUsing(fn ($state) => ucfirst($state->value))->color(fn ($state) => static::paymentColor($state)),
                    TextEntry::make('payment_method')->formatStateUsing(fn (PaymentMethod $state) => $state->label()),
                    TextEntry::make('created_at')->label('Placed')->dateTime('d M Y, H:i'),
                    TextEntry::make('cancellation_reason')->visible(fn (Order $r) => $r->status === OrderStatus::Cancelled),
                ]),
                Section::make('Customer')->schema([
                    TextEntry::make('contact_name')->label('Name'),
                    TextEntry::make('contact_phone')->label('Phone')->copyable(),
                    TextEntry::make('contact_email')->label('Email')->placeholder('—'),
                ]),
                Section::make('Delivery')->schema([
                    TextEntry::make('delivery.address_text')->label('Address'),
                    TextEntry::make('shipping_address.zone')->label('Area'),
                    TextEntry::make('delivery_instructions')->label('Instructions')->placeholder('—'),
                    TextEntry::make('delivery.courier_name')->label('Courier')->placeholder('Not assigned')
                        ->helperText(fn (Order $r) => $r->delivery?->courier_phone),
                    TextEntry::make('delivery.tracking_number')->label('Tracking')->placeholder('—'),
                    TextEntry::make('delivery.scheduled_for')->label('Scheduled')->dateTime('d M Y, H:i')->placeholder('—'),
                ]),
            ]),
        ]);
    }

    /** Header actions for the order page. */
    public static function orderActions(): array
    {
        return [
            Action::make('updateStatus')->label('Update status')->icon(Heroicon::OutlinedArrowPath)
                ->visible(fn (Order $record) => $record->status->allowedTransitions() !== [])
                ->schema(fn (Order $record) => [
                    Select::make('status')->required()->native(false)
                        ->options(collect($record->status->allowedTransitions())
                            ->reject(fn ($s) => $s === OrderStatus::Confirmed && $record->payment_method->isOnline() && $record->payment_status !== OrderPaymentStatus::Paid)
                            ->mapWithKeys(fn ($s) => [$s->value => $s->label()])),
                    Textarea::make('note')->rows(2)->placeholder('Optional note (the customer sees it in their order timeline)'),
                ])
                ->action(function (Order $record, array $data) {
                    try {
                        app(OrderService::class)->transition($record, OrderStatus::from($data['status']), auth()->user(), $data['note'] ?? null);
                        Notification::make()->title('Order updated and customer notified')->success()->send();
                    } catch (BusinessRuleException $e) {
                        Notification::make()->title($e->getMessage())->danger()->send();
                    }
                }),
            Action::make('delivery')->label('Delivery details')->icon(Heroicon::OutlinedTruck)->color('gray')
                ->fillForm(fn (Order $record) => $record->delivery?->only(['courier_name', 'courier_phone', 'tracking_number', 'scheduled_for', 'notes']) ?? [])
                ->schema([
                    TextInput::make('courier_name')->maxLength(120),
                    TextInput::make('courier_phone')->tel()->maxLength(20),
                    TextInput::make('tracking_number')->maxLength(120),
                    DateTimePicker::make('scheduled_for')->seconds(false),
                    Textarea::make('notes')->rows(2),
                ])
                ->action(function (Order $record, array $data) {
                    $record->delivery()->updateOrCreate([], $data + [
                        'recipient_name' => $record->contact_name, 'recipient_phone' => $record->contact_phone,
                        'address_text' => $record->delivery?->address_text ?? '',
                    ]);
                    app(ActivityLogger::class)->log('order.delivery_updated', $record, "Delivery details updated for {$record->order_number}", $data);
                    Notification::make()->title('Delivery details saved')->success()->send();
                }),
            Action::make('cashCollected')->label('Record cash collected')->icon(Heroicon::OutlinedBanknotes)->color('success')
                ->visible(fn (Order $record) => $record->payment_method === PaymentMethod::CashOnDelivery && $record->payment_status !== OrderPaymentStatus::Paid && $record->status !== OrderStatus::Cancelled)
                ->requiresConfirmation()->modalDescription(fn (Order $record) => 'Confirm that UGX '.number_format($record->total).' was received in cash. This is recorded under your name.')
                ->schema([TextInput::make('note')->placeholder('Collected by… (optional)')])
                ->action(function (Order $record, array $data) {
                    app(PaymentService::class)->recordCashCollected($record, auth()->user(), $data['note'] ?? null);
                    Notification::make()->title('Cash payment recorded')->success()->send();
                }),
        ];
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListOrders::route('/'),
            'view' => Pages\ViewOrder::route('/{record}'),
        ];
    }
}
