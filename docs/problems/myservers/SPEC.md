# SPEC: MyServer — Akses MyDocuments via HTTP Lokal

**Dibuat dari:** PRD MyServer v1.1 + implementasi aktual (commit `26d88e3`, `df503ee`)  
**Tanggal:** 2026-11-29  
**Status:** Ready for Agent  
**Label:** `ready-for-agent`

---

## Problem Statement

Pengguna Rutinitasku menyimpan dokumen-dokumen penting di handphone mereka melalui fitur **My Documents**, namun tidak dapat mengakses dokumen tersebut dari perangkat lain (PC, laptop, tablet) secara cepat dan langsung. Solusi yang ada — transfer file manual, cloud storage pihak ketiga, atau Bluetooth — memerlukan langkah ekstra, akun internet, atau perangkat lunak tambahan.

Pengguna membutuhkan cara yang **sederhana, cepat, dan sepenuhnya lokal** untuk membuka dokumen-dokumen mereka dari perangkat manapun di jaringan yang sama, cukup dengan browser standar, tanpa instalasi apapun di sisi klien.

---

## Solution

MyServer adalah sebuah server HTTP yang tertanam di dalam aplikasi Rutinitasku. Ketika diaktifkan oleh pengguna, server ini berjalan di background dan meng-expose konten **My Documents** (grup, folder, item) secara **read-only** melalui dua antarmuka:

1. **Web UI HTML** — dapat dibuka langsung dari browser standar, mendukung navigasi hierarkis grup → folder → dokumen dengan breadcrumb.
2. **REST API JSON** — dapat dikonsumsi oleh aplikasi lain atau skrip otomasi.

Akses dilindungi oleh **password** yang dikonfigurasi pengguna dan wajib disertakan di setiap permintaan. Server hanya aktif selama aplikasi terbuka dan harus diaktifkan secara manual setiap sesi — tidak ada auto-start.

---

## User Stories

### Konfigurasi & Kontrol

1. Sebagai pengguna, saya ingin mengakses halaman pengaturan MyServer dari menu Pengaturan aplikasi, sehingga saya bisa menemukan dan mengelola fitur ini dengan mudah.
2. Sebagai pengguna, saya ingin mengatur nomor port server (antara 1024–65535), sehingga saya bisa menghindari konflik dengan aplikasi lain.
3. Sebagai pengguna, saya ingin menetapkan password akses untuk server, sehingga dokumen saya tidak dapat diakses oleh siapapun tanpa izin.
4. Sebagai pengguna, saya ingin nilai port dan password tersimpan otomatis, sehingga saya tidak perlu mengisinya ulang setiap kali membuka halaman MyServer.
5. Sebagai pengguna, saya ingin mengaktifkan server dengan satu tombol, sehingga prosesnya sederhana dan tidak membingungkan.
6. Sebagai pengguna, saya ingin menerima pesan error yang jelas jika password kosong saat mencoba mengaktifkan server, sehingga saya tahu apa yang perlu diperbaiki.
7. Sebagai pengguna, saya ingin menerima pesan error yang jelas jika port yang saya pilih sudah dipakai proses lain, sehingga saya bisa langsung mengganti port.
8. Sebagai pengguna, saya ingin mematikan server kapan saja dengan satu tombol, sehingga saya dapat menghentikan akses ketika sudah tidak diperlukan.
9. Sebagai pengguna, saya ingin form konfigurasi (port dan password) dikunci otomatis saat server sedang berjalan, sehingga saya tidak secara tidak sengaja mengubah konfigurasi yang aktif.

### Status & URL

10. Sebagai pengguna, saya ingin melihat status server secara real-time (Berjalan / Mati) di halaman MyServer, sehingga saya tahu apakah server sedang aktif.
11. Sebagai pengguna, saya ingin melihat badge status berwarna di AppBar halaman MyServer (hijau = berjalan, abu = mati), sehingga status langsung terlihat tanpa perlu gulir.
12. Sebagai pengguna, saya ingin melihat URL akses lengkap (termasuk IP lokal, port, dan password) ketika server sedang berjalan, sehingga saya bisa langsung menyalinnya.
13. Sebagai pengguna, saya ingin tombol "Salin URL" yang langsung menyalin URL lengkap ke clipboard, sehingga saya tidak perlu mengetik ulang.
14. Sebagai pengguna, saya ingin melihat IP lokal perangkat saya di halaman MyServer, sehingga saya bisa memastikan IP yang digunakan sudah benar.

### Akses Browser (Web UI)

15. Sebagai pengguna dari perangkat lain, saya ingin membuka URL server di browser dan melihat daftar grup dokumen, sehingga saya bisa mulai menjelajahi dokumen.
16. Sebagai pengguna dari perangkat lain, saya ingin mengklik nama grup untuk melihat folder dan dokumen di dalamnya, sehingga saya bisa menavigasi hierarki My Documents.
17. Sebagai pengguna dari perangkat lain, saya ingin mengklik folder untuk melihat sub-folder dan isinya, sehingga saya bisa menjelajahi struktur folder yang bersarang.
18. Sebagai pengguna dari perangkat lain, saya ingin mengklik judul dokumen untuk membaca isinya secara penuh, sehingga saya dapat membaca catatan dari perangkat lain.
19. Sebagai pengguna dari perangkat lain, saya ingin melihat breadcrumb navigasi di setiap halaman browser, sehingga saya tahu posisi saya dalam hierarki dan bisa kembali ke atas.
20. Sebagai pengguna dari perangkat lain, saya ingin Web UI dapat diakses di browser mobile maupun desktop tanpa tampilan yang rusak (responsif), sehingga pengalaman baca tetap nyaman di semua perangkat.
21. Sebagai pengguna dari perangkat lain, saya ingin konten dokumen ditampilkan dengan format yang terjaga (line break, spasi), sehingga dokumen terstruktur tetap terbaca dengan benar.
22. Sebagai pengguna dari perangkat lain, saya ingin melihat tanggal terakhir diubah di setiap item dokumen, sehingga saya bisa mengetahui versi terbaru.
23. Sebagai pengguna dari perangkat lain, saya ingin melihat pesan "Grup ini masih kosong" atau "Folder ini masih kosong" ketika tidak ada konten, sehingga saya tahu kondisinya bukan error.

### Akses API (Developer / Aplikasi Lain)

24. Sebagai developer, saya ingin memanggil `GET /api/groups` dengan password yang benar dan mendapatkan respons JSON daftar grup, sehingga saya bisa mengintegrasikan data Rutinitasku ke aplikasi lain.
25. Sebagai developer, saya ingin memanggil `GET /api/groups/:id` dan mendapatkan detail grup beserta daftar folder dan item, sehingga saya bisa memetakan struktur My Documents secara programatik.
26. Sebagai developer, saya ingin memanggil `GET /api/groups/:id/folders/:fid` dan mendapatkan sub-folder dan item dalam folder tersebut, sehingga saya bisa menelusuri hierarki folder.
27. Sebagai developer, saya ingin memanggil `GET /api/groups/:id/items/:iid` dan mendapatkan konten teks penuh dokumen, sehingga saya bisa membaca isi dokumen secara programatik.
28. Sebagai developer, saya ingin bisa mengautentikasi via `Authorization: Bearer <password>` di header (alternatif dari query param), sehingga password tidak terekspos di URL log.
29. Sebagai developer, saya ingin mendapatkan respons `401 Unauthorized` dengan pesan JSON yang jelas ketika password salah, sehingga saya bisa menangani kasus error dengan tepat.
30. Sebagai developer, saya ingin mendapatkan respons `404 Not Found` ketika groupId atau itemId tidak ada, sehingga saya bisa membedakan antara "tidak ditemukan" dan "tidak terotorisasi".
31. Sebagai developer, saya ingin respons API menyertakan header CORS (`Access-Control-Allow-Origin: *`), sehingga saya bisa mengonsumsi API dari aplikasi web di browser.

### Keamanan

32. Sebagai pengguna, saya ingin setiap request ke server yang tidak menyertakan password yang benar langsung ditolak dengan `401`, sehingga dokumen saya tidak dapat diakses oleh pihak tidak berwenang.
33. Sebagai pengguna, saya ingin tidak bisa mengaktifkan server tanpa mengisi password terlebih dahulu, sehingga tidak ada celah akses tanpa autentikasi.
34. Sebagai pengguna, saya ingin melihat peringatan keamanan yang jelas di layar MyServer tentang risiko penggunaan di jaringan publik, sehingga saya bisa membuat keputusan yang sadar.
35. Sebagai pengguna Android, saya ingin melihat peringatan khusus bahwa server bisa mati jika aplikasi di-background terlalu lama, sehingga saya bisa mengambil tindakan pencegahan.
36. Sebagai pengguna, saya ingin server otomatis berhenti ketika aplikasi ditutup sepenuhnya, sehingga akses tidak tersisa setelah saya selesai menggunakan aplikasi.

### Panduan & UX

37. Sebagai pengguna baru, saya ingin melihat panduan penggunaan 5 langkah langsung di halaman MyServer, sehingga saya bisa memahami cara kerja fitur tanpa membaca dokumentasi eksternal.
38. Sebagai pengguna, saya ingin tahu bahwa akses bersifat read-only dari informasi yang tertera di UI, sehingga saya merasa aman bahwa data saya tidak akan dimodifikasi dari luar.
39. Sebagai pengguna, saya ingin halaman MyServer dapat di-pin ke Bola Bantuan (AssistiveBall) untuk teleport cepat, sehingga saya bisa mengakses pengaturan server tanpa navigasi panjang.

---

## Implementation Decisions

### 1. Struktur Modul

Fitur ini diimplementasi sebagai modul mandiri di `lib/features/myserver/` mengikuti konvensi fitur-fitur lain di proyek ini, dengan subdirektori `models/`, `data/services/`, dan `presentation/screens/`.

Akses ke fitur ini dari Settings menggunakan `Navigator.push` biasa (bukan dialog), agar halaman MyServer bisa terdaftar di AssistiveBall dan di-teleport.

### 2. Singleton Service (`MyServerService`)

`MyServerService` diimplementasi sebagai **singleton** via factory constructor dan meng-extend `ChangeNotifier`. Ini dipilih karena:
- Server HTTP hanya boleh ada satu instance per port
- Status `isRunning` perlu diobservasi oleh UI secara reaktif
- Config perlu diakses lintas sesi tanpa restart

Kontrak publik service:
```
loadConfig()           → void     (baca SharedPreferences, notifyListeners)
saveConfig(config)     → void     (tulis SharedPreferences, notifyListeners)
startServer()          → bool     (true = sukses, false = gagal; lastError diisi jika gagal)
stopServer()           → void     (tutup HttpServer, notifyListeners)

isRunning              → bool     (getter, true jika _server != null)
config                 → MyServerConfig
localIp                → String
lastError              → String?
serverUrl              → String   (http://IP:port, kosong jika tidak running)
```

### 3. Auth Middleware (Shelf)

Auth diimplementasi sebagai `Middleware` yang diletakkan paling luar dalam `Pipeline`, sebelum routing. Password diterima dari dua sumber (prioritas query param):
- Query parameter `?password=X`
- Header `Authorization: Bearer X`

Setiap request tanpa password yang benar mendapat `401` JSON response. Request OPTIONS (CORS preflight) dilewatkan tanpa auth check.

### 4. Routing Manual (Tanpa Package Router)

Routing menggunakan regex matching manual di method `_router()`, tanpa package tambahan seperti `shelf_router`. Ini dipilih untuk menjaga dependensi tetap minimal — package `shelf` sudah ada di pubspec.

Pola routing (berurutan, dicocokkan pertama yang match):
```
''  atau  '/'                           → _buildRootHtml (HTML)
'api/groups'                            → _handleGetGroups (JSON)
'api/groups/:id'                        → _handleGetGroupDetail (JSON)
'api/groups/:id/items/:iid'             → _handleGetItem (JSON)
'api/groups/:id/folders/:fid'           → _handleGetFolder (JSON)
'browse/:id'                            → _htmlBrowseGroup (HTML)
'browse/:id/folder/:fid'                → _htmlBrowseFolder (HTML)
'browse/:id/item/:iid'                  → _htmlBrowseItem (HTML)
(tidak cocok)                           → 404 JSON
```

> **Penting:** Route item harus dicocokkan sebelum route folder untuk menghindari ambiguitas regex.

### 5. Data Access (Read-Only via StorageService)

`MyServerService` menggunakan `StorageService` yang sudah ada (tidak ada StorageService baru). Method yang dipakai:
- `getBaseDirSetting()` — mendapatkan direktori data utama
- `getAllDocumentGroups(baseDir)` — daftar file JSON grup dokumen
- `getSpecificDocumentGroupFile(baseDir, groupId)` — file JSON satu grup

Data di-parse ke model `DocumentGroup` / `DocumentFolder` / `DocumentItem` yang sudah ada di `lib/features/documents/data/models/document_model.dart`. Tidak ada model data baru yang diperkenalkan selain `MyServerConfig`.

Grup dengan `isHidden: true` tidak diekspos ke API. Item dengan `isHidden: true` tidak diekspos ke API.

### 6. Konfigurasi Disimpan di SharedPreferences

| Key | Tipe | Default |
|-----|------|---------|
| `myserver_enabled` | bool | false |
| `myserver_port` | int | 8080 |
| `myserver_password` | String | "" |

`myserver_enabled` disimpan tetapi **tidak menyebabkan auto-start**. Server selalu dalam status mati saat aplikasi dibuka, terlepas dari nilai key ini.

### 7. Web UI: HTML Inline (Tanpa Asset File Terpisah)

HTML untuk Web UI di-generate sepenuhnya secara programatik di dalam `MyServerService` (method `_htmlTemplate`, `_buildRootHtml`, `_htmlBrowseGroup`, dll.), bukan dari file asset Flutter. Ini dipilih agar tidak perlu mendaftarkan asset baru ke `pubspec.yaml` dan server tidak bergantung pada filesystem Flutter.

Daftar grup di halaman root di-load secara async via JavaScript `fetch()` ke `/api/groups`, bukan di-embed di HTML statis. Ini memungkinkan halaman root tetap ringan dan tidak perlu refresh saat data berubah.

### 8. Integrasi AssistiveBall

`MyServerScreen` mendaftarkan dirinya ke `AssistiveBallService` di `initState` via `addPostFrameCallback`. Route type yang didaftarkan adalah `'myserver'` dengan builder yang mengembalikan `MyServerScreen()` baru. Ini memungkinkan halaman MyServer di-pin dan di-teleport seperti halaman-halaman lain.

### 9. Validasi UI (Pre-Start)

Sebelum `startServer()` dipanggil, UI (`MyServerScreen`) memvalidasi:
- Port harus integer antara 1024–65535
- Password tidak boleh kosong (setelah `.trim()`)

Validasi dilakukan di layer UI (bukan di service) agar error message bisa ditampilkan via `SnackBar` tanpa setState berlebihan.

---

## Testing Decisions

### Karakteristik Test yang Baik

Test yang baik untuk fitur ini harus:
- Menguji **perilaku yang terlihat dari luar** (HTTP response, status code, body) — bukan detail implementasi internal seperti nama method atau struktur private class
- Tidak bergantung pada filesystem nyata — gunakan stub/mock `StorageService` yang mengembalikan data dummy `DocumentGroup`
- Dapat dijalankan tanpa Flutter engine (unit/integration test `dart:test`) — `MyServerService` adalah `ChangeNotifier` biasa yang tidak butuh `BuildContext`

### Modul yang Perlu Diuji

#### `MyServerService` (Prioritas Tinggi)

Ini adalah seam utama dan satu-satunya seam yang perlu diuji secara mendalam.

**Test case:**
- `startServer()` mengembalikan `false` dan mengisi `lastError` ketika password kosong (tidak perlu jalankan server nyata)
- `startServer()` mengembalikan `true` dan `isRunning == true` ketika config valid
- Request `GET /api/groups` tanpa password mengembalikan `401`
- Request `GET /api/groups` dengan password salah mengembalikan `401`
- Request `GET /api/groups` dengan password benar mengembalikan `200` dan JSON `{"groups": [...]}`
- Request `GET /api/groups/:id` yang tidak ada mengembalikan `404`
- Request `GET /api/groups/:id` yang ada mengembalikan `200` dengan field `folders` dan `items`
- Request `GET /api/groups/:id/items/:iid` mengembalikan `200` dengan field `content`
- `stopServer()` menyebabkan `isRunning == false` dan server tidak menerima koneksi baru
- Request ke endpoint tidak dikenal mengembalikan `404`

**Prior art:** Lihat `SharingServer` di `lib/features/data_center/presentation/local_sharing/sharing_server.dart` untuk referensi pola server `shelf` yang sudah ada. Namun `SharingServer` tidak memiliki unit test — `MyServerService` sebaiknya menjadi yang pertama dengan test HTTP.

#### `MyServerConfig` (Prioritas Rendah)

`copyWith` dapat diuji dengan test sederhana — pastikan field yang tidak di-pass tidak berubah.

#### `MyServerScreen` (Opsional / Manual)

UI test dengan `WidgetTester` dapat memverifikasi bahwa:
- Tombol "Aktifkan Server" muncul dalam state Idle
- Form dikunci setelah server berjalan
- URL Card muncul hanya ketika `isRunning == true`

Namun karena `MyServerService` adalah singleton, isolasi state antar test perlu perhatian khusus — pertimbangkan `addTearDown(() => service.stopServer())`.

---

## Out of Scope

Hal-hal berikut secara eksplisit **tidak termasuk** dalam spesifikasi ini:

- **Write operations** — tidak ada endpoint yang memodifikasi, membuat, atau menghapus data
- **Akses ke fitur selain My Documents** — Checklist, Notes, Prompt, Jurnal, dll. tidak diekspos
- **HTTPS / TLS** — semua komunikasi menggunakan HTTP biasa
- **Rate limiting / brute-force protection** — tidak ada pembatasan jumlah percobaan password
- **Multi-user / session** — tidak ada manajemen sesi; semua request dengan password benar diterima
- **Auto-start saat buka aplikasi** — server selalu mati saat aplikasi dimulai
- **Akses dari internet publik** — hanya jaringan lokal LAN
- **Filter item berdasarkan folder** — saat ini semua item dalam grup ditampilkan pada endpoint folder (filtering per folder direncanakan v1.1)
- **QR code URL** — direncanakan v1.1
- **Akses dari fitur lain ke MyServer** (misalnya: tombol "Bagikan via MyServer" dari item dokumen)

---

## Further Notes

- **Enkripsi data:** Jika pengguna mengaktifkan enkripsi AES-256 untuk data aplikasi, file JSON grup tidak dapat di-parse karena isinya terenkripsi. Dalam kondisi ini, grup tersebut akan di-skip secara senyap (tidak muncul di API). Ini adalah perilaku yang disengaja dan aman — tidak ada data terenkripsi yang bocor.

- **Android background:** Di Android, OS dapat mematikan proses aplikasi yang di-background, yang berarti server dapat berhenti tanpa pemberitahuan kepada klien yang sedang terhubung. Ini adalah keterbatasan platform, bukan bug — UI sudah memberikan peringatan khusus untuk ini.

- **IP detection:** `_getLocalIpAddress()` mengambil IP pertama dari `NetworkInterface` yang bukan loopback dan bertipe IPv4. Jika perangkat memiliki beberapa interface (misalnya Wi-Fi + VPN), IP yang dipilih mungkin bukan yang diinginkan pengguna. Ini adalah keterbatasan v1.0.

- **Port default 8080:** Dipilih sebagai default karena umum digunakan untuk server HTTP development dan jarang diblokir oleh firewall LAN. Port di bawah 1024 memerlukan hak root di sebagian sistem dan sengaja dikecualikan.

- **Referensi implementasi:** Commit `26d88e3` adalah implementasi v1.0. PRD lengkap ada di `docs/problems/myservers/PRD.md`. Implementasi serupa (shelf server) untuk referensi ada di `lib/features/data_center/presentation/local_sharing/sharing_server.dart`.
