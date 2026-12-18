<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

/** Mobile-friendly reset: a 6-digit code the customer types into the app. */
class ResetPasswordCode extends Notification
{
    use Queueable;

    public function __construct(public string $code) {}

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Your Roselah Finds password reset code')
            ->greeting('Hello '.$notifiable->name.',')
            ->line('Use this code in the Roselah Finds app to choose a new password:')
            ->line("**{$this->code}**")
            ->line('The code expires in 60 minutes. If you did not ask for it, you can ignore this email.');
    }
}
