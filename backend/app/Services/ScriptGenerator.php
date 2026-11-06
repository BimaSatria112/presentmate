<?php

namespace App\Services;

use App\Models\GenerationRun;
use App\Models\SectionScript;
use App\Services\Ai\AiGenerationException;
use App\Services\Ai\AiProvider;
use App\Services\Ai\PromptBuilder;
use App\Services\Ai\QuotaService;
use Illuminate\Support\Collection;

class ScriptGenerator
{
    public function __construct(
        private AiProvider $provider,
        private PromptBuilder $prompts,
        private QuotaService $quota,
    ) {
    }

    public function run(GenerationRun $run): void
    {
        $document = $run->document;
        $sections = $document->sections()->get();

        if ($sections->isEmpty()) {
            throw new AiGenerationException('Dokumen tidak memiliki bagian yang dapat diproses.', 'no_sections');
        }

        $chunks = $this->chunk($this->payload($sections, $run->target_minutes));
        $lastKey = array_key_last($chunks);
        $title = pathinfo($document->original_name, PATHINFO_FILENAME);
        $tail = null;

        foreach ($chunks as $i => $chunk) {
            if ($this->provider->consumesQuota()) {
                $this->quota->assertGlobalAvailable();
                $this->quota->recordRequest();
            }

            $prompt = $this->prompts->build($title, $run->style, $chunk, $i === 0, $i === $lastKey, $tail);
            $texts = $this->validated($this->provider->generate($prompt, $chunk), $chunk);

            foreach ($chunk as $item) {
                $text = $texts[$item['id']];

                SectionScript::create([
                    'generation_run_id' => $run->id,
                    'document_section_id' => $item['id'],
                    'position' => $item['position'],
                    'script_text' => $text,
                    'original_ai_text' => $text,
                    'is_edited' => false,
                ]);
            }

            $tail = mb_substr($text, -300);
        }
    }

    /** @return array<int, array{id: int, position: int, title: string, text: string, target_words: int}> */
    private function payload(Collection $sections, int $minutes): array
    {
        $sections = $sections->values();
        $wpm = (int) config('presentmate.ai.words_per_minute');
        $min = (int) config('presentmate.ai.min_words_per_section');

        $total = max($minutes * $wpm, $sections->count() * $min);
        $weights = $sections->map(fn ($s) => max(1, mb_strlen($s->source_text)));
        $sum = $weights->sum();

        return $sections->map(fn ($s, $i) => [
            'id' => $s->id,
            'position' => $s->position,
            'title' => $s->title ?: "Bagian {$s->position}",
            'text' => $s->source_text,
            'target_words' => max($min, (int) round($total * $weights[$i] / $sum)),
        ])->all();
    }

    private function chunk(array $payload): array
    {
        $maxSections = (int) config('presentmate.ai.chunk_max_sections');
        $maxChars = (int) config('presentmate.ai.chunk_max_chars');

        $chunks = [];
        $current = [];
        $chars = 0;

        foreach ($payload as $item) {
            $len = mb_strlen($item['text']);

            if ($current !== [] && (count($current) >= $maxSections || $chars + $len > $maxChars)) {
                $chunks[] = $current;
                $current = [];
                $chars = 0;
            }

            $current[] = $item;
            $chars += $len;
        }

        if ($current !== []) {
            $chunks[] = $current;
        }

        return $chunks;
    }

    /** @return array<int, string> */
    private function validated(array $result, array $chunk): array
    {
        $out = [];

        foreach ($chunk as $item) {
            $text = $result[$item['id']] ?? null;

            if (! is_string($text) || trim($text) === '') {
                throw AiGenerationException::invalidResponse();
            }

            $out[$item['id']] = trim($text);
        }

        return $out;
    }
}