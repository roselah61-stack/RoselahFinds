<?php

namespace App\Services;

use App\Models\AdminActivityLog;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;

/** Audit trail for important actions taken in the admin dashboard. */
class ActivityLogger
{
    public function log(string $action, ?Model $subject = null, ?string $description = null, array $properties = [], ?User $by = null): AdminActivityLog
    {
        return AdminActivityLog::create([
            'user_id' => $by?->id ?? auth()->id(),
            'action' => $action,
            'subject_type' => $subject?->getMorphClass(),
            'subject_id' => $subject?->getKey(),
            'description' => $description,
            'properties' => $properties ?: null,
            'ip_address' => request()?->ip(),
        ]);
    }
}
