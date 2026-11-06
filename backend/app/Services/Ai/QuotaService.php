<?php

namespace App\Services\Ai;

use App\Models\GenerationRun;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class QuotaService
{
    /** Proses gagal karena penyebab ini tidak mengurangi jatah pengguna. */
    private const NOT_COUNTED = ['quota_exceeded', 'provider_unavailable', 'not_configured'];

    public function __construct(private AiProvider $provider)
    {
    }

    public function assertCanStart(User $user): void
    {
        $limit = (int) config('presentmate.ai.user_daily_limit');

        $used = GenerationRun::where('user_id', $user->id)
            ->whereDate('created_at', today())
            ->where(function ($q) {
                $q->where('status', '!=', 'failed')
                    ->orWhereNull('error_code')
                    ->orWhereNotIn('error_code', self::NOT_COUNTED);
            })
            ->count();

        if ($used >= $limit) {
            throw AiGenerationException::quota(
                "Batas pembuatan naskah hari ini sudah tercapai ({$limit} kali per hari). Silakan coba lagi besok."
            );
        }

        if ($this->provider->consumesQuota()) {
            $this->assertGlobalAvailable();
        }
    }

    public function assertGlobalAvailable(): void
    {
        $count = (int) DB::table('ai_usage_daily')
            ->where('usage_date', today()->toDateString())
            ->value('request_count');

        if ($count >= (int) config('presentmate.ai.global_daily_limit')) {
            throw AiGenerationException::quota(
                'Kuota layanan AI gratis sedang mencapai batas. Silakan coba kembali setelah kuota tersedia.'
            );
        }
    }

    /** Dicatat sebelum memanggil API, karena percobaan yang gagal pun memakai kuota. */
    public function recordRequest(): void
    {
        $date = today()->toDateString();

        DB::table('ai_usage_daily')->insertOrIgnore([
            'usage_date' => $date,
            'request_count' => 0,
            'token_count' => 0,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('ai_usage_daily')->where('usage_date', $date)->increment('request_count');
    }
}