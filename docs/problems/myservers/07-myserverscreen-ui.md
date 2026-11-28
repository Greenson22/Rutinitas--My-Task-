# 07: MyServerScreen — State & UI

**What to build:** Pengguna membuka halaman MyServerScreen dan melihat form untuk mengisi port dan password, serta tombol "Aktifkan Server". Ketika server diaktifkan, form terkunci, tombol berubah menjadi "Matikan Server" (merah), badge "Berjalan" (hijau) muncul di AppBar, dan kartu URL akses muncul. Jika terjadi error (password kosong, port invalid, port dipakai), SnackBar atau kartu error menampilkan pesan yang jelas. Halaman juga memuat panduan penggunaan 5 langkah dan peringatan keamanan termasuk peringatan khusus Android.

**Blocked by:** 02 — Lifecycle Server

**Status:** ready-for-agent

- [ ] Dalam state Idle: form port dan password bisa diedit, tombol "Aktifkan Server" berwarna hijau
- [ ] Dalam state Running: form port dan password tidak bisa diedit (disabled), tombol berubah menjadi "Matikan Server" berwarna merah
- [ ] Badge status di AppBar menampilkan "Berjalan" (hijau) ketika `isRunning == true` dan "Mati" (abu) ketika `false`
- [ ] Kartu URL akses (berisi URL lengkap dengan password) hanya tampil ketika `isRunning == true`
- [ ] Tombol "Salin URL" di kartu URL menyalin URL lengkap ke clipboard dan menampilkan SnackBar konfirmasi
- [ ] IP lokal perangkat ditampilkan di bawah URL
- [ ] Jika password dikosongkan lalu tombol Aktifkan ditekan: SnackBar error muncul, server tidak dijalankan
- [ ] Jika port diisi bukan angka atau di luar rentang 1024–65535: SnackBar error muncul, server tidak dijalankan
- [ ] Jika `MyServerService.lastError` tidak null setelah startServer gagal: kartu error merah tampil dengan pesan dari `lastError`
- [ ] Loading indicator muncul selama proses start/stop berlangsung; tombol tidak bisa ditekan dua kali
- [ ] Bagian panduan menampilkan minimal 5 langkah penggunaan
- [ ] Bagian peringatan keamanan tampil dengan peringatan jaringan publik
- [ ] Di platform Android, peringatan tambahan tentang background process tampil
- [ ] Halaman scroll dengan benar di layar kecil tanpa overflow
