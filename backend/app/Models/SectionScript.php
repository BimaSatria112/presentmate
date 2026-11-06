<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SectionScript extends Model
{
    protected $fillable = [
        'generation_run_id', 'document_section_id', 'position',
        'script_text', 'original_ai_text', 'is_edited',
    ];

    protected function casts(): array
    {
        return ['is_edited' => 'boolean'];
    }

    public function run(): BelongsTo
    {
        return $this->belongsTo(GenerationRun::class, 'generation_run_id');
    }

    public function section(): BelongsTo
    {
        return $this->belongsTo(DocumentSection::class, 'document_section_id');
    }
}