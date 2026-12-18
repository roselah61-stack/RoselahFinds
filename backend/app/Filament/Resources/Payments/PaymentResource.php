<?php

namespace App\Filament\Resources\Payments;

use App\Enums\PaymentStatus;
use App\Filament\Resources\Orders\OrderResource;
use App\Filament\Support\Fields;
use App\Models\Payment;
use App\Services\PaymentService;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use UnitEnum;

/**
 * Read-only payment log. The only write is "Re-verify with provider", which asks the
 * gateway for the real status and is audited. Online payments cannot be forced to paid.
 */
class PaymentResource extends Resource
{
    protected static ?string $model = Payment::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCreditCard;

    protected static string|UnitEnum|null $navigationGroup = 'Sales';

    protected static ?int $navigationSort = 3;

    public static function canAccess(): bool
    {
        return auth()->user()?->isAdmin() ?? false;
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->modifyQueryUsing(fn ($query) => $query->with(['order', 'reconciler']))
            ->columns([
                TextColumn::make('reference')->searchable()->fontFamily('mono')->copyable(),
                TextColumn::make('order.order_number')->label('Order')->searchable()
                    ->url(fn (Payment $r) => OrderResource::getUrl('view', ['record' => $r->order_id])),
                TextColumn::make('provider')->formatStateUsing(fn ($state) => ucfirst($state))
                    ->description(fn (Payment $r) => $r->method->label()),
                TextColumn::make('provider_reference')->label('Provider ref')->placeholder('—')->searchable()->toggleable(),
                Fields::ugxColumn('amount'),
                TextColumn::make('status')->badge()->color(fn (PaymentStatus $state) => match ($state) {
                    PaymentStatus::Successful => 'success',
                    PaymentStatus::Failed, PaymentStatus::Cancelled, PaymentStatus::Expired => 'danger',
                    default => 'warning',
                })->description(fn (Payment $r) => $r->failure_reason),
                TextColumn::make('verified_at')->label('Verified')->dateTime('d M, H:i')->placeholder('—'),
                TextColumn::make('reconciler.name')->label('Reconciled by')->placeholder('—')->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('created_at')->dateTime('d M Y, H:i')->sortable(),
            ])
            ->filters([
                SelectFilter::make('status')->options(collect(PaymentStatus::cases())->mapWithKeys(fn ($c) => [$c->value => ucfirst($c->value)])),
                SelectFilter::make('provider')->options(['flutterwave' => 'Flutterwave', 'cash' => 'Cash']),
            ])
            ->recordActions([
                Action::make('reverify')->label('Re-verify with provider')->icon(Heroicon::OutlinedShieldCheck)
                    ->visible(fn (Payment $r) => $r->provider !== 'cash' && ! $r->status->isFinal())
                    ->schema([Textarea::make('note')->label('Why are you checking?')->required()->placeholder('Customer says they paid; reference from their SMS is…')])
                    ->action(function (Payment $record, array $data) {
                        $p = app(PaymentService::class)->reconcile($record, auth()->user(), $data['note']);
                        Notification::make()->title('Provider says: '.$p->status->value)->info()->send();
                    }),
            ]);
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return ['index' => Pages\ListPayments::route('/')];
    }
}
