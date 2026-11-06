<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\GenerateScriptRequest;
use App\Http\Traits\ApiResponse;
use App\Models\GenerationRun;
use App\Models\SectionScript;
use App\Services\Ai\AiGenerationException;
use App\Services\GenerationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ScriptController extends Controller
{
    use ApiResponse;

    public function __construct(private GenerationService $generation)
    {
    }

    public function generate(GenerateScriptRequest $request, int $id): JsonResponse
    {
        try {
            $run = $this->generation->start(
                $request->user(),
                $id,
                $request->validated('style'),
                (int) $request->validated('target_minutes'),
            );
        } catch (AiGenerationException $e) {
            $status = match ($e->errorCode) {
                'busy' => 409,
                'quota_exceeded' => 429,
                default => 503,
            };

            return $this->error($e->getMessage(), $status);
        }

        return $this->success(['run' => $this->runData($run)], 'Proses pembuatan naskah dimulai.', 202);
    }

    public function run(Request $request, int $id): JsonResponse
    {
        $run = GenerationRun::where('user_id', $request->user()->id)->findOrFail($id);

        return $this->success(['run' => $this->runData($run)]);
    }

    public function scripts(Request $request, int $id): JsonResponse
    {
        $document = $request->user()->documents()->findOrFail($id);

        $run = $document->generationRuns()->where('status', 'completed')->latest('id')->first();
        if ($run === null) {
            return $this->error('Naskah untuk dokumen ini belum tersedia.', 404);
        }

        $items = $run->scripts()->with('section:id,title')->get()
            ->map(fn (SectionScript $s) => $this->scriptData($s))
            ->values();

        return $this->success(['run' => $this->runData($run), 'items' => $items]);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $data = $request->validate([
            'script_text' => ['required', 'string', 'max:20000'],
        ], [
            'script_text.required' => 'Naskah tidak boleh kosong.',
            'script_text.max' => 'Naskah terlalu panjang (maksimal 20.000 karakter).',
        ]);

        $script = SectionScript::whereHas('run', fn ($q) => $q->where('user_id', $request->user()->id))
            ->with('section:id,title')
            ->findOrFail($id);

        $text = trim($data['script_text']);
        if ($text === '') {
            return $this->error('Naskah tidak boleh kosong.', 422);
        }

        $script->update([
            'script_text' => $text,
            'is_edited' => $text !== $script->original_ai_text,
        ]);

        return $this->success(['script' => $this->scriptData($script)], 'Naskah berhasil disimpan.');
    }

    private function runData(GenerationRun $run): array
    {
        return [
            'id' => $run->id,
            'document_id' => $run->document_id,
            'status' => $run->status,
            'style' => $run->style,
            'target_minutes' => $run->target_minutes,
            'progress' => [
                'done' => $run->scripts()->count(),
                'total' => $run->document->total_sections,
            ],
            'error_code' => $run->error_code,
            'error_message' => $run->error_message,
            'started_at' => $run->started_at?->toIso8601String(),
            'finished_at' => $run->finished_at?->toIso8601String(),
        ];
    }

    private function scriptData(SectionScript $s): array
    {
        return [
            'id' => $s->id,
            'position' => $s->position,
            'title' => $s->section?->title,
            'script_text' => $s->script_text,
            'is_edited' => $s->is_edited,
            'word_count' => count(preg_split('/\s+/u', trim($s->script_text), -1, PREG_SPLIT_NO_EMPTY)),
        ];
    }
}