<?php

namespace App\Filament\Resources\StaffUsers\Pages;

use App\Filament\Resources\StaffUsers\StaffUserResource;
use App\Models\User;
use App\Services\ActivityLogger;
use Filament\Resources\Pages\CreateRecord;
use Illuminate\Database\Eloquent\Model;

class CreateStaffUser extends CreateRecord
{
    protected static string $resource = StaffUserResource::class;

    protected function handleRecordCreation(array $data): Model
    {
        $user = new User(collect($data)->only(['name', 'email', 'password'])->all());
        $user->forceFill(['role' => $data['role'], 'is_active' => $data['is_active'] ?? true, 'email_verified_at' => now()])->save();
        app(ActivityLogger::class)->log('team.created', $user, "Added {$user->email} as {$data['role']}");

        return $user;
    }
}
