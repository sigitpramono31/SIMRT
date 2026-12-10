# Kontrak REST API — SIMRT Multiplatform (`v2` — Selaras Commit `c3ee24e`)

Dokumen ini menjadi **antarmuka integrasi (CPMK-TIO5023-2)** antara:
- **Backend Java (Anggota 1):** Apache Tomcat 9 (`http://<host>:8080/SIMRT/api/*`) menggunakan [`SimrtRoomStore.java`](../src/main/java/com/rs/simrt/service/SimrtRoomStore.java) & MySQL `db_simrt` (sudah termasuk migrasi `V20261210__personalize_bookings_and_notifications.sql`).
- **Mobile Flutter (Anggota 2 & Anggota 1):** `simrt_mobile/` melalui HTTP JSON.

---

## 1. Konvensi Umum

- **Base URL:**
  - Emulator Android: `http://10.0.2.2:8080/SIMRT/api`
  - HP Fisik (1 Wi-Fi): `http://<IP-Laptop>:8080/SIMRT/api`
  - Web / Desktop lokal: `http://localhost:8080/SIMRT/api`
- **Format Body & Response:** `Content-Type: application/json; charset=UTF-8`
- **CORS Header Wajib (`CorsFilter`):**
  - `Access-Control-Allow-Origin: *`
  - `Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS`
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
      "active": true
    }
  }
  ```
- **Error `401 Unauthorized`:** Akun tidak ditemukan, nonaktif, atau kata sandi salah.

---

### B. Gedung & Ruangan
#### `GET /api/buildings`
Memanggil `SimrtRoomStore.getAllBuildings()`.
- **Response `200 OK`:** Array `[{ "code", "name", "floorCount", "active" }]`.

#### `GET /api/rooms`
Memanggil `SimrtRoomStore.getRoomsWithEvaluatedStatus(...)` (jika query filter dikirim) atau `getRoomsWithCurrentStatus(...)` (jika tanpa parameter).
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

#### `PUT /api/rooms/maintenance` *(Admin)*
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
- Jika query `borrowerNip` dikirim → memanggil `SimrtRoomStore.getBookingsByBorrowerNip(borrowerNip)`.
- Jika tanpa `borrowerNip` (Admin) → memanggil `SimrtRoomStore.getAllBookings()`.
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
- **Request:**
  ```json
  {
    "roomId": "R-01",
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

#### `GET /api/bookings/history?bookingId=BK-594089&borrowerNip=peminjam`
- Jika `borrowerNip` dikirim (Peminjam) → memanggil `SimrtRoomStore.getBookingHistoryForBorrower(bookingId, borrowerNip)`.
- Jika tanpa `borrowerNip` (Admin) → memanggil `SimrtRoomStore.getBookingHistory(bookingId)`.
- **Response `200 OK`:** Array `[{ "eventType", "fromStatus", "toStatus", "description", "actorName", "actorNip", "actorRole", "changedAt" }]`.

---

### D. Notifikasi Personal (Berbasis `recipient_nip`)
#### `GET /api/notifications?nip=peminjam`
Memanggil `SimrtRoomStore.getNotificationsForUser(nip)`.
- **Response `200 OK`:** Array `[{ "id", "targetRole", "title", "message", "timeLabel", "category", "read" }]`.

#### `POST /api/notifications/read`
Memanggil `SimrtRoomStore.markAllNotificationsRead(nip)`.
- **Request:**
  ```json
  {
    "nip": "peminjam"
  }
  ```
