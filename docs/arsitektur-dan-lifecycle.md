# Arsitektur Sistem, Komponen Android, & Siklus Hidup — SIMRT Mobile

Dokumen bukti teknis untuk **CPMK-TIO5023-1 (BAB II & III)** dan **CPMK-TIO5023-2 (BAB III)**: komponen Android, siklus hidup yang relevan, alur aplikasi & data, alasan pemilihan arsitektur, serta rujukan langsung ke kode sumber nyata.

---

## 1. Arsitektur Client–Server Multiplatform

Aplikasi **SIMRT** menerapkan arsitektur **3-tier Client–Server** yang memisahkan lapisan presentasi mobile (`simrt_mobile` — Flutter), layanan bisnis & API (`SIMRT` — Java Servlet / Apache Tomcat 9), dan penyimpanan data relasional (`MySQL db_simrt`).

```mermaid
flowchart LR
    subgraph Client["Client Multiplatform (Flutter)"]
        UI["UI Screens (Login, Peminjam, Admin)"]
        ST["AppState (ChangeNotifier + SharedPreferences)"]
        API["ApiService (HTTP JSON + Timeout)"]
        LC["Android Lifecycle (MainActivity + WidgetsBindingObserver)"]
        UI <--> ST
        ST <--> API
        LC --> ST
    end

    subgraph Server["Backend Java (Apache Tomcat 9)"]
        CORS["CorsFilter (/api/*)"]
        REST["REST API Servlets (/SIMRT/api/*)"]
        ZK["Web App ZKoss (*.zul)"]
        STORE["SimrtRoomStore.java (Logika Bisnis & Validasi)"]
        CORS --> REST
        REST --> STORE
        ZK --> STORE
    end

    subgraph DB["Basis Data"]
        MYSQL[("MySQL: db_simrt")]
    end

    API <-->|"HTTP / JSON"| CORS
    STORE <-->|"JDBC (DatabaseHelper.java)"| MYSQL
```

### Alasan Pemilihan Arsitektur
1. **Satu sumber kebenaran (*Single Source of Truth*):** Aplikasi mobile dan web SIMRT dirancang berbagi satu class logika bisnis ([`SimrtRoomStore.java`](../src/main/java/com/rs/simrt/service/SimrtRoomStore.java)) dan satu database `db_simrt`, sehingga pemeriksaan bentrok, konfirmasi otomatis, serta status maintenance ruangan berasal dari server yang sama.
2. **Strategi Multiplatform (Flutter):** Satu basis kode Dart di `simrt_mobile/` dapat di-build menjadi **APK Android** sekaligus **Web** tanpa duplikasi kode UI.
3. **Pemisahan Tanggung Jawab (Modular Layered Architecture):**
   - `core/` — konfigurasi URL server, tema, dan helper format tanggal/jam 24 jam.
   - `models/` — representasi entitas JSON (`UserModel`, `RoomModel`, `BookingModel`, `BuildingModel`, `BookingHistoryModel`, `NotificationModel`).
   - `services/` — komunikasi HTTP, parsing envelope JSON, dan penanganan timeout/error jaringan (`ApiService`).
   - `state/` — pengelolaan sesi lokal (`SharedPreferences`), state aplikasi, dan sinkronisasi data (`AppState`).
   - `screens/peminjam/` & `screens/admin/` — pemisahan modul layar per peran agar 2 anggota tim dapat bekerja paralel tanpa konflik Git.

---

## 2. Komponen Android yang Digunakan

Meskipun antarmuka dibangun menggunakan Flutter, aplikasi tetap berjalan di atas komponen native Android berikut:

| Komponen Android | Lokasi Kode | Peran di SIMRT Mobile |
| :--- | :--- | :--- |
| **`MainActivity` (`FlutterActivity`)** | [`MainActivity.kt`](../simrt_mobile/android/app/src/main/kotlin/com/rs/simrt/simrt_mobile/MainActivity.kt) (baris 1–5) | Titik masuk utama (`ACTION_MAIN` / `LAUNCHER`) yang menjadi host Android bagi Flutter Engine dan meneruskan event sistem (lifecycle, tombol Back, rotasi layar). |
| **Manifest & Permission** | [`AndroidManifest.xml`](../simrt_mobile/android/app/src/main/AndroidManifest.xml) (baris 2–7) | Mendeklarasikan izin `android.permission.INTERNET` untuk request REST API, `android:usesCleartextTraffic="true"` agar Android 9+ mengizinkan koneksi HTTP ke Tomcat 9 lokal, dan `launchMode="singleTop"`. |
| **Penyimpanan Lokal Android (`SharedPreferences`)** | [`app_state.dart`](../simrt_mobile/lib/state/app_state.dart) (baris 69–101, 111–135) | Menyimpan alamat Base URL server (`simrt_server_url`) dan sesi pengguna (`simrt_user_json`) secara persisten di perangkat Android sehingga tidak hilang saat aplikasi ditutup. |
| **Navigasi Tombol Back Android (`PopScope`)** | [`peminjam_shell.dart`](../simrt_mobile/lib/screens/peminjam/peminjam_shell.dart) (baris 49–55) | Mencegah aplikasi langsung keluar ketika pengguna menekan tombol Back Android pada tab selain Dashboard; pengguna diarahkan kembali ke tab Dashboard terlebih dahulu. |

---

## 3. Siklus Hidup Android & Implementasinya

Pada Android, `MainActivity` berpindah status siklus hidup (`onCreate` → `onStart` → `onResume` → `onPause` → `onStop` → `onDestroy`). Flutter meneruskan transisi tersebut ke `WidgetsBindingObserver.didChangeAppLifecycleState(AppLifecycleState)`.

```mermaid
stateDiagram-v2
    [*] --> Init: "onCreate / initState() -> bootstrap() baca SharedPreferences"
    Init --> Resumed: "onResume / AppLifecycleState.resumed"
    Resumed --> Inactive: "onPause (dialog sistem / pindah app)"
    Inactive --> Paused: "onStop (aplikasi di background)"
    Paused --> Resumed: "Kembali ke foreground -> refreshAllData(silent: true)"
    Paused --> Detached: "onDestroy / dispose() -> lepas observer"
    Detached --> [*]
```

### Pemetaan Siklus Hidup ke Kode Nyata

| Fase Siklus Hidup | Implementasi Kode | Dampak Fungsional bagi Pengguna |
| :--- | :--- | :--- |
| **Inisialisasi (`initState`)** | [`main.dart`](../simrt_mobile/lib/main.dart) baris 27–31 | Mendaftarkan observer `WidgetsBinding.instance.addObserver(this)` dan memanggil `_appState.bootstrap()` untuk memulihkan URL server & sesi login. |
| **Kembali Aktif (`resumed`)** | [`main.dart`](../simrt_mobile/lib/main.dart) baris 34–37 & [`app_state.dart`](../simrt_mobile/lib/state/app_state.dart) baris 139–146 | Saat pengguna kembali membuka aplikasi dari background, sistem otomatis memanggil `refreshAllData(silent: true)` agar jadwal terkonfirmasi, status ruangan, dan notifikasi diperbarui tanpa perlu logout. |
| **Tidak Aktif / Background (`inactive`, `paused`)** | [`app_state.dart`](../simrt_mobile/lib/state/app_state.dart) baris 139–146 | Mencatat status siklus hidup terakhir (`lastLifecycleEvent`) tanpa menghapus sesi lokal dan tanpa memicu request jaringan yang boros baterai. |
| **Pembersihan (`dispose`)** | [`main.dart`](../simrt_mobile/lib/main.dart) baris 40–44 | Melepas `WidgetsBindingObserver` dan memanggil `_appState.dispose()` untuk mencegah kebocoran memori (*memory leak*). |

---

## 4. Alur Data End-to-End (Contoh: Pengajuan Peminjaman)

```mermaid
sequenceDiagram
    participant U as "Peminjam (Android)"
    participant F as "PeminjamBookingFormTab"
    participant S as "AppState & ApiService"
    participant B as "Tomcat 9 REST API (/api/bookings)"
    participant D as "MySQL (db_simrt)"

    U->>F: "Pilih ruangan, tanggal, jam, judul, keterangan"
    F->>F: "Validasi client (jam selesai > mulai, bukan waktu lampau)"
    F->>S: "submitBooking(...)"
    S->>B: "POST /SIMRT/api/bookings (JSON)"
    B->>D: "Cek maintenance & bentrok -> INSERT booking terkonfirmasi + booking_status_history + notifications"
    D-->>B: "Commit berhasil"
    B-->>S: "HTTP 201 { success: true, data: Booking }"
    S->>B: "refreshAllData(silent: true)"
    S-->>F: "SnackBar sukses & pindah otomatis ke tab Pengajuan Saya"
```

---

## 5. Penanganan Kesalahan & Kondisi Offline

Untuk menjaga stabilitas pada perangkat bergerak yang rentan berpindah jaringan:
- **Timeout eksplisit (10 detik):** Dikonfigurasi pada [`api_service.dart`](../simrt_mobile/lib/services/api_service.dart) baris 24 dan ditangani oleh `TimeoutException` (baris 61–64).
- **Deteksi server tidak terjangkau:** Pesan ramah pengguna ditampilkan beserta alamat Base URL aktif ([`api_service.dart`](../simrt_mobile/lib/services/api_service.dart) baris 65–68) serta banner *Coba Lagi* pada [`peminjam_dashboard_tab.dart`](../simrt_mobile/lib/screens/peminjam/peminjam_dashboard_tab.dart) baris 75–102.
- **Konfigurasi Server Fleksibel:** Pengguna dapat mengubah IP server Tomcat langsung dari layar Login ([`login_screen.dart`](../simrt_mobile/lib/screens/login_screen.dart) baris 39–76) tanpa harus build ulang APK.
