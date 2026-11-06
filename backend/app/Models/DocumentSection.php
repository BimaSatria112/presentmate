<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DocumentSection extends Model
{
    protected $fillable = ['document_id', 'position', 'title', 'source_text'];

    public function document(): BelongsTo
    {
        return $this->belongsTo(Document::class);
    }

    public function scripts(): HasMany
    {
        return $this->hasMany(SectionScript::class);
    }
}