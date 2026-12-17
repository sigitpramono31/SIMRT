# Kontrak REST API — SIMRT Multiplatform (`v2.1` — Selaras Commit `0510226`)

Dokumen ini menjadi **antarmuka integrasi (CPMK-TIO5023-2)** antara:
- **Backend Java (Anggota 1):** Apache Tomcat 9 (`http://<host>:8080/SIMRT/api/*`) menggunakan [`SimrtRoomStore.java`](../src/main/java/com/rs/simrt/service/SimrtRoomStore.java) & MySQL `db_simrt` (termasuk migrasi `V20261210__personalize_bookings_and_notifications.sql`, `V20261214__archive_booking_history.sql`, `V20261215__notification_reminder_dedupe.sql`, dan `V20261216__master_unit.sql`).
- **Mobile Flutter (Anggota 2 & Anggota 1):** `simrt_mobile/` melalui HTTP JSON.

> **Status implementasi:** Servlet REST dan filter CORS kini dipetakan pada `/api/*`. Endpoint perubahan maintenance (`PUT /api/rooms/maintenance`) serta endpoint Master Unit (`GET /api/units` dan field opsional `unit` pada `POST /api/bookings`) masih berupa kontrak untuk diimplementasikan oleh **Anggota 1** pada `ApiServlet.java`. Build serta uji runtime perlu dijalankan sebelum endpoint dianggap siap digunakan.

---

## 1. Konvensi Umum

- **Base URL:**
  - Emulator Android: `http://10.0.2.2:8080/SIMRT/api`
  - HP Fisik (1 Wi-Fi): `http://<IP-Laptop>:8080/SIMRT/api`
  - Web / Desktop lokal: `http://localhost:8080/SIMRT/api`
- **Format Body & Response:** `Content-Type: application/json; charset=UTF-8`
- **Autentikasi:** Semua endpoint selain `GET /api/health` dan `POST /api/auth/login` memerlukan `Authorization: Bearer <token>`. Token berlaku 12 jam dan disimpan di memori server; restart Tomcat mengharuskan pengguna login ulang.
- **Identitas:** NIP, nama, dan role untuk aksi ditentukan dari token server. Field identitas dalam body atau query tidak digunakan untuk memberikan hak akses.
- **CORS Header (`CorsFilter`):**
  - Origin localhost diizinkan untuk development. Origin lain harus dicantumkan di `SIMRT_CORS_ORIGINS`, dipisahkan koma.
  - `Access-Control-Allow-Methods: GET, POST, PUT, OPTIONS`
  - `Access-Control-Allow-Headers: Content-Type, Authorization`
- **Envelope Respons Standar:**
  ```json
  {
    "success": true,
    "message": "OK",
    "data": {}
  }
  ```
- **Respons Error (`400` / `401` / `404` / `409` / `500`):**
  ```json
  {
    "success": false,
    "message": "Deskripsi error yang ramah pengguna",
    "data": null
  }
  ```

---

## 2. Daftar Endpoint

### 0. Status Server
#### `GET /api/health`
Tidak memerlukan token. Menguji koneksi database dan mengembalikan `data: { "status": "UP" }` jika server serta MySQL dapat diakses.

### A. Autentikasi
#### `POST /api/auth/login`
Memanggil `SimrtRoomStore.authenticate(username, password)`.
- **Request:**
  ```json
  {
    "username": "peminjam",
    "password": "123456"
  }
  ```
- **Response `200 OK`:**
  ```json
  {
    "success": true,
    "message": "Login berhasil",
    "data": {
      "nip": "peminjam",
      "fullName": "Staf Peminjam",
      "unit": "Unit Pelayanan",
      "role": "PEMINJAM",
      "active": true,
      "token": "<access-token>"
    }
  }
  ```
- **Error `401 Unauthorized`:** Akun tidak ditemukan, nonaktif, atau kata sandi salah.

#### `POST /api/auth/logout`
Memerlukan token. Mencabut token aktif; request berikutnya dengan token tersebut mendapat `401 Unauthorized`.

---

### B. Gedung & Ruangan
#### `GET /api/buildings`
Memanggil `SimrtRoomStore.getAllBuildings()`.
- Daftar ini tetap tersedia untuk kompatibilitas aplikasi mobile dan diturunkan dari nama gedung serta lantai yang sudah digunakan pada data ruangan.
- **Response `200 OK`:** Array `[{ "code", "name", "floorCount", "active" }]`.

#### Retensi `booking_status_history`
- Riwayat yang memenuhi syarat tetap dapat dicari selama 3 tahun sejak waktu setiap peristiwa.
- Riwayat booking yang sudah selesai, ditolak, atau dibatalkan dipindahkan ke tabel arsip setelah melewati masa aktif tersebut. Arsip tetap dapat dibaca dari halaman Monitoring / Log selama 2 tahun berikutnya.
- Data arsip yang lebih lama dari 5 tahun sejak waktu peristiwa dihapus otomatis setiap hari. Data booking yang masih aktif tidak diarsipkan.
- Sebelum aplikasi dijalankan dengan versi ini, terapkan migrasi `V20261214__archive_booking_history.sql` pada database `db_simrt`. Penghapusan akhir harus mengikuti kebijakan retensi dan audit organisasi.

#### `GET /api/rooms`
Memanggil `SimrtRoomStore.getRoomsWithEvaluatedStatus(...)`, lalu menerapkan filter gedung dan kapasitas.
- **Query Params (opsional):**
  - `date` (`YYYY-MM-DD`, default hari ini)
  - `start` (`HH:mm`, default jam sekarang)
  - `end` (`HH:mm`, default +2 jam)
  - `minCapacity` (integer, default `0`)
  - `building` (string nama gedung atau `ALL`, default `ALL`)
- **Response `200 OK`:**
  ```json
  {
    "success": true,
    "message": "OK",
    "data": [
      {
        "id": "R-01",
        "name": "Ruangan OK",
        "building": "Siti Bariyah",
        "floor": "Lantai 4",
        "capacity": 10,
        "statusCode": "TERSEDIA",
        "statusLabel": "Tersedia",
        "statusDetail": "Belum ada peminjam pada 09:00–11:00 WIB",
        "maintenanceMode": false,
        "maintenanceReason": "",
        "managers": ["Pengelola Fasilitas"]
      }
    ]
  }
  ```

#### `PUT /api/rooms/maintenance` *(kontrak saja, belum diimplementasikan)*
Memanggil `setRoomMaintenance(roomId, reason)` atau `clearRoomMaintenance(roomId)`.
- **Request:**
  ```json
  {
    "roomId": "R-01",
    "maintenanceMode": true,
    "reason": "Perbaikan AC dan proyektor"
  }
  ```

---

### C. Peminjaman (Bookings — Auto-Konfirmasi `"Terjadwal"` & Berbasis NIP)
#### `GET /api/bookings`
- Peminjam selalu mendapat booking miliknya berdasarkan token.
- Admin mendapat semua booking; admin dapat memakai `borrowerNip` untuk filter.
- **Query Params (opsional):** `borrowerNip`, `roomId`, `status`
- **Response `200 OK`:**
  ```json
  {
    "success": true,
    "message": "OK",
    "data": [
      {
        "id": "BK-594089",
        "roomId": "R-02",
        "roomName": "masjid",
        "borrowerNip": "peminjam",
        "borrowerName": "Staf Peminjam",
        "title": "Rapat kecilan",
        "date": "2026-12-07",
        "startTime": "10:02",
        "endTime": "11:02",
        "urgency": "RUTIN",
        "status": "DISETUJUI",
        "note": "Koordinasi unit"
      }
    ]
  }
  ```
  > **Catatan Status:** `DISETUJUI` ditampilkan sebagai **"Terjadwal"** (peminjaman baru otomatis terkonfirmasi jika slot tersedia dan ruangan tidak maintenance).

#### `POST /api/bookings`
Memanggil `SimrtRoomStore.addBooking(item, borrowerNip, borrowerName, actorRole)` yang otomatis mengecek lock ruangan, status maintenance, bentrok jadwal, mencatat `booking_status_history`, dan mengirim notifikasi personal ke `borrowerNip`.
- Identitas peminjam dan role diambil dari token; field identitas dalam body diabaikan.
- **Permintaan update untuk Anggota 1 (selaras commit `0510226`):** dukung field opsional `"unit"` (string, maks. 120 karakter). Jika `"unit"` diisi, gunakan nilainya sebagai `borrowerName` / penanggung jawab saat membuat `BookingItem` dan memanggil `SimrtRoomStore.addBooking(...)` (sama seperti `MainViewModel.java`). Jika kosong atau tidak dikirim, fallback ke `user.getFullName()`.
- **Request:**
  ```json
  {
    "roomId": "R-01",
    "unit": "IGD",
    "borrowerNip": "peminjam",
    "borrowerName": "Staf Peminjam",
    "actorRole": "PEMINJAM",
    "title": "Rapat Evaluasi Pelayanan",
    "date": "2026-12-10",
    "startTime": "09:00",
    "endTime": "11:00",
    "urgency": "RUTIN",
    "note": "Koordinasi bulanan tim unit"
  }
  ```
- **Response `201 Created`:** Mengembalikan objek booking dengan status `"DISETUJUI"` (`Terjadwal`).
- **Error `409 Conflict`:** Ruangan sedang maintenance atau jadwal bentrok dengan jadwal lain.

#### `PUT /api/bookings/action`
Menangani pembatalan jadwal oleh peminjam pemilik jadwal (`DISETUJUI` atau `BERLANGSUNG`):
- Memanggil `SimrtRoomStore.cancelBookingForUser(bookingId, borrowerNip, actorName, actorRole, reason)`.
- Hanya aksi `CANCEL` yang tersedia; NIP, nama aktor, dan role diambil dari token.
- **Request:**
  ```json
  {
    "bookingId": "BK-123456",
    "action": "CANCEL",
    "borrowerNip": "peminjam",
    "actorName": "Staf Peminjam",
    "actorRole": "PEMINJAM",
    "reason": "Pengajuan dibatalkan oleh peminjam melalui SIMRT Mobile."
  }
  ```

#### `GET /api/bookings/history?bookingId=BK-594089`
- Peminjam hanya dapat melihat riwayat booking miliknya; Admin dapat melihat semua riwayat. Hak akses ditentukan dari token, bukan query `borrowerNip`.
- **Response `200 OK`:** Array `[{ "eventType", "fromStatus", "toStatus", "description", "actorName", "actorNip", "actorRole", "changedAt" }]`.

---

### D. Notifikasi berdasarkan peran
#### `GET /api/notifications`
Memanggil `SimrtRoomStore.getNotificationsForUser(nip, role)` berdasarkan identitas pada token.
- **Admin:** satu feed bersama (`target_role='ADMIN'`, `recipient_nip IS NULL`); notifikasi dan status baca berlaku untuk semua Admin.
- **Peminjam:** feed personal berdasarkan NIP penerima.
- **Response `200 OK`:** Array `[{ "id", "targetRole", "title", "message", "timeLabel", "category", "read" }]`.

#### `POST /api/notifications/read`
Memanggil `SimrtRoomStore.markAllNotificationsRead(nip, role)` memakai identitas pada token. Body tidak diperlukan. Untuk Admin, semua notifikasi pada feed bersama ditandai terbaca; untuk peminjam, hanya notifikasi milik NIP tersebut.

Notifikasi jadwal Admin dibuat sekali per peminjaman, 60 menit sebelum mulai. Notifikasi peminjam tetap personal; perubahan status maintenance dikirim ke peminjam dengan jadwal mendatang di ruangan tersebut.

Sebelum deploy versi ini, terapkan migrasi `V20261215__notification_reminder_dedupe.sql` dan `V20261216__master_unit.sql` pada database `db_simrt`.

---

### E. Master Unit *(Catatan / Permintaan Implementasi untuk Anggota 1 — pasca commit `0510226`)*

> **Catatan untuk Anggota 1:** Method `SimrtRoomStore.getAllUnits()` sudah tersedia di commit `0510226`. Mohon tambahkan endpoint berikut pada `ApiServlet.java` agar form pengajuan di `simrt_mobile/` bisa menampilkan dropdown **Unit** yang sinkron dengan Web SIMRT.

#### `GET /api/units` *(kontrak saja, belum diimplementasikan)*
Memanggil `SimrtRoomStore.getAllUnits()`. Memerlukan `Authorization: Bearer <token>` (berlaku untuk role `PEMINJAM` maupun `ADMIN`, sama seperti `GET /api/buildings`).
- **Response `200 OK`:**
  ```json
  {
    "success": true,
    "message": "OK",
    "data": [
      "Diklat",
      "IGD",
      "Poli Umum"
    ]
  }
  ```
- **Catatan integrasi:** Digunakan bersama field opsional `"unit"` pada `POST /api/bookings` (lihat Bagian C di atas).
