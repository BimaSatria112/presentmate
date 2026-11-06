<?php

namespace App\Services\Ai;

interface AiProvider
{
    public function name(): string;

    public function model(): string;

    /** True jika provider memakai kuota layanan eksternal (dihitung ke batas global). */
    public function consumesQuota(): bool;

    /**
     * @param  array<int, array{id: int, position: int, title: string, text: string, target_words: int}>  $sections
     * @return array<int, string>  id bagian => naskah
     */
    public function generate(string $prompt, array $sections): array;
}