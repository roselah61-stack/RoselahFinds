<?php

namespace App\Models;

use Illuminate\Support\Str;

/** Generates a unique slug from `name` when none is given. */
trait HasSlug
{
    public static function bootHasSlug(): void
    {
        static::saving(function ($model) {
            if (blank($model->slug)) {
                $base = Str::slug($model->name) ?: Str::random(8);
                $slug = $base;
                $i = 2;
                while (static::withTrashed()->where('slug', $slug)->whereKeyNot($model->getKey())->exists()) {
                    $slug = "{$base}-{$i}";
                    $i++;
                }
                $model->slug = $slug;
            }
        });
    }
}
