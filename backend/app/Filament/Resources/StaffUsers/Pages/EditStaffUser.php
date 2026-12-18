<?php

namespace App\Filament\Resources\StaffUsers\Pages;

use App\Filament\Resources\StaffUsers\StaffUserResource;
use App\Services\ActivityLogger;
use Filament\Resources\Pages\EditRecord;
use Illuminate\Database\Eloquent\Model;

class EditStaffUser extends EditRecord
{
    protected static string $resource = StaffUserResource::class;

    protected function handleRecordUpdate(Model $record, array $data): Model
    {
        $record->fill(collect($data)->only(['name', 'email', 'password'])->all());
        if (! $record->is(auth()->user())) {
            $record->forceFill(collect($data)->only(['role', 'is_active'])->all());
        }
        $record->save();
        if (! $record->is_active) {
            $record->tokens()->delete();
        }
        app(ActivityLogger::class)->log('team.updated', $record, "Updated {$record->email}", collect($data)->except('password')->all());

        return $record;
    }
}
