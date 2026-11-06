<?php

namespace App\Services\Ai;

use Illuminate\Support\Str;

class MockProvider implements AiProvider
{
    public function name(): string
    {
        return 'mock';
    }

    public function model(): string
    {
        return 'mock-1';
    }

    public function consumesQuota(): bool
    {
        return false;
    }

    public function generate(string $prompt, array $sections): array
    {
        sleep(2); // meniru waktu respons AI agar polling bisa diuji

        $result = [];
        foreach ($sections as $s) {
            $preview = Str::limit((string) preg_replace('/\s+/u', ' ', $s['text']), 160);
            $result[$s['id']] = "[MOCK] Baik, sekarang kita masuk ke bagian \"{$s['title']}\". "
                ."Pada bagian ini dijelaskan: {$preview} (target sekitar {$s['target_words']} kata).";
        }

        return $result;
    }
}