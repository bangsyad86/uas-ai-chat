# UAS AI Chat — Groq API + Laravel 13 + Flutter

Proyek UAS **Server AI Online dengan Aplikasi Mobile (Android) dan Desktop (Windows)** yang menyimpan riwayat percakapan (*session*) di database backend.

```text
Aplikasi Flutter (Android + Windows)
        │  HTTPS + Bearer Token (SSE Streaming)
        ▼
Backend API Laravel 13 + Sanctum + Rate Limit (EthioDeploy) ──► MySQL (TiDB Cloud Free)
        │  HTTPS + GROQ_API_KEY (Streaming SSE)
        ▼
Groq Cloud API (openai/gpt-oss-120b — Gratis, Tanpa Kartu Kredit, Online 24/7)
```

> **Keamanan:** Aplikasi Flutter **tidak pernah** mengakses Groq secara langsung dan tidak menyimpan API key di dalam kode. Seluruh secret disimpan di file `.env` backend (tidak di-commit ke Git).

---

## Struktur Proyek

```text
uas-ai-chat/
├── README.md                  # Panduan utama (instalasi, deploy, build)
├── render.yaml                # Blueprint deploy Laravel ke Render (Cloud)
├── docs/
│   ├── architecture.md        # Diagram arsitektur, alur SSE, ERD & poin presentasi
│   ├── api.md                 # Dokumentasi REST API & format event SSE
│   └── deploy-vps.md          # Panduan alternatif deploy di VPS Ubuntu + Nginx
├── backend/                   # (1) Backend API — Laravel 13 + Sanctum + MySQL + Groq
│   ├── Dockerfile
│   ├── docker/
│   │   ├── nginx.conf
│   │   └── entrypoint.sh
│   ├── .env.example
│   └── README.md
└── app/                       # (2) Aplikasi Klien — Flutter (Android + Windows)
    ├── pubspec.yaml
    ├── lib/
    └── README.md
```

---

## Tahap A — Menjalankan Backend Laravel 13 (Lokal)

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
# Isi DB_* (MySQL) dan GROQ_API_KEY dari https://console.groq.com/keys
php artisan migrate
php artisan test
php artisan serve --host=0.0.0.0 --port=8000
```

---

## Tahap B — Deploy Online (Render Free + TiDB Cloud MySQL)

1. Buat database gratis di **TiDB Cloud Serverless** (kompatibel protokol MySQL penuh, tanpa kartu kredit) dan catat host, port (`4000`), database, username, password.
2. Push repository ini ke GitHub (pastikan `.env` **tidak** ter-commit).
3. Di **Render**, buat **New Blueprint / Web Service** → hubungkan repo GitHub → gunakan `render.yaml` / `backend/Dockerfile`.
4. Isi environment variables (`APP_KEY`, `APP_URL`, `DB_*`, `GROQ_API_KEY`).
5. Verifikasi endpoint health:
   ```powershell
   curl.exe https://<nama-service>.onrender.com/api/health
   ```

*(Alternatif VPS Ubuntu + Nginx + Certbot HTTPS tersedia di [docs/deploy-vps.md](docs/deploy-vps.md).)*

---

## Tahap C — Build Aplikasi Flutter (Android APK & Windows)

Pastikan Flutter SDK sudah terpasang (`flutter --version`), lalu jalankan:

```powershell
cd app
flutter create --platforms=android,windows --project-name uas_ai_chat_app .
flutter pub get
flutter analyze

# Build APK Android
flutter build apk --release
# Output: app\build\app\outputs\flutter-apk\app-release.apk

# Build Windows Desktop
flutter build windows --release
# Output: app\build\windows\x64\runner\Release\
```

Setelah aplikasi terbuka:
1. Tekan ikon **⚙ (Pengaturan)** di halaman Login.
2. Masukkan URL backend Laravel online (default sudah terisi `https://uas-ai-chat.ethiodeploy.app`).
3. Tekan **Tes Koneksi** → **Simpan**.
4. Register / Login, buat sesi chat, dan mulai bertanya!

---

## Dokumentasi Lengkap
- [Diagram Arsitektur & Poin Presentasi](docs/architecture.md)
- [Dokumentasi API & SSE Streaming](docs/api.md)
- [Panduan Deploy VPS Alternatif](docs/deploy-vps.md)
- [Detail Backend Laravel](backend/README.md)
- [Detail Aplikasi Flutter](app/README.md)
