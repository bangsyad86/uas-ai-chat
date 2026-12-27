# Dokumentasi REST API & SSE Streaming

Base URL produksi (contoh): `https://uas-ai-chat-backend.onrender.com`
Base URL lokal: `http://127.0.0.1:8000`

Semua endpoint terproteksi mewajibkan header:
```http
Authorization: Bearer <SANCTUM_TOKEN>
Accept: application/json
```

---

## 1. Health Check

### `GET /api/health`
Cek apakah server backend aktif (dipakai juga oleh tombol **Tes Koneksi** di aplikasi Flutter).

**Response `200 OK`:**
```json
{
  "status": "ok",
  "app": "UAS AI Chat"
}
```

---

## 2. Autentikasi (Laravel Sanctum)

Rate limit endpoint publik auth: **15 request/menit**.

### `POST /api/auth/register`
Mendaftarkan user baru dan mengembalikan token Sanctum.

**Request Body:**
```json
{
  "name": "Budi Santoso",
  "email": "budi@example.com",
  "password": "Password123!",
  "password_confirmation": "Password123!",
  "device_name": "windows-app"
}
```

**Response `201 Created`:**
```json
{
  "message": "Registrasi berhasil.",
  "user": {
    "id": 1,
    "name": "Budi Santoso",
    "email": "budi@example.com"
  },
  "token": "1|abc123..."
}
```

### `POST /api/auth/login`
Login menggunakan email dan password.

**Request Body:**
```json
{
  "email": "budi@example.com",
  "password": "Password123!",
  "device_name": "android-app"
}
```

**Response `200 OK`:** sama seperti `register`.
**Response `401 Unauthorized`:** `{ "message": "Email atau password salah." }`

### `GET /api/auth/me` *(Auth)*
Mengambil data user yang sedang login.

**Response `200 OK`:**
```json
{
  "user": {
    "id": 1,
    "name": "Budi Santoso",
    "email": "budi@example.com"
  }
}
```

### `POST /api/auth/logout` *(Auth)*
Menghapus token Sanctum aktif saat ini.

**Response `200 OK`:**
```json
{
  "message": "Logout berhasil."
}
```

---

## 3. CRUD Sesi Percakapan *(Auth + Isolasi User)*

Setiap user **hanya** bisa mengakses sesinya sendiri. Mencoba mengakses sesi milik user lain menghasilkan **`403 Forbidden`**.

### `GET /api/sessions`
Daftar seluruh sesi percakapan milik user aktif, diurutkan dari yang terbaru (`updated_at DESC`).

**Response `200 OK`:**
```json
{
  "sessions": [
    {
      "id": 1,
      "user_id": 1,
      "title": "Apa itu REST API?",
      "messages_count": 4,
      "created_at": "2026-12-27T06:00:00.000000Z",
      "updated_at": "2026-12-27T06:05:00.000000Z"
    }
  ]
}
```

### `POST /api/sessions`
Membuat sesi percakapan baru.

**Request Body:** *(opsional)*
```json
{
  "title": "Diskusi Basis Data"
}
```

**Response `201 Created`:** mengembalikan objek `{ "session": { ... } }`.

### `GET /api/sessions/{id}`
Membuka satu sesi beserta seluruh riwayat pesan (`role`, `content`, `created_at`).

**Response `200 OK`:**
```json
{
  "session": {
    "id": 1,
    "user_id": 1,
    "title": "Diskusi Basis Data",
    "messages": [
      {
        "id": 10,
        "chat_session_id": 1,
        "role": "user",
        "content": "Jelaskan normalisasi 3NF secara singkat.",
        "created_at": "2026-12-27T06:01:00.000000Z"
      },
      {
        "id": 11,
        "chat_session_id": 1,
        "role": "assistant",
        "content": "Normalisasi 3NF adalah...",
        "created_at": "2026-12-27T06:01:12.000000Z"
      }
    ]
  }
}
```

### `PATCH /api/sessions/{id}`
Mengganti judul sesi.

**Request Body:**
```json
{
  "title": "Normalisasi Database"
}
```

### `DELETE /api/sessions/{id}`
Menghapus sesi beserta seluruh pesannya (*cascade delete*).

**Response `200 OK`:**
```json
{
  "message": "Sesi percakapan berhasil dihapus."
}
```

---

## 4. Kirim Pesan & Streaming Jawaban (SSE) *(Auth + Rate Limit)*

Rate limit default (`throttle:ai-chat`): **10 request/menit** dan **100 request/hari** per user (dapat diatur lewat `.env`).

### `POST /api/sessions/{id}/messages/stream`

**Headers:**
```http
Authorization: Bearer <SANCTUM_TOKEN>
Content-Type: application/json
Accept: text/event-stream
```

**Request Body:**
```json
{
  "content": "Jelaskan perbedaan REST API dan GraphQL."
}
```

**Response `200 OK` (`Content-Type: text/event-stream; charset=UTF-8`):**

```text
event: user_saved
data: {"message_id":12,"session_id":1,"session_title":"Jelaskan perbedaan REST API dan GraphQL."}

event: status
data: {"message":"Model sedang dimuat..."}

event: status
data: {"message":"Menjawab..."}

event: chunk
data: {"content":"REST API "}

event: chunk
data: {"content":"menggunakan endpoint terpisah..."}

event: done
data: {"message_id":13,"session_id":1,"session_title":"Jelaskan perbedaan REST API dan GraphQL."}
```

Jika terjadi error/timeout/cold start gagal:
```text
event: error
data: {"message":"Server model sedang sibuk atau waktu tunggu cold start habis. Silakan coba lagi.","retryable":true}
```

### Contoh Uji dengan `curl`
```powershell
curl.exe -N -X POST `
  -H "Authorization: Bearer TOKEN" `
  -H "Content-Type: application/json" `
  -H "Accept: text/event-stream" `
  -d '{"content":"Halo, jelaskan apa itu Docker."}' `
  http://127.0.0.1:8000/api/sessions/1/messages/stream
```
