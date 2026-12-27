# Aplikasi Flutter (Android & Windows)

Satu codebase Flutter untuk Android dan Windows yang terhubung ke backend Laravel API.

## Fitur

- Login & register dengan token Sanctum (`flutter_secure_storage`)
- Daftar sesi chat (buat, buka, ganti judul, hapus)
- Streaming jawaban SSE dengan format Markdown (`flutter_markdown_plus`)
- Pilihan level thinking: Cepat, Seimbang, Mendalam (`low` / `medium` / `high`)
- Indikator status saat menunggu jawaban dan tombol coba lagi jika gagal
- Layout responsif: sidebar yang bisa ditutup/dibuka di desktop, drawer di mobile
- URL backend dapat diubah dari menu pengaturan

## Menjalankan Lokal

```powershell
cd app
flutter create --platforms=android,windows --project-name uas_ai_chat_app .
flutter pub get
flutter run -d windows
```

Untuk pengujian HTTP lokal di Android, tambahkan `android:usesCleartextTraffic="true"` pada tag `<application>` di `android/app/src/main/AndroidManifest.xml`.

## Build Release

```powershell
flutter build apk --release
flutter build windows --release
```
