<?php

return [
    'max_file_kb' => 10240,   // 10 MB
    'max_sections' => 40,
    'max_chars' => 60000,
    'min_chars' => 30,

    'ai' => [
        'provider' => env('AI_PROVIDER', 'mock'),
        'user_daily_limit' => (int) env('PM_USER_DAILY_LIMIT', 3),
        'global_daily_limit' => (int) env('PM_GLOBAL_DAILY_LIMIT', 80),
        'chunk_max_sections' => 8,
        'chunk_max_chars' => 12000,
        'words_per_minute' => 130,
        'min_words_per_section' => 40,
        'styles' => ['formal_natural', 'formal', 'santai'],

        'gemini' => [
            'key' => env('GEMINI_API_KEY'),
            'model' => env('GEMINI_MODEL', 'gemini-3.8-flash'),
            'timeout' => 90,
        ],
    ],
];