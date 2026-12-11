# Panduan Pembuatan Endpoint REST API Java — SIMRT (Untuk Anggota 1)

Dokumen ini adalah panduan implementasi endpoint REST API di backend **Java SIMRT (NetBeans + Apache Tomcat 9 + Servlet 4.0)** agar langsung terhubung dengan aplikasi **`simrt_mobile` (Flutter)** tanpa mengubah kode Web ZKoss (`*.zul`) dan tanpa framework berat.

> **Referensi Kontrak JSON:** [`docs/api-contract.md`](api-contract.md)
> **Target Branch Git:** `feat/backend-api` (buat dari `main` terbaru)

---

## 1. Persiapan Branch & Dependency (`pom.xml`)

1. Pastikan lokal Anda sudah sinkron dengan `main` lalu buat branch baru:
   ```powershell
   git checkout main
   git pull origin main
   git checkout -b feat/backend-api
   ```
2. Tambahkan **1 dependency saja (`gson`)** di dalam `<dependencies>` pada `pom.xml`:
   ```xml
   <!-- JSON Serializer untuk REST API -->
   <dependency>
       <groupId>com.google.code.gson</groupId>
       <artifactId>gson</artifactId>
       <version>2.11.0</version>
   </dependency>
   ```
3. Tidak perlu mengubah `web.xml` karena Tomcat 9 mendukung anotasi `@WebServlet` dan `@WebFilter` secara otomatis.

---

## 2. Struktur Folder yang Dibuat

Buat package baru **`com.rs.simrt.api`** di `src/main/java/com/rs/simrt/api/` berisi 6 file ringan:

```text
src/main/java/com/rs/simrt/api/
├── CorsFilter.java             # Header CORS + handle preflight OPTIONS (/api/*)
├── ApiJson.java                # Helper Gson: baca JSON & kirim {success, message, data}
├── AuthApiServlet.java         # POST /api/auth/login
├── RoomApiServlet.java         # GET /api/buildings, GET /api/rooms, PUT /api/rooms/maintenance
├── BookingApiServlet.java      # GET/POST /api/bookings, PUT /api/bookings/action, GET /api/bookings/history
└── NotificationApiServlet.java # GET /api/notifications, POST /api/notifications/read
```

---

## 3. Ringkasan Pemetaan Endpoint ke `SimrtRoomStore.java`

Seluruh logika bisnis sudah ada di `SimrtRoomStore.java` — Servlet hanya meneruskan parameter & mengembalikan JSON:

| Method & URL | Servlet | Method di `SimrtRoomStore.java` |
| :--- | :--- | :--- |
| `POST /api/auth/login` | `AuthApiServlet` | `authenticate(nip, password)` |
| `GET /api/buildings` | `RoomApiServlet` | `getAllBuildings()` |
| `GET /api/rooms` | `RoomApiServlet` | `getRoomsWithEvaluatedStatus(date, start, end, "ALL")` *(lalu filter `minCapacity` & `building` jika dikirim)* atau `getRoomsWithCurrentStatus(today, now)` |
| `PUT /api/rooms/maintenance` | `RoomApiServlet` | `setRoomMaintenance(roomId, reason)` / `clearRoomMaintenance(roomId)` |
| `GET /api/bookings` | `BookingApiServlet` | `getBookingsByBorrowerNip(borrowerNip)` *(jika `borrowerNip` ada)* atau `getAllBookings()` |
| `POST /api/bookings` | `BookingApiServlet` | `addBooking(item, borrowerNip, borrowerName, actorRole)` *(otomatis status `DISETUJUI` / "Terjadwal")* |
| `PUT /api/bookings/action` | `BookingApiServlet` | `cancelBookingForUser(bookingId, borrowerNip, actorName, actorRole, reason)` *(saat `action = "CANCEL"`)* |
| `GET /api/bookings/history` | `BookingApiServlet` | `getBookingHistoryForBorrower(bookingId, borrowerNip)` *(Peminjam)* atau `getBookingHistory(bookingId)` *(Admin)* |
| `GET /api/notifications` | `NotificationApiServlet` | `getNotificationsForUser(nip)` |
| `POST /api/notifications/read` | `NotificationApiServlet` | `markAllNotificationsRead(nip)` |

---

## 4. Contoh Implementasi File Inti

### A. `CorsFilter.java`
```java
package com.rs.simrt.api;

import java.io.IOException;
import javax.servlet.*;
import javax.servlet.annotation.WebFilter;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

@WebFilter("/api/*")
public class CorsFilter implements Filter {
    @Override
    public void doFilter(ServletRequest request, ServletResponse response, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest req = (HttpServletRequest) request;
        HttpServletResponse resp = (HttpServletResponse) response;

        resp.setHeader("Access-Control-Allow-Origin", "*");
        resp.setHeader("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS");
        resp.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization");

        if ("OPTIONS".equalsIgnoreCase(req.getMethod())) {
            resp.setStatus(HttpServletResponse.SC_OK);
            return;
        }
        chain.doFilter(request, response);
    }
}
```

### B. `ApiJson.java`
```java
package com.rs.simrt.api;

import com.google.gson.Gson;
import com.google.gson.reflect.TypeToken;
import java.io.BufferedReader;
import java.io.IOException;
import java.lang.reflect.Type;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

public final class ApiJson {
    private static final Gson GSON = new Gson();
    private static final Type MAP_TYPE = new TypeToken<Map<String, Object>>() {}.getType();

    private ApiJson() {}

    public static Map<String, Object> readMap(HttpServletRequest req) throws IOException {
        StringBuilder sb = new StringBuilder();
        try (BufferedReader reader = req.getReader()) {
            String line;
            while ((line = reader.readLine()) != null) {
                sb.append(line);
            }
        }
        if (sb.toString().trim().isEmpty()) return Collections.emptyMap();
        Map<String, Object> map = GSON.fromJson(sb.toString(), MAP_TYPE);
        return map == null ? Collections.emptyMap() : map;
    }

    public static String str(Map<String, Object> map, String key) {
        Object val = map.get(key);
        return val == null ? "" : val.toString().trim();
    }

    public static void send(HttpServletResponse resp, int status, boolean success,
                            String message, Object data) throws IOException {
        resp.setStatus(status);
        resp.setContentType("application/json; charset=UTF-8");
        Map<String, Object> envelope = new LinkedHashMap<>();
        envelope.put("success", success);
        envelope.put("message", message);
        envelope.put("data", data);
        resp.getWriter().write(GSON.toJson(envelope));
    }
}
```

### C. `AuthApiServlet.java`
```java
package com.rs.simrt.api;

import com.rs.simrt.model.UserItem;
import com.rs.simrt.service.SimrtRoomStore;
import java.io.IOException;
import java.util.Map;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

@WebServlet("/api/auth/login")
public class AuthApiServlet extends HttpServlet {
    @Override
    protected void doPost(HttpServletRequest req, HttpServletResponse resp) throws IOException {
        Map<String, Object> body = ApiJson.readMap(req);
        String nip = ApiJson.str(body, "username");
        String pass = ApiJson.str(body, "password");

        if (nip.isEmpty() || pass.isEmpty()) {
            ApiJson.send(resp, 400, false, "NIP dan Password wajib diisi.", null);
            return;
        }

        UserItem user = SimrtRoomStore.getInstance().authenticate(nip, pass);
        if (user == null) {
            ApiJson.send(resp, 401, false, "Akun tidak ditemukan, nonaktif, atau kata sandi salah.", null);
            return;
        }
        ApiJson.send(resp, 200, true, "Login berhasil", user);
    }
}
```

### D. `RoomApiServlet.java`
- Anotasi: `@WebServlet(urlPatterns = {"/api/buildings", "/api/rooms", "/api/rooms/maintenance"})`
- `doGet`:
  - Jika `req.getServletPath()` == `"/api/buildings"` → kirim `store.getAllBuildings()`.
  - Jika `req.getServletPath()` == `"/api/rooms"`:
    - Jika query `date`, `start`, `end` ada → panggil `store.getRoomsWithEvaluatedStatus(date, start, end, "ALL")`, lalu filter `building` (jika bukan `ALL`/kosong) dan `minCapacity` (jika > 0).
    - Jika tanpa query → panggil `store.getRoomsWithCurrentStatus(todayIso, nowHHmm)` dengan zona `Asia/Jakarta`.
- `doPut` (`/api/rooms/maintenance`):
  - Baca `roomId`, `maintenanceMode` (boolean), `reason`.
  - Jika `maintenanceMode == true` → `store.setRoomMaintenance(roomId, reason)`, else `store.clearRoomMaintenance(roomId)`.

### E. `BookingApiServlet.java`
- Anotasi: `@WebServlet(urlPatterns = {"/api/bookings", "/api/bookings/action", "/api/bookings/history"})`
- `doGet`:
  - `"/api/bookings"`: jika query `borrowerNip` ada → `store.getBookingsByBorrowerNip(borrowerNip)`, else `store.getAllBookings()`. (Opsional filter tambahan `roomId` / `status`.)
  - `"/api/bookings/history"`: baca query `bookingId` & `borrowerNip`. Jika `borrowerNip` ada → `store.getBookingHistoryForBorrower(bookingId, borrowerNip)`, else `store.getBookingHistory(bookingId)`.
- `doPost` (`"/api/bookings"`):
  - Baca `roomId`, `borrowerNip`, `borrowerName`, `actorRole`, `title`, `date`, `startTime`, `endTime`, `urgency`, `note`.
  - Cari `RoomItem` dari `store.getAllRooms()` untuk mendapat `roomName` (jika tidak ada → `404`).
  - Buat ID `"BK-" + (System.currentTimeMillis() % 1000000)` dan objek `new BookingItem(id, roomId, room.getName(), borrowerNip, borrowerName, title, date, startTime, endTime, urgency, "DISETUJUI", note)`.
  - Panggil `boolean ok = store.addBooking(item, borrowerNip, borrowerName, actorRole)`.
  - Jika `!ok` → kirim `409 Conflict` (`"Ruangan sedang maintenance atau jadwal bertabrakan."`). Jika `ok` → kirim `201 Created` dengan `data = item`.
- `doPut` (`"/api/bookings/action"`):
  - Baca `bookingId`, `action`, `borrowerNip`, `actorName`, `actorRole`, `reason`.
  - Jika `"CANCEL".equalsIgnoreCase(action)`:
    - Panggil `boolean ok = store.cancelBookingForUser(bookingId, borrowerNip, actorName, actorRole, reason)`.
    - Jika `!ok` → kirim `400` (`"Peminjaman tidak dapat dibatalkan."`). Jika `ok` → kirim `200 OK`.

### F. `NotificationApiServlet.java`
- Anotasi: `@WebServlet(urlPatterns = {"/api/notifications", "/api/notifications/read"})`
- `doGet` (`"/api/notifications"`): baca query `nip` → kirim `store.getNotificationsForUser(nip)`.
- `doPost` (`"/api/notifications/read"`): baca `nip` dari body JSON → panggil `store.markAllNotificationsRead(nip)` → kirim `200 OK`.

---

## 5. Checklist Pengujian Postman (Sebelum Push PR)

Setelah **Clean and Build** & **Run** di NetBeans (Tomcat 9):

- [ ] `POST http://localhost:8080/SIMRT/api/auth/login` dengan `{"username":"peminjam","password":"123456"}` → `200 OK`
- [ ] `POST http://localhost:8080/SIMRT/api/auth/login` dengan password salah → `401 Unauthorized`
- [ ] `GET http://localhost:8080/SIMRT/api/buildings` → `200 OK` berisi daftar gedung
- [ ] `GET http://localhost:8080/SIMRT/api/rooms` → `200 OK` berisi daftar ruangan + status
- [ ] `POST http://localhost:8080/SIMRT/api/bookings` → `201 Created` (cek di Web SIMRT langsung muncul sebagai **Terjadwal**)
- [ ] `GET http://localhost:8080/SIMRT/api/bookings?borrowerNip=peminjam` → `200 OK`
- [ ] `GET http://localhost:8080/SIMRT/api/bookings/history?bookingId=<ID>&borrowerNip=peminjam` → `200 OK`
- [ ] `PUT http://localhost:8080/SIMRT/api/bookings/action` (`action: "CANCEL"`) → `200 OK`
- [ ] `GET http://localhost:8080/SIMRT/api/notifications?nip=peminjam` & `POST /api/notifications/read` → `200 OK`

Jika semua lulus:
```powershell
git add pom.xml src/main/java/com/rs/simrt/api
git commit -m "feat(api): tambah REST API servlet dan CORS untuk integrasi SIMRT Mobile"
git push -u origin feat/backend-api
```
Lalu buka Pull Request ke `main` agar Anggota 2 bisa langsung menguji login & integrasi real-time dari APK Android!
