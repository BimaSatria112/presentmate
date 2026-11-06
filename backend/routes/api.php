<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DocumentController;
use App\Http\Controllers\Api\ScriptController; // <-- 1. Tambahkan use ScriptController di atas[cite: 7]
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('auth/register', [AuthController::class, 'register'])->middleware('throttle:10,1');
    Route::post('auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('auth/me', [AuthController::class, 'me']);
        
        Route::post('documents', [DocumentController::class, 'store'])->middleware('throttle:20,1');
        Route::get('documents', [DocumentController::class, 'index']);
        Route::get('documents/{id}', [DocumentController::class, 'show'])->whereNumber('id');
        Route::get('documents/{id}/sections', [DocumentController::class, 'sections'])->whereNumber('id');
        Route::delete('documents/{id}', [DocumentController::class, 'destroy'])->whereNumber('id');

        // <-- 2. Tambahkan empat rute script di bawah rute documents[cite: 7]
        Route::post('documents/{id}/generate', [ScriptController::class, 'generate'])->whereNumber('id')->middleware('throttle:10,1');
        Route::get('documents/{id}/scripts', [ScriptController::class, 'scripts'])->whereNumber('id');
        Route::get('generation-runs/{id}', [ScriptController::class, 'run'])->whereNumber('id');
        Route::patch('scripts/{id}', [ScriptController::class, 'update'])->whereNumber('id');
    });
});