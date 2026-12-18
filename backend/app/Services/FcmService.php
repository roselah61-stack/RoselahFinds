<?php

namespace App\Services;

use App\Models\DeviceToken;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Firebase Cloud Messaging HTTP v1 sender. Authenticates with a Firebase service account
 * (FIREBASE_CREDENTIALS = path to the JSON key). Does nothing when not configured.
 */
class FcmService
{
    public function isConfigured(): bool
    {
        $path = config('services.firebase.credentials');

        return $path && is_readable($path);
    }

    /** @param string[] $tokens */
    public function send(array $tokens, string $title, string $body, array $data = []): void
    {
        if (! $this->isConfigured() || ! $tokens) {
            return;
        }
        $creds = json_decode(file_get_contents(config('services.firebase.credentials')), true);
        $url = "https://fcm.googleapis.com/v1/projects/{$creds['project_id']}/messages:send";
        $accessToken = $this->accessToken($creds);

        foreach ($tokens as $token) {
            $res = Http::withToken($accessToken)->timeout(10)->post($url, ['message' => [
                'token' => $token,
                'notification' => ['title' => $title, 'body' => $body],
                'data' => array_map('strval', $data),
                'android' => ['priority' => 'high', 'notification' => ['channel_id' => 'orders']],
            ]]);
            if ($res->status() === 404 || str_contains((string) $res->body(), 'UNREGISTERED')) {
                DeviceToken::where('token', $token)->delete(); // app uninstalled
            } elseif ($res->failed()) {
                Log::warning('FCM send failed', ['status' => $res->status(), 'body' => $res->body()]);
            }
        }
    }

    private function accessToken(array $creds): string
    {
        return Cache::remember('fcm_access_token', 3000, function () use ($creds) {
            $now = time();
            $b64 = fn ($v) => rtrim(strtr(base64_encode($v), '+/', '-_'), '=');
            $header = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
            $claims = $b64(json_encode([
                'iss' => $creds['client_email'],
                'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                'aud' => 'https://oauth2.googleapis.com/token',
                'iat' => $now,
                'exp' => $now + 3600,
            ]));
            openssl_sign("{$header}.{$claims}", $sig, $creds['private_key'], 'sha256WithRSAEncryption');
            $jwt = "{$header}.{$claims}.".$b64($sig);

            return Http::asForm()->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $jwt,
            ])->throw()->json('access_token');
        });
    }
}
