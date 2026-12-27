# Diagram Arsitektur & Desain Sistem

Dokumen ini menjelaskan alur data, struktur database, dan keputusan teknis penting pada proyek **UAS AI Chat** (siap dipakai untuk bahan presentasi).

## 1. Diagram Arsitektur Utama

```mermaid
flowchart LR
    subgraph Client["Aplikasi Klien (Flutter - 1 Codebase)"]
        A1["Android (APK)"]
        A2["Windows (Desktop .exe)"]
    end

    subgraph Backend["Backend API (Laravel 13 + Sanctum - Render Free)"]
        B1["AuthController\n(Register/Login/Logout)"]
        B2["ChatSessionController\n(CRUD + Policy Isolasi User)"]
        B3["MessageController\n(SSE Streaming + Rate Limit)"]
        B4["GroqService\n(Context Window + Error Handling)"]
    end

    subgraph DB["Database (MySQL - TiDB Cloud Serverless)"]
        C1[("users\npersonal_access_tokens\nchat_sessions\nmessages")]
    end

    subgraph AI["AI Inference Cloud (Groq API)"]
        D1["OpenAI-Compatible Endpoint\n(openai/gpt-oss-120b)"]
    end

    A1 -->|"HTTPS + Bearer Token\n(SSE Stream)"| B1 & B2 & B3
    A2 -->|"HTTPS + Bearer Token\n(SSE Stream)"| B1 & B2 & B3
    B1 & B2 & B3 <-->|"Eloquent ORM"| C1
    B3 --> B4
    B4 -->|"HTTPS + GROQ_API_KEY\n(SSE Stream)"| D1
```

> **Prinsip keamanan utama:** Aplikasi Flutter **tidak pernah** mengakses Groq secara langsung. API key `GROQ_API_KEY` hanya tersimpan di `.env` server backend Laravel.

---

## 2. Alur Pengiriman Pesan (Streaming SSE)

```mermaid
sequenceDiagram
    participant U as Flutter App
    participant L as Laravel API
    participant DB as MySQL
    participant G as Groq Cloud API

    U->>L: POST /api/sessions/{id}/messages/stream (Bearer Token)
    L->>L: Cek Sanctum, Policy kepemilikan, & Rate Limit
    L->>DB: Simpan pesan user (role=user)
    L-->>U: SSE event: user_saved
    L->>DB: Ambil riwayat sesi terbatas (context window)
    L-->>U: SSE event: status ("Model sedang dimuat...")
    L->>G: POST /openai/v1/chat/completions (Bearer GROQ_API_KEY, stream=true)
    G-->>L: Potongan SSE (token demi token)
    loop Setiap chunk jawaban
        L-->>U: SSE event: chunk (render Markdown bertahap)
    end
    L->>DB: Simpan jawaban lengkap (role=assistant)
    L-->>U: SSE event: done
```

---

## 3. Diagram Relasi Database (ERD)

```mermaid
erDiagram
    USERS ||--o{ CHAT_SESSIONS : "memiliki"
    USERS ||--o{ PERSONAL_ACCESS_TOKENS : "memiliki"
    CHAT_SESSIONS ||--o{ MESSAGES : "berisi"

    USERS {
        bigint id PK
        string name
        string email UK
        string password
        timestamps created_updated_at
    }

    CHAT_SESSIONS {
        bigint id PK
        bigint user_id FK
        string title
        timestamps created_updated_at
    }

    MESSAGES {
        bigint id PK
        bigint chat_session_id FK
        enum role "system | user | assistant"
        longtext content
        timestamps created_updated_at
    }
```

---

## 4. Ringkasan Keputusan Penting (Untuk Presentasi)

1. **Pemisahan Backend & API AI**: `GROQ_API_KEY` tidak ditanam di APK/`.exe`, sehingga aman dari pembongkaran aplikasi dan kuota gratis dapat dikontrol lewat rate limit backend.
2. **Riwayat di MySQL, Bukan di Layanan AI**: Semua riwayat percakapan disimpan di MySQL (TiDB Cloud) sehingga tetap aman, bisa dibuka kembali kapan saja di Android maupun Windows, dan penyedia model AI bisa diganti tanpa kehilangan data.
3. **SSE (Server-Sent Events) vs WebSocket**: Jawaban AI hanya mengalir satu arah (server → klien). SSE berjalan di atas HTTP biasa dengan header `Authorization: Bearer`, lebih ringan, dan `fastcgi_buffering off` di Nginx memastikan teks tampil real-time.
4. **Pembatasan Context Window**: Backend membatasi riwayat berdasarkan jumlah pesan **dan** total karakter agar respon tetap cepat dan hemat kuota token.
5. **100% Online & Gratis Tanpa Kartu Kredit**: Menggunakan kombinasi **Render Free** (backend Docker + HTTPS), **TiDB Cloud Serverless** (MySQL 5 GiB gratis), dan **Groq API** (`openai/gpt-oss-120b`).
