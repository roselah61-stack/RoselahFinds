<?php

namespace App\Observers;

use App\Services\ActivityLogger;
use Illuminate\Database\Eloquent\Model;

/** Records catalogue and marketing changes made by dashboard users. */
class AdminAuditObserver
{
    public function created(Model $model): void
    {
        $this->log('created', $model);
    }

    public function updated(Model $model): void
    {
        $changes = collect($model->getChanges())->except(['updated_at'])->all();
        if ($changes) {
            $this->log('updated', $model, ['changes' => array_keys($changes), 'new' => $changes]);
        }
    }

    public function deleted(Model $model): void
    {
        $this->log('deleted', $model);
    }

    public function restored(Model $model): void
    {
        $this->log('restored', $model);
    }

    private function log(string $verb, Model $model, array $props = []): void
    {
        $user = auth()->user();
        if (! $user?->isStaff() || app()->runningInConsole() && ! app()->runningUnitTests()) {
            return;
        }
        $type = strtolower(class_basename($model));
        $name = $model->getAttribute('name') ?? $model->getAttribute('title') ?? '#'.$model->getKey();
        app(ActivityLogger::class)->log("{$type}.{$verb}", $model, ucfirst($type)." \"{$name}\" {$verb}", $props, $user);
    }
}
