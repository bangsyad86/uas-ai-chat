# UAS AI Chat

Aplikasi AI chat lintas platform (Android dan Windows) dengan backend Laravel 13, database MySQL (TiDB Cloud Serverless), dan Groq API.

```text
Flutter (Android + Windows)
        │  HTTPS + Bearer Token (SSE)
        ▼
Laravel 13 API (EthioDeploy) ──► MySQL (TiDB Cloud)
        │  HTTPS + GROQ_API_KEY
        ▼
Groq API (openai/gpt-oss-120b)
```

Endpoint API aktif: `https://uas-ai-chat.ethiodeploy.app`

## Struktur Folder

```text
uas-ai-chat/
├── README.md
├── docs/
│   ├── architecture.md   # Arsitektur, alur streaming SSE, dan ERD
│   ├── api.md            # Referensi endpoint REST & event SSE
│   └── deploy-vps.md     # Catatan deploy alternatif di VPS Ubuntu
├── backend/              # Laravel 13 + Sanctum + MySQL + Groq
│   ├── Dockerfile
│   ├── docker/
│   ├── .env.example
│   └── README.md
└── app/                  # Flutter (Android + Windows)
    ├── pubspec.yaml
    ├── lib/
    └── README.md
```

## Menjalankan Backend Secara Lokal

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
# Isi kredensial DB_* dan GROQ_API_KEY di .env
php artisan migrate
php artisan test
php artisan serve --host=0.0.0.0 --port=8000
```

## Deploy Backend (EthioDeploy + TiDB Cloud)

1. Buat cluster gratis di TiDB Cloud Serverless (kompatibel MySQL, port `4000`, wajib TLS).
2. Hubungkan repo GitHub ke EthioDeploy dengan **Root Directory** `backend` dan **Dockerfile Path** `Dockerfile`.
3. Tambahkan environment variables sesuai `backend/.env.example` (set `MYSQL_ATTR_SSL_CA=/etc/ssl/certs/ca-certificates.crt` dan centang *Runtime only*).
4. Cek status server di `https://uas-ai-chat.ethiodeploy.app/api/health`.

Untuk deploy di VPS Ubuntu + Nginx, lihat [docs/deploy-vps.md](docs/deploy-vps.md).

## Build Aplikasi Flutter

Build APK Android dan Windows desktop otomatis berjalan lewat GitHub Actions (`.github/workflows/build-flutter.yml`). Hasil build bisa diunduh di tab **Actions -> Artifacts**.

Jika ingin build manual di lokal (Flutter SDK sudah terpasang):

```powershell
cd app
flutter create --platforms=android,windows --project-name uas_ai_chat_app .
flutter pub get
flutter build apk --release
flutter build windows --release
```

URL backend default sudah mengarah ke `https://uas-ai-chat.ethiodeploy.app` dan tetap bisa diganti lewat ikon pengaturan di dalam aplikasi.

## Dokumentasi

- [Arsitektur & ERD](docs/architecture.md)
- [Dokumentasi API](docs/api.md)
- [Deploy VPS](docs/deploy-vps.md)
- [Backend README](backend/README.md)
- [Flutter README](app/README.md)
