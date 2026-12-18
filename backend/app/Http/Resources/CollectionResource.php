<?php

namespace App\Http\Resources;

use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class CollectionResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'slug' => $this->slug,
            'description' => $this->description,
            'banner_url' => Media::url($this->banner_url),
            'cover_url' => Media::url($this->cover_url),
            'is_featured' => $this->is_featured,
            'products_count' => $this->whenCounted('products'),
            'products' => ProductCardResource::collection($this->whenLoaded('products')),
        ];
    }
}
