<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Konfigurasi Groq API (OpenAI-Compatible)
    |--------------------------------------------------------------------------
    | Buat API key gratis di https://console.groq.com/keys
    | Jangan pernah menulis API key di dalam kode — simpan di .env saja.
    */
    'groq_url' => (string) env('GROQ_API_URL', 'https://api.groq.com/openai/v1/chat/completions'),
    'groq_api_key' => (string) env('GROQ_API_KEY', ''),

    // Nama model aktif di Groq
    'model_name' => (string) env('AI_MODEL_NAME', 'openai/gpt-oss-120b'),

    // Level reasoning untuk model gpt-oss (low = respon ~2x lebih cepat, medium/high = lebih mendalam)
    'reasoning_effort' => (string) env('AI_REASONING_EFFORT', 'low'),

    // System prompt default
    'system_prompt' => (string) env(
        'AI_SYSTEM_PROMPT',
        'Kamu adalah asisten AI yang ramah, jelas, dan membantu. Jawab dalam Bahasa Indonesia kecuali pengguna meminta bahasa lain.'
    ),

    // Timeout (detik)
    'connect_timeout' => (int) env('AI_CONNECT_TIMEOUT', 30),
    'request_timeout' => (int) env('AI_REQUEST_TIMEOUT', 120),

    // Batas context window agar hemat token & rate limit
    'max_context_messages' => (int) env('AI_MAX_CONTEXT_MESSAGES', 20),
    'max_context_chars' => (int) env('AI_MAX_CONTEXT_CHARS', 12000),

    // Rate limit khusus endpoint chat untuk menjaga kuota gratis
    'rate_limit_per_minute' => (int) env('AI_RATE_LIMIT_PER_MINUTE', 10),
    'rate_limit_per_day' => (int) env('AI_RATE_LIMIT_PER_DAY', 100),
];
