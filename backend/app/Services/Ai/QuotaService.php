<?php

namespace App\Services\Ai;

use App\Models\GenerationRun;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class QuotaService
{
    /** Proses gagal karena penyebab ini tidak mengurangi jatah pengguna. */
    private const NOT_COUNTED = ['quota_exceeded', 'provider_unavailable', 'not_configured'];

    public function usedToday(User $user): int
    {
        return GenerationRun::where('user_id', $user->id)
            ->whereDate('created_at', today())
            ->where(function ($q) {
                $q->where('status', '!=', 'failed')
                    ->orWhereNull('error_code')
                    ->orWhereNotIn('error_code', self::NOT_COUNTED);
            })
            ->count();
    }

    /** @return array{limit: int, used: int, remaining: int} */
    public function userUsage(User $user): array
    {
        $limit = (int) config('presentmate.ai.user_daily_limit');
        $used = $this->usedToday($user);

        return [
            'limit' => $limit,
            'used' => $used,
            'remaining' => max(0, $limit - $used),
        ];
    }

    public function assertCanStart(User $user): void
    {
        $usage = $this->userUsage($user);

        if ($usage['remaining'] <= 0) {
            throw AiGenerationException::quota(
                "Batas pembuatan naskah hari ini sudah tercapai ({$usage['limit']} kali per hari). Silakan coba lagi besok."
            );
        }

        if (app(AiProvider::class)->consumesQuota()) {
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