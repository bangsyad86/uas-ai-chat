# Backend API (Laravel 13 + Sanctum + MySQL)

Backend perantara antara aplikasi Flutter dan Groq Cloud API (`openai/gpt-oss-120b`). API key Groq hanya disimpan di `.env` server.

## Setup Lokal

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
```

Isi koneksi MySQL (`DB_*`) dan `GROQ_API_KEY` di `.env`, lalu jalankan:

```powershell
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

## Endpoint

| Method | Path | Auth | Keterangan |
| --- | --- | --- | --- |
| `GET` | `/api/health` | Tidak | Cek status server |
| `POST` | `/api/auth/register` | Tidak | Daftar akun |
| `POST` | `/api/auth/login` | Tidak | Login & ambil token Sanctum |
| `GET` | `/api/auth/me` | Sanctum | Profil user aktif |
| `POST` | `/api/auth/logout` | Sanctum | Hapus token aktif |
| `GET` | `/api/sessions` | Sanctum | Daftar sesi user |
| `POST` | `/api/sessions` | Sanctum | Buat sesi baru |
| `GET` | `/api/sessions/{id}` | Sanctum | Detail sesi & riwayat pesan |
| `PATCH` | `/api/sessions/{id}` | Sanctum | Ganti judul sesi |
| `DELETE` | `/api/sessions/{id}` | Sanctum | Hapus sesi |
| `POST` | `/api/sessions/{id}/messages/stream` | Sanctum + Rate Limit | Kirim pesan & stream SSE |

## Event SSE

`POST /api/sessions/{id}/messages/stream` mengembalikan `text/event-stream` dengan event:
- `user_saved`: pesan user tersimpan
- `status`: status proses (`Sedang berpikir...` / `Menjawab...`)
- `chunk`: potongan teks jawaban
- `done`: jawaban selesai dan tersimpan
- `error`: pesan error beserta flag `retryable`

## Test

```powershell
php artisan test
```
