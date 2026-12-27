<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ChatSessionController;
use App\Http\Controllers\Api\MessageController;
use Illuminate\Support\Facades\Route;

// Health check sederhana (untuk uji konektivitas dari Flutter / monitoring).
Route::get('/health', function () {
    return response()->json([
        'status' => 'ok',
        'app' => config('app.name'),
    ]);
});

// Autentikasi publik (dibatasi rate limit standar untuk mencegah brute force).
Route::prefix('auth')->middleware('throttle:15,1')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);
});

// Endpoint terproteksi Laravel Sanctum.
Route::middleware('auth:sanctum')->group(function () {
    Route::prefix('auth')->group(function () {
        Route::get('/me', [AuthController::class, 'me']);
        Route::post('/logout', [AuthController::class, 'logout']);
    });

    // CRUD sesi percakapan (user hanya bisa mengakses sesinya sendiri via ChatSessionPolicy).
    Route::get('/sessions', [ChatSessionController::class, 'index']);
    Route::post('/sessions', [ChatSessionController::class, 'store']);
    Route::get('/sessions/{chatSession}', [ChatSessionController::class, 'show']);
    Route::patch('/sessions/{chatSession}', [ChatSessionController::class, 'update']);
    Route::delete('/sessions/{chatSession}', [ChatSessionController::class, 'destroy']);

    // Kirim pesan & streaming jawaban AI via SSE (dibatasi rate limit khusus ai-chat).
    Route::post('/sessions/{chatSession}/messages/stream', [MessageController::class, 'stream'])
        ->middleware('throttle:ai-chat');
});
