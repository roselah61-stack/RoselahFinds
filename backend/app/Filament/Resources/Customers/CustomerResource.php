<?php

namespace App\Filament\Resources\Customers;

use App\Enums\UserRole;
use App\Models\User;
use App\Notifications\StoreAnnouncement;
use App\Services\ActivityLogger;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Actions\ViewAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Infolists\Components\TextEntry;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use UnitEnum;

class CustomerResource extends Resource
{
    protected static ?string $model = User::class;

    protected static ?string $modelLabel = 'customer';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedUsers;

    protected static string|UnitEnum|null $navigationGroup = 'Sales';

    protected static ?int $navigationSort = 2;

    protected static ?string $slug = 'customers';

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()->where('role', UserRole::Customer->value)
            ->withCount('orders')->withSum(['orders as spent' => fn ($q) => $q->where('payment_status', 'paid')], 'total');
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('created_at', 'desc')
            ->columns([
                TextColumn::make('name')->searchable()->weight('bold')->description(fn (User $r) => $r->email),
                TextColumn::make('phone')->searchable()->placeholder('—'),
                TextColumn::make('orders_count')->label('Orders')->sortable()->alignEnd(),
                TextColumn::make('spent')->label('Paid total')->sortable()->alignEnd()->formatStateUsing(fn ($state) => 'UGX '.number_format((int) $state)),
                TextColumn::make('created_at')->label('Joined')->date('d M Y')->sortable(),
                IconColumn::make('is_active')->label('Active')->boolean(),
            ])
            ->filters([TernaryFilter::make('is_active')->label('Active')])
            ->recordActions([ViewAction::make()])
            ->headerActions([static::announcementAction()]);
    }

    public static function infolist(Schema $schema): Schema
    {
        return $schema->columns(2)->components([
            Section::make('Customer')->columns(2)->schema([
                TextEntry::make('name'),
                TextEntry::make('email')->copyable(),
                TextEntry::make('phone')->placeholder('—')->copyable(),
                TextEntry::make('created_at')->label('Joined')->dateTime('d M Y'),
                TextEntry::make('last_login_at')->label('Last login')->dateTime('d M Y, H:i')->placeholder('—'),
                TextEntry::make('is_active')->label('Account')->formatStateUsing(fn ($state) => $state ? 'Active' : 'Disabled')->badge()
                    ->color(fn ($state) => $state ? 'success' : 'danger'),
                TextEntry::make('orders_count')->label('Orders'),
                TextEntry::make('spent')->label('Paid total')->formatStateUsing(fn ($state) => 'UGX '.number_format((int) $state)),
            ]),
            Section::make('Addresses')->schema([
                \Filament\Infolists\Components\RepeatableEntry::make('addresses')->hiddenLabel()->placeholder('No saved addresses.')->schema([
                    TextEntry::make('recipient_name')->hiddenLabel()->weight('bold')
                        ->helperText(fn ($record) => $record->phone.' · '.$record->toSingleLine()),
                ]),
            ]),
        ]);
    }

    public static function getRelations(): array
    {
        return [RelationManagers\OrdersRelationManager::class];
    }

    public static function accountActions(): array
    {
        return [
            Action::make('disable')->label('Disable account')->color('danger')->icon(Heroicon::OutlinedNoSymbol)
                ->visible(fn (User $record) => $record->is_active)->requiresConfirmation()
                ->modalDescription('The customer is signed out and cannot log in. Their orders are kept.')
                ->action(function (User $record) {
                    $record->forceFill(['is_active' => false])->save();
                    $record->tokens()->delete();
                    app(ActivityLogger::class)->log('customer.disabled', $record, "Disabled {$record->email}");
                }),
            Action::make('enable')->label('Enable account')->color('success')->icon(Heroicon::OutlinedCheckCircle)
                ->visible(fn (User $record) => ! $record->is_active)
                ->action(function (User $record) {
                    $record->forceFill(['is_active' => true])->save();
                    app(ActivityLogger::class)->log('customer.enabled', $record, "Enabled {$record->email}");
                }),
        ];
    }

    /** Push + in-app message to every active customer (promotions, announcements). */
    public static function announcementAction(): Action
    {
        return Action::make('announce')->label('Send announcement')->icon(Heroicon::OutlinedMegaphone)
            ->schema([
                Select::make('kind')->options(['promotion' => 'Promotion', 'announcement' => 'Store announcement'])->default('promotion')->required(),
                TextInput::make('title')->required()->maxLength(60),
                Textarea::make('message')->required()->maxLength(240)->rows(3),
            ])
            ->requiresConfirmation()->modalDescription('This goes to every active customer as a push notification and in their app inbox.')
            ->action(function (array $data) {
                $n = 0;
                User::where('role', UserRole::Customer->value)->where('is_active', true)->chunkById(200, function ($users) use ($data, &$n) {
                    \Illuminate\Support\Facades\Notification::send($users, new StoreAnnouncement($data['title'], $data['message'], $data['kind']));
                    $n += $users->count();
                });
                app(ActivityLogger::class)->log('announcement.sent', null, $data['title'], $data + ['recipients' => $n]);
                Notification::make()->title("Sent to {$n} customers")->success()->send();
            });
    }

    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListCustomers::route('/'),
            'view' => Pages\ViewCustomer::route('/{record}'),
        ];
    }
}
