<?php

namespace App\Console\Commands;

use App\Services\Ai\AiGenerationException;
use App\Services\Ai\GeminiProvider;
use App\Services\Ai\PromptBuilder;
use App\Services\Ai\QuotaService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Http;

class AiCheck extends Command
{
    protected $signature = 'ai:check {--test : Kirim satu permintaan uji kecil (memakai 1 request kuota)}';

    protected $description = 'Memeriksa konfigurasi Gemini dan daftar model yang tersedia';

    public function handle(QuotaService $quota): int
    {
        $key = (string) config('presentmate.ai.gemini.key');
        $model = (string) config('presentmate.ai.gemini.model');

        if ($key === '') {
            $this->error('GEMINI_API_KEY belum diisi di .env');

            return self::FAILURE;
        }
        $this->info('Key terbaca ('.strlen($key).' karakter).');

        $r = Http::withHeaders(['x-goog-api-key' => $key])->timeout(30)
            ->get('https://generativelanguage.googleapis.com/v1beta/models', ['pageSize' => 200]);

        if (! $r->successful()) {
            $this->error('Gagal menghubungi Gemini. HTTP '.$r->status().': '.(string) $r->json('error.message'));

            return self::FAILURE;
        }

        $models = collect($r->json('models', []))
            ->filter(fn ($m) => in_array('generateContent', $m['supportedGenerationMethods'] ?? [], true))
            ->map(fn ($m) => str_replace('models/', '', $m['name']))
            ->filter(fn ($n) => str_contains($n, 'gemini'))
            ->sort()->values();

        $this->line('Model Gemini yang tersedia untuk key ini:');
        foreach ($models as $m) {
            $this->line(($m === $model ? '  * ' : '    ').$m);
        }

        if (! $models->contains($model)) {
            $this->warn("Model \"{$model}\" tidak ada di daftar. Ganti GEMINI_MODEL di .env dengan salah satu id di atas.");

            return self::FAILURE;
        }
        $this->info("Model \"{$model}\" tersedia.");

        if (! $this->option('test')) {
            $this->line('Tambahkan --test untuk mencoba satu permintaan generasi.');

            return self::SUCCESS;
        }

        $section = [
            'id' => 1, 'position' => 1, 'title' => 'Uji koneksi',
            'text' => 'HTTP adalah protokol komunikasi antara klien dan server. Klien mengirim permintaan dan server membalas dengan respons.',
            'target_words' => 40,
        ];
        $prompt = (new PromptBuilder())->build('Uji', 'formal_natural', [$section], true, true, null);

        try {
            $quota->recordRequest();
            $out = (new GeminiProvider())->generate($prompt, [$section]);
        } catch (AiGenerationException $e) {
            $this->error("Gagal [{$e->errorCode}]: ".$e->getMessage());

            return self::FAILURE;
        }

        $this->info('Respons diterima:');
        $this->line($out[1] ?? '(kosong)');

        return self::SUCCESS;
    }
}