<?php

namespace App\Notifications\Channels;

use App\Services\FcmService;
use App\Services\SettingsService;
use Illuminate\Notifications\Notification;

class FcmChannel
{
    public function __construct(private FcmService $fcm, private SettingsService $settings) {}

    public function send(object $notifiable, Notification $notification): void
    {
        if (! $this->settings->get('notifications.push_enabled', true) || ! method_exists($notification, 'toFcm')) {
            return;
        }
        $msg = $notification->toFcm($notifiable);
        $this->fcm->send($notifiable->routeNotificationForFcm(), $msg['title'], $msg['body'], $msg['data'] ?? []);
    }
}
