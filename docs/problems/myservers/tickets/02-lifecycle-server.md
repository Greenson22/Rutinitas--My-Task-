# 02: Lifecycle Server — Start, Stop & Validasi

**What to build:** Pengguna mengisi port dan password lalu menekan "Aktifkan Server". Jika password kosong, tombol tidak memulai server dan menampilkan pesan error jelas. Jika port sudah dipakai proses lain, server gagal start dan error ditampilkan. Jika berhasil, `isRunning` menjadi `true` dan `serverUrl` terisi. Saat pengguna menekan "Matikan Server", koneksi yang ada ditutup paksa dan `isRunning` menjadi `false`. Server tidak pernah berjalan otomatis saat aplikasi dibuka.

**Blocked by:** 01 — Config & Penyimpanan

**Status:** ready-for-agent

- [x] `startServer()` mengembalikan `false` dan mengisi `lastError` ketika password kosong (`.trim()`)
- [x] `startServer()` mengembalikan `false` dan mengisi `lastError` ketika port sudah dipakai (exception dari `shelf_io.serve`)
- [x] `startServer()` mengembalikan `true`, mengisi `localIp`, dan `isRunning == true` ketika config valid
- [x] `startServer()` dipanggil dua kali berturut-turut tanpa `stopServer()` di antara: mengembalikan `true` tanpa membuka server kedua
- [x] `stopServer()` menutup `HttpServer` dengan `force: true` dan mengatur `isRunning` ke `false`
- [x] `serverUrl` mengembalikan `'http://<localIp>:<port>'` ketika `isRunning == true`, dan string kosong ketika `false`
- [x] `notifyListeners()` dipanggil setelah setiap perubahan state (`startServer`, `stopServer`)
- [x] Server tidak aktif (`isRunning == false`) saat service pertama kali diinisialisasi, terlepas dari nilai `myserver_enabled` di SharedPreferences
