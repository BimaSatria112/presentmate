<?php

namespace App\Jobs;

use App\Models\GenerationRun;
use App\Models\SectionScript;
use App\Services\Ai\AiGenerationException;
use App\Services\Ai\AiProvider;
use App\Services\ScriptGenerator;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Throwable;

class GenerateScriptJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;      // tidak ada pengulangan otomatis (hemat kuota)
    public int $timeout = 600;

    public function __construct(public int $runId)
    {
    }

    public function handle(ScriptGenerator $generator, AiProvider $provider): void
    {
        $run = GenerationRun::find($this->runId);
        if ($run === null || $run->status !== 'queued') {
            return;
        }

        $run->update([
            'status' => 'processing',
            'started_at' => now(),
            'provider' => $provider->name(),
            'model' => $provider->model(),
        ]);
        $run->document->update(['status' => 'generating']);

        try {
            $generator->run($run);
        } catch (AiGenerationException $e) {
            $this->markFailed($run, $e->errorCode, $e->getMessage());

            return;
        } catch (Throwable $e) {
            report($e);
            $this->markFailed($run, 'internal_error', 'Terjadi kesalahan saat membuat naskah. Silakan coba lagi.');

            return;
        }

        $run->update(['status' => 'completed', 'finished_at' => now()]);
        $run->document->update(['status' => 'completed']);
    }

    /** Dipanggil Laravel jika job gagal di luar handle() (timeout, provider salah konfigurasi, dll). */
    public function failed(Throwable $e): void
    {
        $run = GenerationRun::find($this->runId);
        if ($run === null || in_array($run->status, ['completed', 'failed'], true)) {
            return;
        }

        if ($e instanceof AiGenerationException) {
            $this->markFailed($run, $e->errorCode, $e->getMessage());

            return;
        }

        report($e);
        $this->markFailed($run, 'internal_error', 'Proses pembuatan naskah terhenti. Silakan coba lagi.');
    }

    private function markFailed(GenerationRun $run, string $code, string $message): void
    {
        // Hasil parsial dibuang agar tidak ada naskah setengah jadi yang tampak berhasil.
        SectionScript::where('generation_run_id', $run->id)->delete();

        $run->update([
            'status' => 'failed',
            'error_code' => $code,
            'error_message' => $message,
            'finished_at' => now(),
        ]);

        $document = $run->document;
        $document->update([
            'status' => $document->generationRuns()->where('status', 'completed')->exists()
                ? 'completed'
                : 'extracted',
        ]);
    }
}