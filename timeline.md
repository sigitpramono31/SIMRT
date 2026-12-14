# Checklist & Timeline Proyek SIMRT Multiplatform (2 Orang — MK TIO5023)

> **Strategi:** Backend Java + Web SIMRT (Tomcat 9 + MySQL `db_simrt`) + **REST API (`/api/*`)** + **Aplikasi Multiplatform Flutter (`simrt_mobile/`)** → Build APK Android.
> **Skala Waktu:** 4 Fase (4 Minggu ideal, atau kompres ke 2 Minggu / 3–4 hari per fase jika deadline dekat).

---

## Pembagian Peran

- **Anggota 1 (Rekan Tim):** Web SIMRT & Database `db_simrt` *(sudah jadi)*, **REST API Java (`/api/*`)**, & **Modul Admin di Flutter** (`lib/screens/admin/`).
  - Branch Git: `feat/backend-api`, `feat/mobile-admin`
- **Anggota 2 (Anda):** **Kerangka Flutter (`simrt_mobile/`)**, **Android Lifecycle (`CPMK-1`)**, **Wireframe & Modul Peminjam** (`lib/screens/peminjam/`), **Uji Pengguna & Revisi UX**, & **Build APK**.
  - Branch Git: `feat/mobile-core`, `feat/mobile-peminjam`
- **Bersama:** Kontrak REST API, integrasi & uji end-to-end (APK ↔ Web), laporan BAB I–IV, & demo.

---

## Fase 1 — Pondasi, Desain, & Kontrak Integrasi *(Minggu 1 / Hari 1–3)*

### Setup Bersama & Lingkungan
- [x] **[Selesai]** Import database [db_simrt.sql](file:///d:/Magang/db_simrt.sql) ke MySQL (`db_simrt`) via SQLyog
- [x] **[Selesai]** Jalankan Web SIMRT di NetBeans + Apache Tomcat 9 (`http://localhost:8080/SIMRT`)
- [x] **[Anggota 2]** Cek kesiapan Flutter & Android SDK (`flutter doctor` — Flutter `3.47.9`, Android toolchain SDK `36.1.0`, & Chrome semuanya `[√]` hijau) *(CPMK-4)*
- [x] **[Bersama]** Sepakati & buat dokumen **Kontrak REST API** di [docs/api-contract.md](file:///d:/Magang/SIMRT/docs/api-contract.md) *(CPMK-2)*
- [x] **[Anggota 2]** Buat proyek Flutter `simrt_mobile/` + struktur folder modular (`core/`, `models/`, `services/`, `state/`, `screens/peminjam/`, `screens/admin/`, `widgets/`) *(CPMK-2)*
- [x] **[Anggota 2]** Buat **User Flow & Wireframe** layar mobile ([docs/user-flow-wireframe.md](file:///d:/Magang/SIMRT/docs/user-flow-wireframe.md)) *(CPMK-3)*
- [x] **[Anggota 1]** Tambah dependensi `gson` di `pom.xml` & siapkan package `com.rs.simrt.api` (`8a3053d`) *(CPMK-2)*

---

## Fase 2 — Pengembangan Inti Paralel *(Minggu 2 / Hari 4–7)*

### Tugas Anggota 1 (Backend REST API — Java Tomcat 9)
- [x] Buat `CorsFilter`, `ApiTokenStore` (Bearer Token), & `ApiServlet` di `com.rs.simrt.api` (`8a3053d`) *(CPMK-2)*
- [x] Buat endpoint `POST /api/auth/login`, `POST /api/auth/logout`, `GET /api/health`, `GET /api/rooms`, `GET /api/buildings` *(CPMK-2)*
- [x] Buat endpoint `GET/POST /api/bookings`, `PUT /api/bookings/action` (cancel), `GET /api/bookings/history`, `GET/POST /api/notifications` *(CPMK-2; booking valid otomatis terjadwal, bentrok ditolak saat pengajuan)*
- [ ] Uji seluruh endpoint dengan Postman & simpan dokumentasi hasil uji ke `docs/` *(CPMK-2, CPMK-4)*

### Tugas Anggota 2 (Flutter Core, Android Lifecycle, & Modul Peminjam)
- [x] Implementasi **Android Lifecycle** (`MainActivity` + `WidgetsBindingObserver` di `simrt_mobile/lib/main.dart`: auto-refresh saat `resumed`, simpan URL server & sesi lokal) *(CPMK-1)*
- [x] Buat layer `models/` (User, Room, Booking, BookingHistory, Notification) & `services/api_service.dart` *(CPMK-2)*
- [x] Bangun layar **Login** (`simrt_mobile/lib/screens/login_screen.dart` + pengaturan alamat server lokal `10.0.2.2:8080/SIMRT` / IP Wi-Fi) *(CPMK-3)*
- [x] Jalankan `flutter pub get`, `flutter analyze` (`No issues found!`), & `flutter test` (`All tests passed!`) di `simrt_mobile/` *(CPMK-4)*
- [x] Lengkapi layar **Dashboard Peminjam** & **Daftar + Filter Ruangan** (`peminjam_dashboard_tab.dart`, `peminjam_rooms_tab.dart`) *(CPMK-3)*
- [x] Bangun layar **Form Ajukan Peminjaman** (`peminjam_booking_form_tab.dart`, validasi jam & jadwal terlewat/bentrok) *(CPMK-3)*
- [x] Bangun layar **Pengajuan Saya** (`peminjam_my_bookings_tab.dart`: Batalkan, Riwayat Status) & **Notifikasi** (`notification_sheet.dart`); perubahan jadwal tidak tersedia *(CPMK-3)*

---

## Fase 3 — Integrasi Fitur Admin & Sinkronisasi *(Minggu 3 / Hari 8–11)*

### Tugas Anggota 1 (Modul Admin di Flutter — `feat/mobile-admin`)
- [x] Bangun **Dashboard Admin** dengan ringkasan jadwal terkonfirmasi *(CPMK-2)*
- [x] Bangun tab **Jadwal** untuk pemantauan jadwal terkonfirmasi/berlangsung; tidak ada antrean persetujuan manual *(CPMK-3)*
- [x] Bangun tab **Status Ruangan** untuk pemantauan saja; pengaturan maintenance belum tersedia di mobile *(CPMK-3)*

### Tugas Anggota 2 (Ketahanan & UX Mobile)
- [x] Tangani kondisi error/offline (server mati, timeout, loading state, pesan validasi, tombol Coba Lagi) *(CPMK-1, CPMK-3)*
- [x] Tangani tombol Back Android (`PopScope`), pull-to-refresh, & badge notifikasi belum dibaca *(CPMK-1)*

### Integrasi Bersama
- [ ] Merge seluruh branch (`feat/*`) ke `main` dengan riwayat commit 2 orang yang rapi *(CPMK-2)*
- [ ] Uji sinkronisasi: **Ajukan dari APK → status otomatis terjadwal → pantau di Admin → cek riwayat**; pastikan slot bentrok ditolak *(CPMK-4)*
- [ ] Uji di **Emulator Android** & **HP Android fisik** (1 jaringan Wi-Fi) *(CPMK-4)*

---

## Fase 4 — Uji Pengguna, Revisi, Build APK, & Demo *(Minggu 4 / Hari 12–14)*

- [x] **[Anggota 2]** Siapkan template **Skenario Uji Fungsi (11 kasus)**, protokol **Uji Pengguna**, & matriks revisi di [docs/uji-pengguna.md](file:///d:/Magang/SIMRT/docs/uji-pengguna.md) *(CPMK-3, CPMK-4)*
- [ ] **[Anggota 1]** Jalankan & lengkapi hasil **Skenario Uji Fungsi** bersama saat REST API aktif *(CPMK-4)*
- [ ] **[Anggota 2]** Lakukan **Uji Pengguna** (3–5 responden) & catat min. 2–3 temuan perbaikan UX *(CPMK-3)*
- [ ] **[Bersama]** Implementasikan **revisi hasil uji** + dokumentasikan *Temuan → Revisi → Hasil* (screenshot sebelum & sesudah + commit `fix:`) *(CPMK-3)*
- [x] **[Anggota 2]** Buat draft panduan install, perintah, & build di [simrt_mobile/README.md](file:///d:/Magang/SIMRT/simrt_mobile/README.md) *(di-update berkala hingga Fase 4)* *(CPMK-4)*
- [x] **[Anggota 2]** Tes build **`app-debug.apk`** berhasil (`simrt_mobile/build/app/outputs/flutter-apk/app-debug.apk`) + optimasi `android/gradle.properties` *(CPMK-4)*
- [ ] **[Anggota 2]** Build **`app-release.apk`** final (`flutter build apk --release`) setelah integrasi & revisi selesai *(CPMK-4)*
- [ ] **[Anggota 1]** Tulis panduan setup backend & **alasan serta batas alat** di `README.md` *(CPMK-4)*
- [ ] **[Bersama]** Finalisasi laporan BAB I–IV & simulasi demo presentasi *(CPMK-1 s.d. 4)*

---

## Checklist Bukti Laporan TIO5023

- [x] **CPMK-1 (BAB II & III):** Diagram arsitektur, diagram siklus hidup Android, uraian konsep, & rujukan kode nyata ([docs/arsitektur-dan-lifecycle.md](file:///d:/Magang/SIMRT/docs/arsitektur-dan-lifecycle.md))
- [ ] **CPMK-2 (BAB III):** Rancangan modul, alur data, struktur kode, kontrak REST API, strategi multiplatform, & bukti pemisahan repositori/Git 2 orang
- [ ] **CPMK-3 (BAB I, III, & IV):** Pengguna, kebutuhan fungsional, user flow/wireframe, catatan uji pengguna, & bukti revisi + hasilnya
- [ ] **CPMK-4 (BAB III & IV):** APK siap dijalankan, kode sumber, petunjuk build, alasan & batas alat, skenario & hasil uji fungsi, & kesiapan demonstrasi
