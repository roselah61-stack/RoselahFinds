<?php

namespace App\Notifications;

class StoreAnnouncement extends StoreNotification
{
    public function __construct(public string $heading, public string $message, public string $kind = 'announcement', public array $extra = []) {}

    protected function type(): string { return $this->kind; }
    protected function title(): string { return $this->heading; }
    protected function body(): string { return $this->message; }
    protected function data(): array { return $this->extra; }
}
