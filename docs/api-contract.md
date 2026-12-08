# Kontrak REST API — SIMRT Multiplatform (`v1`)

Dokumen ini menjadi **antarmuka integrasi (CPMK-TIO5023-2)** antara:
- **Backend Java (Anggota 1):** Apache Tomcat 9 (`http://<host>:8080/SIMRT/api/*`) menggunakan [SimrtRoomStore.java](../src/main/java/com/rs/simrt/service/SimrtRoomStore.java) & MySQL `db_simrt`.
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
- **Respons Error (400 / 401 / 404 / 409 / 500):**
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
        "statusLabel": "Tersedia (0 Peminjam)",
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

### C. Peminjaman (Bookings)
#### `GET /api/bookings`
Memanggil `SimrtRoomStore.getAllBookings()` (otomatis menjalankan `syncExpiredBookings()`).
- **Query Params (opsional):**
  - `borrowerName` — filter pengajuan milik peminjam tertentu
  - `roomId` — filter berdasarkan ruangan
  - `status` — filter status (`MENUNGGU`, `DISETUJUI`, `BERLANGSUNG`, `SELESAI`, `DITOLAK`, `DIBATALKAN`)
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
        "borrowerName": "Staf Peminjam",
        "title": "Rapat kecilan",
        "date": "2026-12-07",
        "startTime": "10:02",
        "endTime": "11:02",
        "urgency": "RUTIN",
        "status": "SELESAI",
        "note": "jwei"
      }
    ]
  }
  ```

#### `POST /api/bookings`
Validasi ruangan tidak sedang maintenance (`isRoomUnderMaintenance`), validasi tidak bentrok dengan jadwal disetujui (`hasApprovedRoomConflict`), lalu memanggil `addBooking(...)` + `addNotification("ADMIN", ...)`.
- **Request:**
  ```json
  {
    "roomId": "R-01",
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
- **Response `201 Created`:** Mengembalikan objek booking yang baru dibuat.
- **Error `409 Conflict`:** Ruangan bentrok jadwal yang sudah disetujui atau sedang maintenance.

#### `PUT /api/bookings/action`
Menangani aksi perubahan status/jadwal peminjaman:
- `action`: `"APPROVE"` | `"REJECT"` | `"CANCEL"` | `"RESCHEDULE"`
- **Contoh Request (`APPROVE` / `REJECT` / `CANCEL`):**
  ```json
  {
    "bookingId": "BK-123456",
    "action": "APPROVE",
    "actorName": "Administrator Sistem",
    "actorRole": "ADMIN",
    "reason": "Pengajuan disetujui Admin."
  }
  ```
- **Contoh Request (`RESCHEDULE`):**
  ```json
  {
    "bookingId": "BK-123456",
    "action": "RESCHEDULE",
    "actorName": "Staf Peminjam",
    "actorRole": "PEMINJAM",
    "date": "2026-12-11",
    "startTime": "13:00",
    "endTime": "15:00"
  }
  ```
- **Catatan `APPROVE`:** Memanggil `approveBookingWithCompetition(...)` yang otomatis menolak pengajuan `MENUNGGU` lain yang bentrok, lalu mengembalikan `rejectedCompetitors` di `data`.

#### `GET /api/bookings/history?bookingId=BK-594089`
Memanggil `SimrtRoomStore.getBookingHistory(bookingId)`.
- **Response `200 OK`:** Array `[{ "eventType", "fromStatus", "toStatus", "fromStatusLabel", "toStatusLabel", "description", "actorName", "actorRole", "changedAt" }]`.

---

### D. Notifikasi
#### `GET /api/notifications?role=PEMINJAM`
Memanggil `SimrtRoomStore.getNotificationsForRole(role)`.
- **Response `200 OK`:** Array `[{ "id", "targetRole", "title", "message", "timeLabel", "category", "read" }]`.

#### `POST /api/notifications/read`
Memanggil `SimrtRoomStore.markAllNotificationsRead(role)`.
- **Request:**
  ```json
  {
    "role": "PEMINJAM"
  }
  ```
