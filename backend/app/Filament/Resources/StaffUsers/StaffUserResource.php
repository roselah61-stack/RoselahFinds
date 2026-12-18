<?php

namespace App\Filament\Resources\StaffUsers;

use App\Enums\UserRole;
use App\Filament\Support\AdminOnly;
use App\Models\User;
use BackedEnum;
use Filament\Actions\EditAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Validation\Rules\Password;
use UnitEnum;

/** Dashboard accounts. Admin = owner (everything). Staff = catalogue, stock and orders only. */
class StaffUserResource extends Resource
{
    use AdminOnly;

    protected static ?string $model = User::class;

    protected static ?string $slug = 'staff';

    protected static ?string $modelLabel = 'team member';

    protected static ?string $navigationLabel = 'Team';

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedIdentification;

    protected static string|UnitEnum|null $navigationGroup = 'Settings';

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()->whereIn('role', [UserRole::Admin->value, UserRole::Staff->value]);
    }

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Section::make()->columns(2)->schema([
                TextInput::make('name')->required(),
                TextInput::make('email')->email()->required()->unique(ignoreRecord: true),
                Select::make('role')->options([UserRole::Admin->value => 'Admin (owner, full access)', UserRole::Staff->value => 'Staff (catalogue, stock, orders)'])
                    ->required()->native(false)->default(UserRole::Staff->value)
                    ->disabled(fn ($record) => $record?->is(auth()->user())),
                Toggle::make('is_active')->default(true)->inline(false)->disabled(fn ($record) => $record?->is(auth()->user())),
                TextInput::make('password')->password()->revealable()
                    ->rule(Password::min(10)->letters()->numbers())
                    ->required(fn (string $operation) => $operation === 'create')
                    ->dehydrated(fn ($state) => filled($state))
                    ->helperText(fn (string $operation) => $operation === 'edit' ? 'Leave empty to keep the current password.' : null),
            ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table->columns([
            TextColumn::make('name')->weight('bold')->description(fn (User $r) => $r->email),
            TextColumn::make('role')->badge()->formatStateUsing(fn ($state) => ucfirst($state->value)),
            TextColumn::make('last_login_at')->dateTime('d M Y, H:i')->placeholder('Never'),
            IconColumn::make('is_active')->boolean(),
        ])->recordActions([EditAction::make()]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListStaffUsers::route('/'),
            'create' => Pages\CreateStaffUser::route('/create'),
            'edit' => Pages\EditStaffUser::route('/{record}/edit'),
        ];
    }
}
