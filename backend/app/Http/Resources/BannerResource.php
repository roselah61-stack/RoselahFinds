<?php

namespace App\Http\Resources;

use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class BannerResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'title' => $this->title,
            'subtitle' => $this->subtitle,
            'image_url' => Media::url($this->image_url),
            'cta_label' => $this->cta_label,
            'link' => ['type' => $this->link_type, 'value' => $this->link_value],
        ];
    }
}
