<?php

namespace App\Notifications;

use App\Notifications\Channels\FcmChannel;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Notifications\Notification;

/**
 * Base for customer notifications: saved in the notifications table (in-app inbox)
 * and pushed through FCM. Subclasses describe title/body/type/data.
 */
abstract class StoreNotification extends Notification implements ShouldQueue
{
    use Queueable;

    abstract protected function title(): string;

    abstract protected function body(): string;

    abstract protected function type(): string; // order|payment|promotion|announcement

    protected function data(): array
    {
        return [];
    }

    public function via(object $notifiable): array
    {
        return ['database', FcmChannel::class];
    }

    public function toArray(object $notifiable): array
    {
        return ['type' => $this->type(), 'title' => $this->title(), 'body' => $this->body(), 'data' => $this->data()];
    }

    public function toFcm(object $notifiable): array
    {
        return ['title' => $this->title(), 'body' => $this->body(), 'data' => ['type' => $this->type()] + $this->data()];
    }
}
