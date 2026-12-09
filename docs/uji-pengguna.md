# Panduan Uji Pengguna, Skenario Uji Fungsi, & Log Revisi — SIMRT Mobile

Dokumen bukti untuk **CPMK-TIO5023-3** (*perubahan berdasarkan analisis atau uji pengguna: temuan → revisi → hasil*) dan **CPMK-TIO5023-4** (*skenario dan hasil uji fungsi*).

> **Cara pakai:** Jalankan pengujian setelah REST API (`/api/*`) aktif dan APK ter-install di Emulator/HP Android. Isi kolom **Status** dan **Catatan/Bukti** serta lengkapi tabel **Temuan → Revisi → Hasil** pada Bagian 3.

---

## 1. Skenario & Tabel Uji Fungsi (`CPMK-4`)

| Kode | Modul | Skenario Uji | Input / Langkah | Hasil yang Diharapkan | Status | Catatan / Bukti |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **UF-01** | Konfigurasi Server | Ubah alamat server lokal | Klik *Atur Alamat Server* → isi `http://<IP>:8080/SIMRT/api` → Simpan | URL tersimpan di `SharedPreferences` & tetap ada saat aplikasi dibuka ulang | `[ ] Lulus` | |
| **UF-02** | Autentikasi | Login gagal (password salah) | Username `peminjam`, password `salah` → klik *Masuk* | Muncul pesan error merah tanpa crash | `[ ] Lulus` | |
| **UF-03** | Autentikasi | Login berhasil sebagai Peminjam | Username `peminjam`, password `123456` | Masuk ke `PeminjamShell` (Dashboard Peminjam) | `[ ] Lulus` | |
| **UF-04** | Ruangan | Filter ruangan berdasarkan gedung & kapasitas | Tab Ruangan → pilih tanggal, jam `09:00–11:00`, gedung, kapasitas `≥ 20 org` → Terapkan | Daftar ruangan terfilter sesuai kriteria; validasi aktif jika jam selesai ≤ jam mulai | `[ ] Lulus` | |
| **UF-05** | Pengajuan | Validasi form kosong / jam salah | Tab Ajukan → langsung klik *Kirim Pengajuan* | Muncul pesan validasi `Nama kegiatan wajib diisi.` tanpa mengirim request | `[ ] Lulus` | *(Terverifikasi juga via `flutter test`)* |
| **UF-06** | Pengajuan | Ajukan peminjaman baru (sinkron ke Web) | Isi ruangan, tanggal besok, jam `10:00–12:00`, judul & keterangan → Kirim | Pengajuan tersimpan (`MENUNGGU`), tampil di *Pengajuan Saya* & langsung muncul di Web Admin SIMRT | `[ ] Lulus` | |
| **UF-07** | Pengajuan Saya | Ubah jadwal (*Reschedule*) | Klik *Reschedule* pada pengajuan aktif → ubah jam → Simpan | Jadwal berubah dan status kembali `MENUNGGU` | `[ ] Lulus` | |
| **UF-08** | Pengajuan Saya | Lihat Riwayat Status | Klik *Riwayat* pada kartu pengajuan | Bottom sheet menampilkan daftar kronologi perubahan status dari `booking_status_history` | `[ ] Lulus` | |
| **UF-09** | Pengajuan Saya | Batalkan pengajuan | Klik *Batalkan* → konfirmasi *Ya, Batalkan* | Status berubah menjadi `DIBATALKAN` dan tercatat di riwayat | `[ ] Lulus` | |
| **UF-10** | Admin & Sinkronisasi | Persetujuan Admin (kompetisi bentrok) | Login `admin` → setujui 1 dari 2 pengajuan bentrok | 1 pengajuan menjadi `DISETUJUI`, pengajuan bentrok otomatis `DITOLAK`, notifikasi masuk ke Peminjam | `[ ] Lulus` | |
| **UF-11** | Android Lifecycle | Auto-refresh saat kembali dari background | Tekan tombol Home Android lalu buka kembali aplikasi SIMRT | `lastLifecycleEvent` berubah ke `resumed` dan data otomatis diperbarui | `[ ] Lulus` | |
| **UF-12** | Ketahanan Jaringan | Penanganan server mati / offline | Matikan Tomcat 9 → lakukan *pull-to-refresh* | Muncul banner error ramah pengguna & tombol *Coba Lagi* (aplikasi tidak crash) | `[ ] Lulus` | |

---

## 2. Protokol Uji Pengguna / Usability Testing (`CPMK-3`)

Lakukan uji langsung ke **3–5 responden** (teman/calon pengguna) menggunakan APK pada HP Android dengan 4 tugas nyata berikut:

1. **Tugas 1:** Masuk ke aplikasi sebagai Staf Peminjam dan cari ruangan kosong berkapasitas minimal 20 orang untuk besok pagi.
2. **Tugas 2:** Ajukan peminjaman ruangan tersebut dengan mengisi judul dan keterangan kegiatan.
3. **Tugas 3:** Cek status pengajuan di menu *Pengajuan Saya*, buka *Riwayat Status*, lalu coba ubah jadwal (*Reschedule*).
4. **Tugas 4:** Buka pusat notifikasi dan tandai notifikasi sudah dibaca.

### Rekap Responden

| No | Inisial Responden | Perangkat Android | Tugas 1–4 Selesai? | Kendala / Masukan Utama |
| :--- | :--- | :--- | :--- | :--- |
| 1 | *(isi saat uji)* | | | |
| 2 | *(isi saat uji)* | | | |
| 3 | *(isi saat uji)* | | | |

---

## 3. Matriks Temuan → Revisi → Hasil (`CPMK-3`)

Gunakan tabel ini di **BAB IV** untuk menghubungkan setiap temuan uji pengguna dengan revisi kode (commit `fix:`) dan hasil sesudah perbaikan (lengkapi screenshot sebelum & sesudah):

| ID | Temuan Uji Pengguna / Analisis | Akar Masalah | Revisi yang Dilakukan (Rujukan File & Commit) | Hasil Setelah Revisi |
| :--- | :--- | :--- | :--- | :--- |
| **REV-01** | *(Contoh: Pengguna bingung saat menekan tombol Back Android dari tab Ajukan karena aplikasi langsung keluar)* | *Belum ada pencegahan exit langsung pada navigasi bottom bar* | *Menambahkan `PopScope` di `peminjam_shell.dart` agar tombol Back kembali ke tab Dashboard lebih dulu (`commit c6c383e`)* | *Navigasi lebih natural sesuai kebiasaan pengguna Android; tidak sengaja keluar aplikasi* |
| **REV-02** | *(Isi dari hasil uji responden di Fase 4)* | | | |
| **REV-03** | *(Isi dari hasil uji responden di Fase 4)* | | | |
