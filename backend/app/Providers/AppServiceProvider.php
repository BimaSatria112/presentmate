<?php

namespace App\Providers;

use App\Services\Ai\AiGenerationException;
use App\Services\Ai\AiProvider;
use App\Services\Ai\GeminiProvider; // <-- 1. Tambahkan ini di bagian atas
use App\Services\Ai\MockProvider;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(AiProvider::class, function () {
            return match (config('presentmate.ai.provider')) {
                'mock' => new MockProvider(),
                'gemini' => new GeminiProvider(), // <-- 2. Tambahkan baris ini di dalam match
                default => throw AiGenerationException::notConfigured(),
            };
        });
    }

    public function boot(): void
    {
        //
    }
}