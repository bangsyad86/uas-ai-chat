# Backend API — Laravel 13 + Sanctum + MySQL (Tahap 2)

Backend perantara antara aplikasi **Flutter** dan **Groq Cloud API** (`openai/gpt-oss-120b`).
Aplikasi klien tidak pernah menyimpan atau mengetahui `GROQ_API_KEY`.

## 1. Persiapan Lokal

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
```

Edit file `.env` dan sesuaikan:
- Koneksi database **MySQL** (`DB_HOST`, `DB_PORT`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`).
- Kredensial **Modal** (`MODAL_ENDPOINT_URL`, `MODAL_KEY`, `MODAL_SECRET`, `AI_MODEL_NAME`).

Lalu jalankan migrasi dan server:

```powershell
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

> Untuk pengujian cepat tanpa MySQL, kamu juga bisa sementara memakai `DB_CONNECTION=sqlite` dan `php artisan migrate`, lalu beralih ke MySQL saat deploy.

## 2. Daftar Endpoint API

| Method | Endpoint | Auth | Fungsi |
| --- | --- | --- | --- |
| `GET` | `/api/health` | Tidak | Cek status server |
| `POST` | `/api/auth/register` | Tidak | Registrasi user baru |
| `POST` | `/api/auth/login` | Tidak | Login & dapatkan token Sanctum |
| `GET` | `/api/auth/me` | Sanctum | Profil user aktif |
| `POST` | `/api/auth/logout` | Sanctum | Hapus token aktif |
| `GET` | `/api/sessions` | Sanctum | Daftar sesi milik user |
| `POST` | `/api/sessions` | Sanctum | Buat sesi baru |
| `GET` | `/api/sessions/{id}` | Sanctum | Buka sesi + seluruh pesan |
| `PATCH` | `/api/sessions/{id}` | Sanctum | Ganti judul sesi |
| `DELETE` | `/api/sessions/{id}` | Sanctum | Hapus sesi (dan pesannya) |
| `POST` | `/api/sessions/{id}/messages/stream` | Sanctum + Rate Limit | Kirim pertanyaan & stream SSE |

## 3. Format Event SSE

Endpoint `POST /api/sessions/{id}/messages/stream` mengembalikan `Content-Type: text/event-stream`:
- `event: user_saved` → `{"message_id":1,"session_id":1,"session_title":"..."}`
- `event: status` → `{"message":"Model sedang dimuat..."}` / `{"message":"Menjawab..."}`
- `event: chunk` → `{"content":"potongan teks..."}`
- `event: done` → `{"message_id":2,"session_id":1,"session_title":"..."}`
- `event: error` → `{"message":"...","retryable":true}`

## 4. Menjalankan Automated Feature Test

```powershell
php artisan test
```
