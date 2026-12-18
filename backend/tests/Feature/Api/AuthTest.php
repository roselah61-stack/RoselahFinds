<?php

namespace Tests\Feature\Api;

use App\Enums\UserRole;
use App\Models\User;
use App\Notifications\ResetPasswordCode;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_customer_can_register_and_gets_a_token(): void
    {
        $res = $this->postJson('/api/v1/register', [
            'name' => 'Amina N', 'email' => 'amina@example.com', 'phone' => '0772123456',
            'password' => 'secret123', 'password_confirmation' => 'secret123',
        ])->assertCreated()->assertJsonStructure(['data' => ['token', 'user' => ['id', 'name', 'email']]]);

        $this->assertSame(UserRole::Customer, User::firstWhere('email', 'amina@example.com')->role);
        $this->withToken($res->json('data.token'))->getJson('/api/v1/me')->assertOk()->assertJsonPath('data.email', 'amina@example.com');
    }

    public function test_registration_cannot_create_an_admin(): void
    {
        $this->postJson('/api/v1/register', [
            'name' => 'Sneaky', 'email' => 'sneaky@example.com', 'role' => 'admin', 'is_active' => true,
            'password' => 'secret123', 'password_confirmation' => 'secret123',
        ])->assertCreated();

        $this->assertSame(UserRole::Customer, User::firstWhere('email', 'sneaky@example.com')->role);
    }

    public function test_registration_validates_input(): void
    {
        User::factory()->create(['email' => 'taken@example.com']);
        $this->postJson('/api/v1/register', ['name' => '', 'email' => 'taken@example.com', 'password' => 'short', 'password_confirmation' => 'nope'])
            ->assertUnprocessable()->assertJsonValidationErrors(['name', 'email', 'password']);
    }

    public function test_login_and_logout(): void
    {
        User::factory()->create(['email' => 'a@example.com', 'password' => 'secret123']);
        $this->postJson('/api/v1/login', ['email' => 'a@example.com', 'password' => 'wrong'])->assertUnprocessable();

        $token = $this->postJson('/api/v1/login', ['email' => 'a@example.com', 'password' => 'secret123'])->assertOk()->json('data.token');
        $this->withToken($token)->postJson('/api/v1/logout')->assertOk();
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/me')->assertUnauthorized();
    }

    public function test_disabled_account_cannot_log_in(): void
    {
        $u = User::factory()->create(['email' => 'b@example.com', 'password' => 'secret123']);
        $u->forceFill(['is_active' => false])->save();
        $this->postJson('/api/v1/login', ['email' => 'b@example.com', 'password' => 'secret123'])->assertUnprocessable();
    }

    public function test_private_routes_need_a_token(): void
    {
        foreach (['/api/v1/cart', '/api/v1/orders', '/api/v1/wishlist', '/api/v1/profile', '/api/v1/addresses', '/api/v1/notifications'] as $url) {
            $this->getJson($url)->assertUnauthorized();
        }
    }

    public function test_password_reset_with_emailed_code(): void
    {
        Notification::fake();
        $user = User::factory()->create(['email' => 'c@example.com']);
        $this->postJson('/api/v1/forgot-password', ['email' => 'c@example.com'])->assertOk();
        $this->postJson('/api/v1/forgot-password', ['email' => 'nobody@example.com'])->assertOk(); // no account enumeration

        $code = null;
        Notification::assertSentTo($user, ResetPasswordCode::class, function ($n) use (&$code) {
            $code = $n->code;

            return true;
        });

        $this->postJson('/api/v1/reset-password', ['email' => 'c@example.com', 'code' => '000000', 'password' => 'newpass123', 'password_confirmation' => 'newpass123'])
            ->assertUnprocessable();
        $this->postJson('/api/v1/reset-password', ['email' => 'c@example.com', 'code' => $code, 'password' => 'newpass123', 'password_confirmation' => 'newpass123'])
            ->assertOk();
        $this->postJson('/api/v1/login', ['email' => 'c@example.com', 'password' => 'newpass123'])->assertOk();
    }
}
