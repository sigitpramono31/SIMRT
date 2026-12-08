# User Flow & Wireframe Mobile — SIMRT (`simrt_mobile`)

Dokumen pendukung **CPMK-TIO5023-3** (Pengguna, Kebutuhan Fungsional, User Flow, & Wireframe).

---

## 1. Profil Pengguna & Kebutuhan Fungsional

| Peran | Tujuan Utama di Mobile | Kebutuhan Fungsional Inti |
| :--- | :--- | :--- |
| **Staf Peminjam (`PEMINJAM`)** | Memeriksa ketersediaan ruangan secara cepat dan mengajukan peminjaman dari HP. | Login, atur URL server, lihat ringkasan jadwal aktif, cari & filter ruangan, ajukan peminjaman (validasi jam/bentrok), lihat status & riwayat pengajuan, reschedule/batalkan pengajuan, baca notifikasi. |
| **Admin (`ADMIN`)** | Memproses persetujuan peminjaman dan mengelola status maintenance ruangan saat mobile. | Login, lihat ringkasan antrean & jadwal hari ini, setujui pengajuan (otomatis tolak bentrok) atau tolak, aktifkan/nonaktifkan mode maintenance ruangan beserta alasan, baca notifikasi. |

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
    PHome --> PMy["Tab 4: Pengajuan Saya (Reschedule / Batal / Riwayat)"]

    Role -->|ADMIN| AHome["Shell Admin (Bottom Navigation)"]
    AHome --> ADash["Tab 1: Dashboard Admin (Ringkasan & Antrean)"]
    AHome --> AAppr["Tab 2: Persetujuan (Setujui / Tolak)"]
    AHome --> ARoom["Tab 3: Ruangan & Mode Maintenance"]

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
| [Menunggu: 1]   [Ruang Siap: 3]   |
|                                   |
| -- Jadwal Terdekat --             |
| | Rapat Evaluasi                | |
| | Ruang OK · 10 Des 09:00-11:00 | |
| | [MENUNGGU]                    | |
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
| | Rapat Evaluasi     [MENUNGGU] | |
| | Ruangan OK · 10 Des 09-11 WIB | |
| | [Riwayat] [Reschedule] [Batal]| |
| +-------------------------------+ |
+-----------------------------------+
```

### D. Persetujuan Admin (`screens/admin/` — Anggota 1)
```text
+-----------------------------------+
| Persetujuan             [Bell][Out]|
+-----------------------------------+
| Antrean Menunggu (2)              |
| +-------------------------------+ |
| | Rapat Evaluasi                | |
| | Staf Peminjam · Ruangan OK    | |
| | 10 Des 2026 · 09:00-11:00     | |
| | Ket: Koordinasi bulanan unit  | |
| | [  Setujui  ]   [   Tolak   ] | |
| +-------------------------------+ |
+-----------------------------------+
| [Dashboard] [Setujui] [Ruangan]   |
+-----------------------------------+
```
