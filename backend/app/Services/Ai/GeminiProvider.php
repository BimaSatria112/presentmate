<?php

namespace App\Services\Ai;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class GeminiProvider implements AiProvider
{
    private const BASE = 'https://generativelanguage.googleapis.com/v1beta';

    public function name(): string
    {
        return 'gemini';
    }

    public function model(): string
    {
        return (string) config('presentmate.ai.gemini.model');
    }

    public function consumesQuota(): bool
    {
        return true;
    }

    public function generate(string $prompt, array $sections): array
    {
        $key = (string) config('presentmate.ai.gemini.key');
        if ($key === '') {
            throw AiGenerationException::notConfigured();
        }

        try {
            $response = Http::withHeaders(['x-goog-api-key' => $key])
                ->acceptJson()
                ->timeout((int) config('presentmate.ai.gemini.timeout'))
                ->post(self::BASE.'/models/'.$this->model().':generateContent', [
                    'contents' => [['role' => 'user', 'parts' => [['text' => $prompt]]]],
                    'generationConfig' => [
                        'temperature' => 0.7,
                        'maxOutputTokens' => 8192,
                        'responseMimeType' => 'application/json',
                    ],
                ]);
        } catch (ConnectionException $e) {
            Log::warning('Gemini: koneksi gagal atau timeout - '.mb_substr($e->getMessage(), 0, 200));
            throw AiGenerationException::unavailable();
        }

        $status = $response->status();

        if ($status === 429) {
            throw AiGenerationException::quota(
                'Kuota layanan AI gratis sedang mencapai batas. Silakan coba kembali setelah kuota tersedia.'
            );
        }

        if (! $response->successful()) {
            // Pesan teknis hanya masuk log, tidak ditampilkan ke pengguna.
            Log::warning("Gemini: HTTP {$status} - ".(string) $response->json('error.message'));

            throw in_array($status, [400, 401, 403, 404], true)
                ? AiGenerationException::notConfigured()
                : AiGenerationException::unavailable();
        }

        $candidate = $response->json('candidates.0');
        if (! is_array($candidate) || ($candidate['finishReason'] ?? 'STOP') !== 'STOP') {
            Log::warning('Gemini: hasil tidak lengkap, finishReason='.($candidate['finishReason'] ?? 'tidak ada'));

            throw AiGenerationException::invalidResponse();
        }

        $text = '';
        foreach ($candidate['content']['parts'] ?? [] as $part) {
            if (isset($part['text']) && empty($part['thought'])) {
                $text .= $part['text'];
            }
        }

        return $this->parse($text);
    }

    /** @return array<int, string> */
    private function parse(string $text): array
    {
        $text = trim((string) preg_replace('/^```(?:json)?\s*|\s*```$/i', '', trim($text)));
        $data = json_decode($text, true);

        if (! is_array($data) || ! isset($data['scripts']) || ! is_array($data['scripts'])) {
            throw AiGenerationException::invalidResponse();
        }

        $result = [];
        foreach ($data['scripts'] as $item) {
            if (is_array($item) && isset($item['id']) && isset($item['text']) && is_string($item['text'])) {
                $result[(int) $item['id']] = $item['text'];
            }
        }

        return $result;
    }
}