# Aplikasi Flutter — Android & Windows (Tahap 3)

Satu codebase Flutter yang berjalan di **Android** dan **Windows**, terhubung ke **Backend API Laravel** (tidak pernah mengakses Groq API secara langsung).

## Fitur
- Login & Register (Sanctum Bearer Token disimpan aman dengan `flutter_secure_storage`).
- Daftar sesi chat (buat, buka, ganti judul, hapus).
- Streaming jawaban AI bertahap (SSE) dengan rendering **Markdown** (`flutter_markdown_plus`).
- Status **`"Model sedang dimuat..."`** saat menunggu respons awal + tombol **Coba Lagi** saat error/timeout.
- Layout responsif: **sidebar** di layar lebar (Windows, `>= 800px`), **drawer** di mobile (Android).
- **URL backend bisa dikonfigurasi** langsung dari ikon pengaturan (⚙) sebelum maupun sesudah login.

## 1. Persiapan & Generate Folder Platform

Pastikan Flutter SDK terbaru sudah terpasang (`flutter --version`).
Dari folder `app/`, jalankan sekali untuk membuat scaffold folder `android/` dan `windows/`:

```powershell
cd "C:\Users\MyBook Hype AMD\.gemini\antigravity\scratch\uas-ai-chat\app"
flutter create --platforms=android,windows --project-name uas_ai_chat_app .
flutter pub get
```

> Untuk koneksi HTTP lokal (non-HTTPS) saat development di Android, tambahkan `android:usesCleartextTraffic="true"` pada tag `<application>` di `android/app/src/main/AndroidManifest.xml`. Saat sudah memakai HTTPS di produksi, hapus kembali atribut tersebut.

## 2. Menjalankan Aplikasi

```powershell
# Desktop Windows
flutter run -d windows

# Android (emulator atau HP terhubung USB debugging)
flutter run -d android
```

## 3. Build Hasil Akhir

```powershell
# Build APK Android
flutter build apk --release
# Output: build\app\outputs\flutter-apk\app-release.apk

# Build Windows Desktop
flutter build windows --release
# Output: build\windows\x64\runner\Release\
```

## 4. Konfigurasi URL Backend
Tekan ikon **⚙ (Pengaturan)** di pojok kanan atas halaman Login atau di bagian bawah sidebar/drawer, lalu masukkan URL backend (misalnya `https://api.domainkamu.com` atau `http://10.0.2.2:8000` untuk emulator Android), lalu tekan **Tes Koneksi** → **Simpan**.
