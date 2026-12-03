<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Traits\ApiResponse;
use App\Services\Ai\QuotaService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UsageController extends Controller
{
    use ApiResponse;

    public function __construct(private QuotaService $quota)
    {
    }

    public function show(Request $request): JsonResponse
    {
        return $this->success(['usage' => $this->quota->userUsage($request->user())]);
    }
}