<?php

namespace App\Services;

use App\Models\Document;
use App\Models\DocumentSection;
use App\Models\User;
use App\Services\Documents\DocumentExtractor;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;

class DocumentService
{
    public function __construct(private DocumentExtractor $extractor)
    {
    }

    public function createFromUpload(User $user, UploadedFile $file): Document
    {
        $type = strtolower($file->getClientOriginalExtension());
        $result = $this->extractor->extract($file->getRealPath(), $type);

        return DB::transaction(function () use ($user, $file, $type, $result) {
            $document = $user->documents()->create([
                'original_name' => mb_substr($file->getClientOriginalName(), 0, 255),
                'file_type' => $type,
                'file_size' => $file->getSize(),
                'status' => 'extracted',
                'total_sections' => count($result['sections']),
                'extraction_warning' => $result['warnings'] !== [] ? implode("\n", $result['warnings']) : null,
            ]);

            $now = now();
            $rows = [];
            foreach ($result['sections'] as $i => $section) {
                $rows[] = [
                    'document_id' => $document->id,
                    'position' => $i + 1,
                    'title' => mb_substr($section['title'], 0, 255),
                    'source_text' => $section['text'],
                    'created_at' => $now,
                    'updated_at' => $now,
                ];
            }
            DocumentSection::insert($rows);

            return $document;
        });
    }
}