# 01: Config & Penyimpanan

**What to build:** Pengguna dapat mengisi port dan password di halaman MyServer, lalu keluar dan masuk kembali ke halaman tersebut — nilai port dan password yang diisi sebelumnya sudah terisi kembali secara otomatis. Nilai default port adalah 8080 dan password kosong saat pertama kali buka. Perubahan tersimpan ke penyimpanan lokal perangkat tanpa interaksi tambahan dari pengguna.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] `MyServerConfig` memiliki tiga field: `isEnabled` (bool, default false), `port` (int, default 8080), `password` (String, default kosong)
- [x] `copyWith` menghasilkan instance baru dengan field yang di-pass berubah, field lain tetap sama
- [x] `loadConfig()` membaca nilai dari SharedPreferences; jika belum ada, menggunakan nilai default
- [x] `saveConfig(config)` menyimpan semua tiga field ke SharedPreferences dan memanggil `notifyListeners()`
- [x] Key yang digunakan: `myserver_port` (int), `myserver_password` (String), `myserver_enabled` (bool)
- [x] `myserver_enabled` tersimpan tetapi tidak menyebabkan auto-start server saat aplikasi dibuka kembali
- [x] Setelah `saveConfig` dipanggil, `loadConfig` berikutnya mengembalikan nilai yang sama persis
