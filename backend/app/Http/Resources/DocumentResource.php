<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class DocumentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'original_name' => $this->original_name,
            'file_type' => $this->file_type,
            'file_size' => $this->file_size,
            'status' => $this->status,
            'total_sections' => $this->total_sections,
            'warnings' => $this->extraction_warning ? explode("\n", $this->extraction_warning) : [],
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}