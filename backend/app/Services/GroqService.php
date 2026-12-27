<?php

namespace App\Services;

use App\Models\ChatSession;
use GuzzleHttp\Client;
use GuzzleHttp\Exception\ConnectException;
use GuzzleHttp\Exception\RequestException;
use RuntimeException;

class GroqService
{
    private Client $http;

    public function __construct(?Client $http = null)
    {
        $this->http = $http ?? new Client();
    }

    /**
     * Susun riwayat pesan sesi dengan pembatasan context window
     * (maks jumlah pesan dan maks total karakter).
     *
     * @return array<int, array{role: string, content: string}>
     */
    public function buildContextMessages(ChatSession $session): array
    {
        $maxMessages = max(1, (int) config('ai.max_context_messages', 20));
        $maxChars = max(500, (int) config('ai.max_context_chars', 12000));
        $systemPrompt = trim((string) config('ai.system_prompt', ''));

        // Gunakan reorder() agar mengabaikan orderBy('id') bawaan relasi messages()
        // sehingga yang diambil selalu N pesan TERBARU, bukan N pesan terlama.
        $recent = $session->messages()
            ->whereIn('role', ['user', 'assistant'])
            ->reorder('id', 'desc')
            ->limit($maxMessages)
            ->get()
            ->reverse()
            ->values();

        $selected = [];
        $usedChars = mb_strlen($systemPrompt);

        foreach ($recent->reverse() as $message) {
            $length = mb_strlen($message->content);
            if (!empty($selected) && ($usedChars + $length) > $maxChars) {
                break;
            }
            $selected[] = [
                'role' => $message->role,
                'content' => $message->content,
            ];
            $usedChars += $length;
        }

        $selected = array_reverse($selected);

        if ($systemPrompt !== '') {
            array_unshift($selected, [
                'role' => 'system',
                'content' => $systemPrompt,
            ]);
        }

        return $selected;
    }

    /**
     * Panggil Groq API (OpenAI-compatible) secara streaming SSE dan
     * panggil callback $onChunk untuk setiap potongan teks jawaban.
     *
     * @param  array<int, array{role: string, content: string}>  $messages
     * @param  callable(string): void  $onChunk
     * @param  callable(string): void|null  $onStatus
     * @return string Jawaban lengkap yang berhasil terkumpul
     */
    public function streamChat(
        array $messages,
        callable $onChunk,
        ?callable $onStatus = null,
        ?string $reasoningEffort = null
    ): string
    {
        $url = (string) config('ai.groq_url', 'https://api.groq.com/openai/v1/chat/completions');
        $apiKey = (string) config('ai.groq_api_key');
        $modelName = (string) config('ai.model_name', 'openai/gpt-oss-120b');

        if ($apiKey === '') {
            throw new RuntimeException('GROQ_API_KEY belum diisi di file .env backend.');
        }

        if ($onStatus !== null) {
            $onStatus('Sedang berpikir...');
        }

        $payload = [
            'model' => $modelName,
            'messages' => $messages,
            'stream' => true,
        ];

        $effort = trim((string) ($reasoningEffort ?? config('ai.reasoning_effort', 'low')));
        if (in_array($effort, ['low', 'medium', 'high'], true) && str_contains($modelName, 'gpt-oss')) {
            $payload['reasoning_effort'] = $effort;
        }

        try {
            $response = $this->http->post($url, [
                'headers' => [
                    'Content-Type' => 'application/json',
                    'Accept' => 'text/event-stream',
                    'Authorization' => 'Bearer ' . $apiKey,
                ],
                'json' => $payload,
                'stream' => true,
                'connect_timeout' => (int) config('ai.connect_timeout', 30),
                'timeout' => (int) config('ai.request_timeout', 120),
                'read_timeout' => (int) config('ai.request_timeout', 120),
            ]);
        } catch (ConnectException $e) {
            throw new RuntimeException('Tidak dapat terhubung ke server AI (Groq). Silakan coba lagi.', 504, $e);
        } catch (RequestException $e) {
            $status = $e->getResponse()?->getStatusCode() ?? 502;
            if ($status === 401 || $status === 403) {
                throw new RuntimeException('API key Groq tidak valid atau ditolak. Periksa GROQ_API_KEY di backend.', 502, $e);
            }
            if ($status === 429) {
                throw new RuntimeException('Batas kuota gratis Groq sedang penuh. Tunggu sebentar lalu coba lagi.', 429, $e);
            }
            throw new RuntimeException("Server AI Groq mengembalikan error (HTTP {$status}). Silakan coba lagi.", 502, $e);
        }

        $body = $response->getBody();
        $buffer = '';
        $fullReply = '';
        $hasStarted = false;

        while (!$body->eof()) {
            if (connection_aborted()) {
                break;
            }

            $chunk = $body->read(256);
            if ($chunk === '') {
                usleep(2000);
                continue;
            }

            $buffer .= $chunk;

            while (($newlinePos = strpos($buffer, "\n")) !== false) {
                $line = trim(substr($buffer, 0, $newlinePos));
                $buffer = substr($buffer, $newlinePos + 1);

                if ($line === '' || !str_starts_with($line, 'data:')) {
                    continue;
                }

                $payload = trim(substr($line, 5));
                if ($payload === '[DONE]') {
                    return $fullReply;
                }

                $decoded = json_decode($payload, true);
                if (!is_array($decoded)) {
                    continue;
                }

                if (!empty($decoded['error']['message'])) {
                    throw new RuntimeException('Server AI gagal memproses pertanyaan: ' . (string) $decoded['error']['message'], 502);
                }

                $content = $decoded['choices'][0]['delta']['content'] ?? '';
                if ($content !== '') {
                    if (!$hasStarted && $onStatus !== null) {
                        $hasStarted = true;
                        $onStatus('Menjawab...');
                    }
                    $fullReply .= $content;
                    $onChunk($content);
                }
            }
        }

        return $fullReply;
    }
}
