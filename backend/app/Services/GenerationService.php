<?php

namespace App\Services;

use App\Jobs\GenerateScriptJob;
use App\Models\Document;
use App\Models\GenerationRun;
use App\Models\User;
use App\Services\Ai\AiGenerationException;
use App\Services\Ai\QuotaService;
use Illuminate\Support\Facades\DB;

class GenerationService
{
    public function __construct(private QuotaService $quota)
    {
    }

    /** @throws AiGenerationException */
    public function start(User $user, int $documentId, string $style, int $minutes): GenerationRun
    {
        $run = DB::transaction(function () use ($user, $documentId, $style, $minutes) {
            // Kunci baris dokumen agar dua permintaan bersamaan tidak membuat dua proses.
            $document = Document::where('user_id', $user->id)
                ->whereKey($documentId)
                ->lockForUpdate()
                ->firstOrFail();

            // Proses yang menggantung lebih dari 15 menit tidak lagi dianggap aktif.
            $busy = $document->generationRuns()
                ->whereIn('status', ['queued', 'processing'])
                ->where('created_at', '>', now()->subMinutes(15))
                ->exists();

            if ($busy) {
                throw AiGenerationException::busy();
            }

            $this->quota->assertCanStart($user);

            return $document->generationRuns()->create([
                'user_id' => $user->id,
                'style' => $style,
                'target_minutes' => $minutes,
                'status' => 'queued',
            ]);
        });

        GenerateScriptJob::dispatch($run->id);

        return $run;
    }
}