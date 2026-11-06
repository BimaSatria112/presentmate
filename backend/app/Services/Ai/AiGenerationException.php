<?php

namespace App\Services\Ai;

use RuntimeException;

class AiGenerationException extends RuntimeException
{
    public function __construct(string $message, public readonly string $errorCode)
    {
        parent::__construct($message);
    }

    public static function quota(string $message): self
    {
        return new self($message, 'quota_exceeded');
    }

    public static function busy(): self
    {
        return new self('Naskah untuk dokumen ini sedang dibuat. Mohon tunggu hingga selesai.', 'busy');
    }

    public static function unavailable(): self
    {
        return new self('Layanan AI sedang tidak dapat dihubungi. Silakan coba lagi beberapa saat lagi.', 'provider_unavailable');
    }

    public static function invalidResponse(): self
    {
        return new self('Layanan AI mengembalikan hasil yang tidak lengkap. Silakan coba buat ulang.', 'invalid_response');
    }

    public static function notConfigured(): self
    {
        return new self('Layanan AI belum dikonfigurasi dengan benar di server.', 'not_configured');
    }
}