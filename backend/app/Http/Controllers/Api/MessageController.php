<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ChatSession;
use App\Services\GroqService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;

class MessageController extends Controller
{
    public function stream(
        Request $request,
        ChatSession $chatSession,
        GroqService $groq
    ): StreamedResponse {
        Gate::authorize('view', $chatSession);

        $validated = $request->validate([
            'content' => ['required', 'string', 'min:1', 'max:8000'],
            'reasoning_effort' => ['nullable', 'string', 'in:low,medium,high'],
        ]);

        $userText = trim($validated['content']);
        $reasoningEffort = $validated['reasoning_effort'] ?? null;

        // 1. Simpan pesan user terlebih dahulu ke MySQL.
        $userMessage = $chatSession->messages()->create([
            'role' => 'user',
            'content' => $userText,
        ]);

        // Perbarui judul otomatis jika masih default.
        if ($chatSession->title === 'Percakapan Baru') {
            $chatSession->title = Str::limit(preg_replace('/\s+/', ' ', $userText) ?? $userText, 50, '...');
        }
        $chatSession->touch();
        $chatSession->save();

        // 2. Susun riwayat percakapan terbatas sesuai context window.
        $contextMessages = $groq->buildContextMessages($chatSession);

        return response()->stream(function () use ($groq, $chatSession, $userMessage, $contextMessages, $reasoningEffort) {
            // Hindari timeout PHP saat streaming berlangsung.
            @set_time_limit((int) config('ai.request_timeout', 120) + 60);

            $sendEvent = static function (string $event, array $payload): void {
                echo "event: {$event}\n";
                echo 'data: ' . json_encode($payload, JSON_UNESCAPED_UNICODE) . "\n\n";
                if (ob_get_level() > 0) {
                    @ob_flush();
                }
                flush();
            };

            $sendEvent('user_saved', [
                'message_id' => $userMessage->id,
                'session_id' => $chatSession->id,
                'session_title' => $chatSession->title,
            ]);

            try {
                $fullReply = $groq->streamChat(
                    $contextMessages,
                    onChunk: function (string $chunk) use ($sendEvent): void {
                        $sendEvent('chunk', ['content' => $chunk]);
                    },
                    onStatus: function (string $status) use ($sendEvent): void {
                        $sendEvent('status', ['message' => $status]);
                    },
                    reasoningEffort: $reasoningEffort
                );

                $fullReply = trim($fullReply);
                if ($fullReply === '') {
                    $sendEvent('error', [
                        'message' => 'Model tidak mengembalikan jawaban. Silakan coba lagi.',
                        'retryable' => true,
                    ]);
                    return;
                }

                // 3. Simpan jawaban lengkap asisten ke MySQL setelah streaming selesai.
                $assistantMessage = $chatSession->messages()->create([
                    'role' => 'assistant',
                    'content' => $fullReply,
                ]);
                $chatSession->touch();

                $sendEvent('done', [
                    'message_id' => $assistantMessage->id,
                    'session_id' => $chatSession->id,
                    'session_title' => $chatSession->title,
                ]);
            } catch (Throwable $e) {
                Log::warning('AI stream failed', [
                    'session_id' => $chatSession->id,
                    'user_id' => $chatSession->user_id,
                    'error' => $e->getMessage(),
                ]);

                $sendEvent('error', [
                    'message' => $e->getMessage(),
                    'retryable' => true,
                ]);
            }
        }, 200, [
            'Content-Type' => 'text/event-stream; charset=UTF-8',
            'Cache-Control' => 'no-cache, no-store',
            'Connection' => 'keep-alive',
            'X-Accel-Buffering' => 'no',
        ]);
    }
}
