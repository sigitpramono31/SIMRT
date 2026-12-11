# User Flow & Wireframe Mobile — SIMRT (`simrt_mobile`)

Dokumen pendukung **CPMK-TIO5023-3** (Pengguna, Kebutuhan Fungsional, User Flow, & Wireframe).

---

## 1. Profil Pengguna & Kebutuhan Fungsional

| Peran | Tujuan Utama di Mobile | Kebutuhan Fungsional Inti |
| :--- | :--- | :--- |
| **Staf Peminjam (`PEMINJAM`)** | Memeriksa ketersediaan ruangan secara cepat dan mengajukan peminjaman dari HP. | Login, atur URL server, lihat ringkasan jadwal aktif, cari & filter ruangan, ajukan peminjaman (otomatis terjadwal jika valid dan tidak bentrok), lihat status & riwayat, batalkan jadwal, baca notifikasi. Perubahan jadwal tidak tersedia. |
| **Admin (`ADMIN`)** | Memantau peminjaman terjadwal dan status ruangan dari mobile. | Login, lihat ringkasan jadwal terkonfirmasi, daftar jadwal aktif, status ruangan, dan notifikasi. Persetujuan manual dan perubahan maintenance belum tersedia di mobile. |

---

## 2. Alur Pengguna (User Flow)

```mermaid
flowchart TD
    Start["Buka Aplikasi SIMRT Mobile"] --> Config["Cek Sesi & URL Server (SharedPreferences)"]
    Config -->|Belum Login| Login["Layar Login (NIP/Username + Password + Atur Server)"]
    Login -->|Validasi API| Role{"Peran Pengguna?"}
    Config -->|Sudah Login| Role

    Role -->|PEMINJAM| PHome["Shell Peminjam (Bottom Navigation)"]
    PHome --> PDash["Tab 1: Dashboard Peminjam (Jadwal Aktif & Ruangan Tersedia)"]
    PHome --> PRoom["Tab 2: Daftar & Filter Ruangan"]
    PHome --> PBook["Tab 3: Ajukan Peminjaman"]
    PHome --> PMy["Tab 4: Pengajuan Saya (Status / Batal / Riwayat)"]

    Role -->|ADMIN| AHome["Shell Admin (Bottom Navigation)"]
    AHome --> ADash["Tab 1: Dashboard Admin (Ringkasan Jadwal)"]
    AHome --> ASchedule["Tab 2: Jadwal terkonfirmasi / berlangsung"]
    AHome --> ARoom["Tab 3: Status ruangan (pemantauan saja)"]

    PHome --> Notif["Pusat Notifikasi (AppBar)"]
    AHome --> Notif
```

---

## 3. Wireframe Ringkas Layar Utama

### A. Layar Login (`login_screen.dart`)
```text
+-----------------------------------+
|              [ S ]                |
|             SIMRT                 |
|    Sistem Peminjaman Ruangan      |
|                                   |
|  [ NIP / Username               ] |
|  [ Password                 (o) ] |
|                                   |
|  [          MASUK               ] |
|                                   |
|  Server: http://10.0.2.2:8080/... |
|  [ Atur Alamat Server ]           |
+-----------------------------------+
```

### B. Dashboard & Daftar Ruangan Peminjam
```text
+-----------------------------------+
| Dashboard               [Bell][Out]|
+-----------------------------------+
| Selamat datang, Staf Peminjam     |
| [Jadwal: 1]     [Ruang Siap: 3]   |
|                                   |
| -- Jadwal Terdekat --             |
| | Rapat Evaluasi                | |
| | Ruang OK · 10 Des 09:00-11:00 | |
| | [TERJADWAL]                   | |
|                                   |
| -- Ruangan Tersedia Sekarang --   |
| | Ruang OK · Siti Bariyah · 10  | |
| | [Tersedia]           [Ajukan] | |
+-----------------------------------+
| [Home] [Ruang] [Ajukan] [Saya]    |
+-----------------------------------+
```

### C. Pengajuan Saya & Riwayat Status
```text
+-----------------------------------+
| Pengajuan Saya          [Bell][Out]|
+-----------------------------------+
| [ Semua ] [ Aktif ] [ Selesai ]   |
|                                   |
| +-------------------------------+ |
| | Rapat Evaluasi     [TERJADWAL]| |
| | Ruangan OK · 10 Des 09-11 WIB | |
| | [Riwayat]          [Batal]    | |
| +-------------------------------+ |
+-----------------------------------+
```

### D. Pemantauan Jadwal Admin (`screens/admin/`)
```text
+-----------------------------------+
| Jadwal               [Bell][Keluar]|
+-----------------------------------+
| Jadwal terkonfirmasi               |
| +-------------------------------+ |
| | Rapat Evaluasi                | |
| | Staf Peminjam · Ruangan OK    | |
| | 10 Des 2026 · 09:00-11:00     | |
| | Status: Terjadwal             | |
| +-------------------------------+ |
+-----------------------------------+
| [Dashboard] [Jadwal] [Ruangan]    |
+-----------------------------------+
```

Tab Status Ruangan menampilkan status yang diterima dari server sebagai informasi saja. Perubahan status maintenance belum tersedia pada aplikasi mobile.
