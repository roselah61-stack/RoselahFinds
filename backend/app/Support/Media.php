<?php

namespace App\Support;

use Illuminate\Support\Facades\Storage;

/**
 * Images live in object storage (S3-compatible, e.g. Cloudflare R2 or AWS S3; "public" disk locally).
 * The database stores the storage path (or an absolute URL); this turns either into a public URL.
 */
final class Media
{
    public static function disk(): string
    {
        return config('filesystems.media_disk', 'public');
    }

    public static function url(?string $value): ?string
    {
        if (blank($value)) {
            return null;
        }
        if (preg_match('#^https?://#i', $value)) {
            return $value;
        }

        return Storage::disk(self::disk())->url($value);
    }
}
