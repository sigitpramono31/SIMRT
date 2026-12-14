# SIMRT Mobile (`simrt_mobile`) — Panduan Setup, Perintah, & Build

Aplikasi multiplatform **Flutter (Android APK & Web)** untuk **SIMRT (Sistem Informasi Manajemen Ruangan Terpadu)** — dikembangkan untuk memenuhi mata kuliah **TIO5023 (Pemrograman Perangkat Bergerak)**.

> **Dokumen hidup (Living Document):** Panduan ini akan terus diperbarui seiring fitur, endpoint API, hasil uji pengguna, dan build APK berkembang.
> **Referensi terkait:**
> - Timeline & Checklist 2 Orang: [`../timeline.md`](../timeline.md)
> - Kontrak REST API: [`../docs/api-contract.md`](../docs/api-contract.md)
> - User Flow & Wireframe: [`../docs/user-flow-wireframe.md`](../docs/user-flow-wireframe.md)
> - Arsitektur & Siklus Hidup Android (CPMK-1): [`../docs/arsitektur-dan-lifecycle.md`](../docs/arsitektur-dan-lifecycle.md)
> - Skenario Uji Fungsi & Uji Pengguna (CPMK-3 & 4): [`../docs/uji-pengguna.md`](../docs/uji-pengguna.md)

---

## 1. Pembagian Tanggung Jawab Kode (CPMK-2)

```text
simrt_mobile/
├── android/                  # Konfigurasi Android (MainActivity, AndroidManifest) — Anggota 2
├── lib/
│   ├── main.dart             # Entry point + WidgetsBindingObserver (Android Lifecycle) — Anggota 2
│   ├── core/                 # Konfigurasi URL server & tema aplikasi — Anggota 2
│   ├── models/               # Model data JSON (User, Room, Booking, History, Notif) — Anggota 2
│   ├── services/             # Klien HTTP REST API (api_service.dart) — Anggota 2
│   ├── state/                # State management & sesi lokal (app_state.dart) — Anggota 2
│   ├── widgets/              # Komponen UI pakai ulang (status_badge.dart) — Bersama
│   └── screens/
│       ├── login_screen.dart # Layar Login + Atur Alamat Server — Anggota 2
│       ├── peminjam/         # Modul Peminjam (Dashboard, Ruangan, Ajukan, Pengajuan) — Anggota 2
│       └── admin/            # Modul Admin (Dashboard, Jadwal, Status Ruangan baca-saja) — Anggota 1
└── test/                     # Widget & unit test — Bersama
```

---

## 2. Prasyarat & Instalasi Awal (Dari Nol)

Pastikan alat berikut sudah terpasang di laptop:

1. **Flutter SDK (Channel Stable)** — terverifikasi di `3.47.9` (sudah termasuk Dart SDK).
   - Pastikan folder `flutter\bin` sudah masuk di Environment Variable `PATH`.
2. **Android Studio + Android SDK** (untuk Emulator & build APK Android):
   - Buka **Android Studio → Settings → Languages & Frameworks → Android SDK → tab SDK Tools**.
   - Centang dan install:
     - **Android SDK Command-line Tools (latest)** *(wajib agar `flutter doctor` & `flutter build apk` tidak error)*
     - **Android SDK Build-Tools**
     - **Android SDK Platform-Tools**
     - **Android Emulator** *(jika tidak memakai HP fisik)*
3. **Terima Lisensi Android** (jalankan sekali di PowerShell/CMD):
   ```powershell
   flutter doctor --android-licenses
   ```
   Tekan `y` lalu `Enter` untuk menyetujui semua lisensi.
4. **Backend SIMRT Berjalan Lokal:**
   - MySQL (XAMPP / Laragon) aktif dengan database `db_simrt` sudah di-import dari `db_simrt.sql`.
   - Proyek Java `SIMRT` sudah di-build dan di-deploy ke **Apache Tomcat 9** (`http://localhost:8080/SIMRT`).

## 3. Build & Jalankan Backend REST API

Dari root proyek Java `SIMRT`, build WAR:

```powershell
mvn clean package
```

Deploy `target\SIMRT.war` ke folder `webapps` Tomcat 9, lalu jalankan Tomcat. Konfigurasi default database adalah `localhost:3306/db_simrt`, user `root`, password kosong. Jika konfigurasi MySQL berbeda, atur environment variable sebelum Tomcat dijalankan:

```powershell
$env:SIMRT_DB_URL = 'jdbc:mysql://localhost:3306/db_simrt?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=Asia/Jakarta'
$env:SIMRT_DB_USER = 'root'
$env:SIMRT_DB_PASSWORD = 'password-mysql-anda'
```

Jika `CATALINA_HOME` sudah menunjuk ke instalasi Tomcat, deploy WAR dengan:

```powershell
Copy-Item .\target\SIMRT.war "$env:CATALINA_HOME\webapps\SIMRT.war" -Force
```

Uji backend dan koneksi MySQL:

```powershell
Invoke-RestMethod 'http://localhost:8080/SIMRT/api/health'
```

Login menghasilkan bearer token. Gunakan token itu pada request API berikutnya:

```powershell
$api = 'http://localhost:8080/SIMRT/api'
$body = @{ username = 'NIP-ANDA'; password = 'PASSWORD-ANDA' } | ConvertTo-Json
$login = Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body $body
$headers = @{ Authorization = "Bearer $($login.data.token)" }
Invoke-RestMethod "$api/rooms" -Headers $headers
```

Flutter Web dari localhost diizinkan secara default. Untuk origin web lain, atur `SIMRT_CORS_ORIGINS` ke origin yang tepat, misalnya `http://192.168.1.15:5000`; pisahkan beberapa origin dengan koma. APK Android native tidak menggunakan CORS.

---

## 4. Verifikasi Lingkungan & Instalasi Dependensi

Buka terminal (PowerShell / CMD) dan arahkan ke folder `simrt_mobile`:

```powershell
cd D:\Magang\SIMRT\simrt_mobile
```

Jalankan perintah berikut secara berurutan:

```powershell
# 1. Cek kesiapan Flutter, Chrome, & Android toolchain
flutter doctor

# 2. Unduh seluruh package (http, shared_preferences, dll.)
flutter pub get

# 3. Cek apakah ada error/warning kode Dart
flutter analyze

# 4. Jalankan automated widget test
flutter test
```

---

## 5. Menjalankan Aplikasi (Development)

Cek terlebih dahulu perangkat yang terdeteksi:

```powershell
flutter devices
```

### A. Menjalankan di Browser Web (Chrome — Paling Ringan)
```powershell
flutter run -d chrome
```
- Base URL default di Web: `http://localhost:8080/SIMRT/api`

### B. Menjalankan di Emulator Android
1. Jalankan Emulator Android dari **Android Studio → Device Manager**.
2. Jalankan:
   ```powershell
   flutter run
   ```
- Base URL default di Emulator Android: `http://10.0.2.2:8080/SIMRT/api` *(alamat khusus emulator menuju `localhost` laptop)*.

### C. Menjalankan di HP Android Fisik (1 Jaringan Wi-Fi)
1. Aktifkan **Developer Options → USB Debugging** di HP, lalu sambungkan kabel USB ke laptop.
2. Cek IP Wi-Fi laptop Anda dengan perintah:
   ```powershell
   ipconfig
   ```
   Catat nilai **IPv4 Address** pada adapter Wi-Fi (contoh: `192.168.1.15`).
3. Jalankan aplikasi ke HP:
   ```powershell
   flutter run
   ```
4. Pada layar **Login**, klik **Atur Alamat Server** lalu isi:
   ```text
   http://192.168.1.15:8080/SIMRT/api
   ```
   *(Sesuaikan IP dengan IPv4 laptop Anda; pastikan Windows Firewall mengizinkan port `8080` pada jaringan lokal).*

---

## 6. Build File APK (Untuk Uji Pengguna & Demo — CPMK-4)

```powershell
# Build APK Debug (cepat, cocok untuk testing internal)
flutter build apk --debug

# Build APK Release (ukuran optimal, siap dikumpulkan & di-install di HP)
flutter build apk --release
```

Lokasi hasil file APK:
- Debug: `simrt_mobile\build\app\outputs\flutter-apk\app-debug.apk`
- Release: `simrt_mobile\build\app\outputs\flutter-apk\app-release.apk`

---

## 7. Perintah Git Kolaborasi 2 Orang (CPMK-2)

Selalu kerjakan fitur di branch masing-masing agar pemisahan tanggung jawab tercatat jelas:

```powershell
# Pertama kali membuat branch kerja Anda (Anggota 2)
git checkout -b feat/mobile-core

# Cek status perubahan
git status

# Simpan perubahan (commit) dengan pesan jelas
git add simrt_mobile docs timeline.md
git commit -m "feat(mobile): inisialisasi simrt_mobile, android lifecycle, dan kontrak API"

# Push branch ke remote repository
git push -u origin feat/mobile-core

# Ambil pembaruan terbaru dari main sebelum lanjut coding
git checkout main
git pull origin main
```

---

## 8. Alasan Pemilihan & Batas Alat *(Draft CPMK-4)*

- **Alasan pemilihan Flutter:** Satu basis kode (Dart) dapat menghasilkan aplikasi **Android APK** sekaligus **Web**, memiliki performa tinggi, dukungan kuat untuk pemantauan siklus hidup Android (`WidgetsBindingObserver`), dan integrasi HTTP JSON yang sederhana ke backend Java Tomcat 9 yang sudah ada.
- **Batas alat saat ini:**
  - Aplikasi masih terhubung ke server backend **Tomcat 9 + MySQL lokal** (membutuhkan 1 jaringan Wi-Fi yang sama untuk HP fisik, atau `10.0.2.2` untuk emulator).
  - Belum menggunakan push notification berbasis cloud (FCM); sinkronisasi notifikasi dilakukan melalui *pull-to-refresh* dan pembaruan otomatis saat siklus hidup `AppLifecycleState.resumed`.
  - Proses build APK memerlukan komponen Android SDK (`cmdline-tools`) dan RAM kosong yang cukup saat Gradle/Dart VM berjalan.

---

## 9. Troubleshooting Cepat

| Masalah | Penyebab | Solusi |
| :--- | :--- | :--- |
| `this and base files have different roots` (`C:` vs `D:`) saat build Kotlin | Proyek berada di drive `D:` sedangkan `Pub\Cache` berada di drive `C:` | Sudah diatasi dengan `kotlin.incremental=false` di `android/gradle.properties`. |
| `Out of memory` / `paging file too small (1455)` saat build Gradle | Bawaan template Flutter meminta `-Xmx8G` atau aplikasi berat (Android Studio/NetBeans) aktif bersamaan | Sudah diturunkan ke `-Xmx1536m` & `org.gradle.workers.max=2` di `android/gradle.properties`; tutup Android Studio saat build lewat terminal. |
| `cmdline-tools component is missing` di `flutter doctor` | Paket Command-line Tools belum terpasang di Android SDK | Buka Android Studio → SDK Manager → SDK Tools → install **Android SDK Command-line Tools (latest)**, lalu jalankan `flutter doctor --android-licenses`. |
| HP fisik tidak bisa mengakses `http://<IP>:8080/SIMRT/api` | Firewall Windows memblokir port `8080` atau HP beda jaringan Wi-Fi | Pastikan HP & laptop di 1 Wi-Fi yang sama, dan izinkan port `8080` di Windows Defender Firewall. |
| Gagal koneksi HTTP di Android 9+ | Android memblokir HTTP non-HTTPS secara default | Sudah diatasi dengan `android:usesCleartextTraffic="true"` di `android/app/src/main/AndroidManifest.xml`. |
| Error `CORS` saat dijalankan di Chrome (`-d chrome`) | Backend Tomcat belum menambahkan header CORS | Pastikan Anggota 1 sudah memasang `CorsFilter` sesuai `docs/api-contract.md`. |

---

## 10. Catatan Update Berkala (Changelog)

- **2026-12-08:** Pembuatan awal `README.md`, inisialisasi kerangka modular `simrt_mobile/` + Android Lifecycle (`WidgetsBindingObserver`) + kontrak API; verifikasi `flutter pub get`, `flutter analyze` (`No issues found!`), dan `flutter test` (`All tests passed!`) lulus.
- **2026-12-08 (Update 2):** Modul Peminjam selesai penuh (`Dashboard`, `Daftar & Filter Ruangan`, `Form Ajukan Peminjaman`, `Pengajuan Saya` dengan `Reschedule`/`Batalkan`/`Riwayat Status`, `Pusat Notifikasi` dengan badge, serta penanganan tombol Back Android `PopScope`); `flutter analyze` (`No issues found!`) dan `flutter test` (`2/2 All tests passed!`).
- **2026-12-09 (Update 3):** PR #1 & PR #2 di-merge ke `main`; ditambahkan dokumentasi bukti laporan `docs/arsitektur-dan-lifecycle.md` (CPMK-1) dan `docs/uji-pengguna.md` (CPMK-3 & 4).
- **2026-12-09 (Update 4):** Android SDK `cmdline-tools` & lisensi aktif (`flutter doctor` hijau untuk Android SDK `36.1.0`); optimasi `android/gradle.properties` (`-Xmx1536m`, `workers.max=2`, `kotlin.incremental=false`); build `app-debug.apk` pertama berhasil (`build/app/outputs/flutter-apk/app-debug.apk`).
- **2026-12-10 (Update 5):** Penyelarasan penuh `docs/api-contract.md` (`v2`) dan `simrt_mobile/` terhadap commit `c3ee24e` (personalisasi `borrower_nip`/`actor_nip`/`recipient_nip`, auto-konfirmasi `"Terjadwal"`, penghapusan kode mati *Reschedule*, + 10 dummy ruangan Lantai 1–2 di Mode Demo); `flutter analyze` (`No issues found!`) dan `flutter test` (`2/2 All tests passed!`).
- **2026-12-11 (Update 6):** Penyelarasan penuh tampilan & form mobile dengan Web SIMRT terbaru (tema Biru Royal `#1859C9`–`#123C83`, Hero Card + tombol cepat, kartu *Sedang Berlangsung* & *Jadwal Terdekat*, form Filter Ruangan & Ajukan berbasis **Sesi 1 jam `07:00 - 16:00`**, *Pengajuan Saya* khusus peminjaman aktif dengan `Riwayat Status` & `Batalkan`, pembersihan Mode Demo sementara, tombol *Tes Koneksi (`/api/health`)*, & konfirmasi Logout); `flutter analyze` (`No issues found!`) dan `flutter test` (`3/3 All tests passed!`).
