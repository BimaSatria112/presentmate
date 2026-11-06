<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Document extends Model
{
    protected $fillable = [
        'user_id', 'original_name', 'file_type', 'file_size',
        'storage_path', 'status', 'total_sections', 'extraction_warning',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function sections(): HasMany
    {
        return $this->hasMany(DocumentSection::class)->orderBy('position');
    }

    public function generationRuns(): HasMany
    {
        return $this->hasMany(GenerationRun::class);
    }
}