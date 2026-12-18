<?php

namespace App\Filament\Pages;

use App\Enums\PaymentMethod;
use App\Filament\Support\AdminOnly;
use App\Filament\Support\Fields;
use App\Payments\PaymentGatewayManager;
use App\Services\ActivityLogger;
use App\Services\SettingsService;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\CheckboxList;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\Toggle;
use Filament\Notifications\Notification;
use Filament\Pages\Page;
use Filament\Schemas\Components\Actions;
use Filament\Schemas\Components\Form;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Text;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use UnitEnum;

class Settings extends Page
{
    use AdminOnly;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedCog6Tooth;

    protected static string|UnitEnum|null $navigationGroup = 'Settings';

    protected static ?string $navigationLabel = 'Store settings';

    protected static ?int $navigationSort = -1;

    public ?array $data = [];

    private const MAP = [
        'store_name' => 'store.name', 'slogan' => 'store.slogan', 'email' => 'store.email', 'phone' => 'store.phone',
        'whatsapp' => 'store.whatsapp', 'address' => 'store.address', 'logo_url' => 'store.logo_url', 'about' => 'store.about',
        'minimum_order' => 'checkout.minimum_order', 'payment_methods' => 'payments.enabled_methods',
        'push_enabled' => 'notifications.push_enabled', 'notify_admin_email' => 'notifications.notify_admin_email',
    ];

    public function mount(SettingsService $settings): void
    {
        $this->form->fill(collect(self::MAP)->map(fn ($key) => $settings->get($key))->all());
    }

    public function form(Schema $schema): Schema
    {
        $gateways = app(PaymentGatewayManager::class);

        return $schema->statePath('data')->components([
            Form::make([
                Section::make('Store')->columns(2)->schema([
                    TextInput::make('store_name')->required(),
                    TextInput::make('slogan'),
                    TextInput::make('email')->email(),
                    TextInput::make('phone')->tel(),
                    TextInput::make('whatsapp')->label('WhatsApp number')->tel(),
                    TextInput::make('address'),
                    Fields::image('logo_url', 'branding')->label('Logo'),
                    Textarea::make('about')->label('About Roselah Finds')->rows(4),
                ]),
                Section::make('Checkout and payments')->columns(2)->schema([
                    TextInput::make('currency')->default('UGX')->disabled()->dehydrated(false)
                        ->helperText('The store works in Ugandan Shillings. All prices are whole shillings.'),
                    Fields::ugx('minimum_order')->label('Minimum order value')->default(0),
                    CheckboxList::make('payment_methods')->label('Payment methods offered')->columnSpanFull()
                        ->options(collect(PaymentMethod::cases())->mapWithKeys(fn ($m) => [$m->value => $m->label()]))
                        ->descriptions(collect(PaymentMethod::cases())->mapWithKeys(fn ($m) => [$m->value => $m === PaymentMethod::CashOnDelivery
                            ? 'Always available'
                            : ($gateways->supports($m->value) ? 'Gateway connected' : 'Not available until payment gateway keys are added on the server')])),
                    Text::make('Delivery fees are set per area under Settings → Delivery areas. Payment gateway keys are server environment variables and are never stored here.')->columnSpanFull(),
                ]),
                Section::make('Notifications')->columns(2)->schema([
                    Toggle::make('push_enabled')->label('Send push notifications to customers'),
                    TextInput::make('notify_admin_email')->label('Email me about new orders')->email(),
                ]),
            ])->livewireSubmitHandler('save')->footer([
                Actions::make([Action::make('save')->label('Save settings')->submit('save')]),
            ]),
        ]);
    }

    public function save(SettingsService $settings): void
    {
        $data = $this->form->getState();
        foreach (self::MAP as $field => $key) {
            if (array_key_exists($field, $data)) {
                $settings->set($key, $data[$field]);
            }
        }
        app(ActivityLogger::class)->log('settings.updated', null, 'Store settings updated', collect($data)->only(array_keys(self::MAP))->all());
        Notification::make()->title('Settings saved')->success()->send();
    }
}
