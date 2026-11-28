# PRD: MyServer — Akses MyDocuments via HTTP Lokal

**Versi:** 1.1  
**Tanggal:** 2026-11-29  
**Status:** ✅ Diimplementasi (v1.0)  
**Penulis:** Tim Rutinitasku  

---

> **Ringkasan Eksekutif:** MyServer mengubah aplikasi Rutinitasku menjadi server HTTP lokal ringan. Ketika diaktifkan, pengguna dapat menjelajahi seluruh konten **My Documents** — grup, folder, dan isi dokumen — langsung dari browser di perangkat lain dalam jaringan yang sama, tanpa cloud, tanpa akun pihak ketiga, dan tanpa instalasi tambahan apapun. Semua data tetap sepenuhnya di tangan pengguna.

---

## Daftar Isi

1. [Latar Belakang & Tujuan](#1-latar-belakang--tujuan)
2. [Pengguna Sasaran](#2-pengguna-sasaran)
3. [Lingkup Fitur](#3-lingkup-fitur)
4. [Arsitektur Teknis](#4-arsitektur-teknis)
5. [Model Data](#5-model-data)
6. [API Endpoints](#6-api-endpoints)
7. [Keamanan](#7-keamanan)
8. [Pengalaman Pengguna (UX)](#8-pengalaman-pengguna-ux)
9. [Rencana Rilis](#9-rencana-rilis)
10. [Risiko & Mitigasi](#10-risiko--mitigasi)
11. [Implementasi Aktual](#11-implementasi-aktual)
12. [Panduan Penggunaan (End-User)](#12-panduan-penggunaan-end-user)
13. [Panduan Pengembang](#13-panduan-pengembang)
14. [Changelog](#14-changelog)

---

## 1. Latar Belakang & Tujuan

### 1.1 Masalah yang Diselesaikan

Banyak pengguna Rutinitasku menyimpan dokumen penting di handphone mereka, namun mengalami kesulitan saat ingin mengakses dokumen tersebut dari perangkat lain — misalnya saat bekerja di komputer atau laptop. Solusi umum seperti cloud storage memerlukan akun dan koneksi internet, sementara transfer via kabel atau Bluetooth membutuhkan langkah tambahan.

MyServer menyelesaikan masalah ini dengan cara **paling sederhana yang mungkin**: menjadikan handphone sebagai server web mini dalam jaringan lokal, sehingga siapapun di jaringan yang sama dapat membuka dokumen langsung dari browser mereka.

### 1.2 Tujuan Produk

| Tujuan | Metrik Keberhasilan |
|--------|---------------------|
| Akses read-only ke MyDocuments dari perangkat lain | Pengguna bisa membuka URL dan melihat dokumen dalam < 30 detik |
| Tanpa dependensi cloud | Tidak ada data yang keluar dari jaringan lokal |
| Mudah dikonfigurasi | Butuh ≤ 3 langkah untuk mengaktifkan server |
| Aman dalam jaringan LAN | Tidak ada akses tanpa password yang benar |

### 1.3 Prinsip Desain

- **Privasi by Default** — data tidak pernah meninggalkan jaringan lokal
- **Kesederhanaan** — satu port, satu password, satu tombol
- **Read-Only Strict** — tidak ada satupun operasi tulis yang diizinkan
- **Zero Setup di Sisi Klien** — browser standar sudah cukup, tanpa plugin

---

## 2. Pengguna Sasaran

| # | Persona | Pain Point | Kebutuhan |
|---|---------|------------|-----------|
| 1 | 📱 **Penyimpan Catatan Mobile** | Harus kirim file satu per satu ke email | Buka dokumen dari laptop tanpa transfer manual |
| 2 | 🔄 **Pengguna Multi-Perangkat** | Handphone & laptop tidak tersinkron | Akses cepat ke konten lokal via browser |
| 3 | 🏢 **Pekerja LAN** | Ingin berbagi dokumen ke rekan kantor | Berbagi baca sementara dalam satu jaringan |
| 4 | 👨‍💻 **Developer / Power User** | Butuh akses programatik ke data Rutinitasku | Konsumsi REST API JSON untuk integrasi aplikasi lain |

---

## 3. Lingkup Fitur

### 3.1 Yang Termasuk (In-Scope) — v1.0

- ✅ **HTTP Server** berbasis `shelf` yang berjalan di background selama aplikasi terbuka
- ✅ **Konfigurasi Port** yang dapat diubah pengguna (default: `8080`, rentang: 1024–65535)
- ✅ **Password Protection** — setiap request harus menyertakan password yang benar
- ✅ **Halaman pengaturan MyServer** yang dapat dibuka dari menu Pengaturan
- ✅ **REST API (JSON)** untuk daftar grup, folder, dan konten item
- ✅ **Web UI HTML** yang bisa dijelajahi langsung dari browser tanpa konfigurasi tambahan
- ✅ **Tampilan status** server (Berjalan / Mati) + badge berwarna
- ✅ **Tampilan URL akses** beserta IP lokal + port + tombol Salin
- ✅ **Integrasi AssistiveBall** — halaman MyServer dapat di-pin untuk teleport cepat

### 3.2 Yang Tidak Termasuk (Out-of-Scope) — v1.0

- ❌ Modifikasi / penulisan data (write operations) — read-only sepenuhnya
- ❌ Akses internet publik — hanya jaringan lokal / LAN
- ❌ Akses ke fitur selain My Documents (Checklist, Notes, Prompt, dll.)
- ❌ Enkripsi transport TLS/HTTPS
- ❌ Multi-user / session management
- ❌ Rate limiting / brute-force protection

> [!NOTE]
> Fitur-fitur di atas direncanakan untuk versi v1.1 dan v2.0 (lihat Bagian 9).

---

## 4. Arsitektur Teknis

### 4.1 Diagram Arsitektur

```mermaid
flowchart TD
    User["👤 Pengguna\n(di dalam Flutter App)"]
    Settings["⚙️ SettingsDialog\n(settings_dialog.dart)"]
    Screen["📱 MyServerScreen\n(my_server_screen.dart)"]
    Service["🔧 MyServerService\n(shelf HTTP Server)\n- Toggle start/stop\n- Auth middleware\n- Route handler\n- JSON & HTML response"]
    Storage["💾 StorageService\n(storage_service.dart)\n+ JSON Files di base dir"]
    AssistiveBall["🔵 AssistiveBallService\n(Teleport Cepat)"]

    Browser["🌐 Browser / App Lain\n(di jaringan yang sama)"]

    User -->|"Buka Pengaturan"| Settings
    Settings -->|"Ketuk MyServer"| Screen
    Screen -->|"start/stopServer()"| Service
    Screen -->|"registerRouteBuilder()"| AssistiveBall
    Service -->|"getAllDocumentGroups()\ngetSpecificDocumentGroupFile()"| Storage

    Browser -->|"HTTP GET /?password=X\nHTTP GET /api/groups?password=X\ndll."| Service
    Service -->|"HTML / JSON Response"| Browser
```

### 4.2 Diagram Alir Request HTTP

```mermaid
sequenceDiagram
    participant B as 🌐 Browser / Client
    participant S as MyServerService
    participant A as Auth Middleware
    participant H as Route Handler
    participant St as StorageService

    B->>S: GET /api/groups?password=rahasia123
    S->>A: Periksa password
    alt Password salah / tidak ada
        A-->>B: 401 Unauthorized (JSON error)
    else Password benar
        A->>H: Forward request
        alt Route ditemukan
            H->>St: getAllDocumentGroups(baseDir)
            St-->>H: List berkas JSON grup
            H->>St: Baca & parse setiap JSON
            St-->>H: List DocumentGroup
            H-->>B: 200 OK {"groups": [...]}
        else Route tidak ditemukan
            H-->>B: 404 Not Found (JSON error)
        end
    end
```

### 4.3 Package yang Digunakan

| Package | Versi | Fungsi |
|---------|-------|--------|
| `shelf` | ^1.4.2 | Framework HTTP server |
| `shelf_io` | (via shelf) | Adapter `HttpServer` ke `shelf` |
| `dart:io` | Built-in | `NetworkInterface`, `HttpServer`, `File` |
| `shared_preferences` | ^2.5.5 | Simpan konfigurasi MyServer |
| `flutter/foundation` | Built-in | `ChangeNotifier` untuk reactive UI |

---

## 5. Model Data

### 5.1 Konfigurasi Server

```dart
class MyServerConfig {
  final bool isEnabled;   // Status aktif (default: false)
  final int port;         // Port HTTP (default: 8080, range: 1024–65535)
  final String password;  // Password akses (wajib diisi, tidak ada default)

  const MyServerConfig({
    this.isEnabled = false,
    this.port = 8080,
    this.password = '',
  });
}
```

**SharedPreferences Keys:**

| Key | Tipe | Default | Keterangan |
|-----|------|---------|------------|
| `myserver_enabled` | `bool` | `false` | Status aktif server (disimpan, namun server tidak auto-start saat buka app) |
| `myserver_port` | `int` | `8080` | Nomor port yang digunakan |
| `myserver_password` | `String` | `""` | Password akses (disimpan sebagai plaintext di SharedPreferences lokal) |

> [!NOTE]
> Server **tidak** otomatis menyala saat aplikasi dibuka, meskipun `myserver_enabled` tersimpan `true`. Pengguna harus selalu mengaktifkan secara manual setiap sesi.

### 5.2 Relasi Data yang Dilayani

```mermaid
erDiagram
    DocumentGroup {
        string id
        string groupName
        string icon
        string sectionCategory
        bool isHidden
        int orderIndex
    }
    DocumentFolder {
        string id
        string name
        string icon
        string parentId
        int orderIndex
    }
    DocumentSection {
        string sectionName
    }
    DocumentItem {
        string id
        string title
        string content
        string lastModified
        bool isHidden
    }

    DocumentGroup ||--o{ DocumentFolder : "memiliki"
    DocumentGroup ||--o{ DocumentSection : "memiliki"
    DocumentFolder ||--o{ DocumentFolder : "sub-folder"
    DocumentSection ||--o{ DocumentItem : "berisi"
```

---

## 6. API Endpoints

> [!IMPORTANT]
> Semua endpoint memerlukan autentikasi. Sertakan salah satu:
> - **Query parameter:** `?password=<PASSWORD>`
> - **Header:** `Authorization: Bearer <PASSWORD>`

### Daftar Lengkap Endpoint

| Method | Path | Tipe Respons | Keterangan |
|--------|------|-------------|------------|
| `GET` | `/` | `text/html` | Web UI utama — daftar grup |
| `GET` | `/browse/:groupId` | `text/html` | Jelajah grup via browser |
| `GET` | `/browse/:groupId/folder/:folderId` | `text/html` | Jelajah folder |
| `GET` | `/browse/:groupId/item/:itemId` | `text/html` | Baca isi dokumen |
| `GET` | `/api/groups` | `application/json` | JSON daftar semua grup |
| `GET` | `/api/groups/:groupId` | `application/json` | JSON detail grup + folder + item |
| `GET` | `/api/groups/:groupId/folders/:folderId` | `application/json` | JSON isi folder |
| `GET` | `/api/groups/:groupId/items/:itemId` | `application/json` | JSON konten item |

---

### 6.1 `GET /`

**Deskripsi:** Halaman Web UI utama. Menampilkan daftar grup secara dinamis via JavaScript (fetch ke `/api/groups`).  
**Response:** `text/html` — Halaman browser-friendly yang auto-load daftar grup.

**Contoh curl:**
```bash
curl "http://192.168.1.5:8080/?password=rahasia123"
```

---

### 6.2 `GET /api/groups`

**Deskripsi:** Mengembalikan daftar semua grup dokumen yang tidak disembunyikan (`isHidden: false`).

**HTTP Status Codes:**
| Kode | Kondisi |
|------|---------|
| `200 OK` | Berhasil, meski daftar kosong |
| `401 Unauthorized` | Password salah atau tidak disertakan |
| `500 Internal Server Error` | Gagal membaca direktori data |

**Contoh Request:**
```bash
curl "http://192.168.1.5:8080/api/groups?password=rahasia123"
# atau
curl -H "Authorization: Bearer rahasia123" "http://192.168.1.5:8080/api/groups"
```

**Contoh Response (200 OK):**
```json
{
  "groups": [
    {
      "id": "grup_catatan_kerja",
      "name": "Catatan Kerja",
      "icon": "💼",
      "section": "Pekerjaan"
    },
    {
      "id": "grup_resep_masakan",
      "name": "Resep Masakan",
      "icon": "🍳",
      "section": "Rumah"
    }
  ]
}
```

**Contoh Response (401 Unauthorized):**
```json
{
  "error": "Unauthorized. Sertakan ?password=<PASSWORD> pada URL."
}
```

---

### 6.3 `GET /api/groups/:groupId`

**Deskripsi:** Detail sebuah grup: nama, daftar folder root (parentId = null), dan semua item dari semua seksi.

**HTTP Status Codes:**
| Kode | Kondisi |
|------|---------|
| `200 OK` | Grup ditemukan |
| `401 Unauthorized` | Password salah |
| `404 Not Found` | groupId tidak ditemukan |

**Contoh Request:**
```bash
curl "http://192.168.1.5:8080/api/groups/grup_catatan_kerja?password=rahasia123"
```

**Contoh Response (200 OK):**
```json
{
  "id": "grup_catatan_kerja",
  "name": "Catatan Kerja",
  "icon": "💼",
  "section": "Pekerjaan",
  "folders": [
    { "id": "folder_rapat", "name": "Rapat", "icon": "📁" },
    { "id": "folder_laporan", "name": "Laporan", "icon": "📊" }
  ],
  "items": [
    {
      "id": "item_agenda_q1",
      "title": "Agenda Q1 2026",
      "lastModified": "2026-01-15T08:30:00.000"
    }
  ]
}
```

---

### 6.4 `GET /api/groups/:groupId/folders/:folderId`

**Deskripsi:** Isi sebuah folder: sub-folder langsung di bawahnya dan semua item dokumen dalam grup (saat ini semua item dalam grup ditampilkan — pengembangan v1.1 akan memfilter per folder).

**HTTP Status Codes:**
| Kode | Kondisi |
|------|---------|
| `200 OK` | Folder ditemukan |
| `401 Unauthorized` | Password salah |
| `404 Not Found` | groupId atau folderId tidak ditemukan |

**Contoh Request:**
```bash
curl "http://192.168.1.5:8080/api/groups/grup_catatan_kerja/folders/folder_rapat?password=rahasia123"
```

**Contoh Response (200 OK):**
```json
{
  "folderId": "folder_rapat",
  "folderName": "Rapat",
  "subFolders": [
    { "id": "folder_rapat_q1", "name": "Q1 2026", "icon": "📅" }
  ],
  "items": [
    {
      "id": "item_notulen_jan",
      "title": "Notulen Januari",
      "lastModified": "2026-01-20T10:00:00.000"
    }
  ]
}
```

---

### 6.5 `GET /api/groups/:groupId/items/:itemId`

**Deskripsi:** Konten teks lengkap sebuah dokumen/item.

**HTTP Status Codes:**
| Kode | Kondisi |
|------|---------|
| `200 OK` | Item ditemukan |
| `401 Unauthorized` | Password salah |
| `404 Not Found` | groupId atau itemId tidak ditemukan |

**Contoh Request:**
```bash
curl "http://192.168.1.5:8080/api/groups/grup_catatan_kerja/items/item_agenda_q1?password=rahasia123"
```

**Contoh Response (200 OK):**
```json
{
  "id": "item_agenda_q1",
  "title": "Agenda Q1 2026",
  "content": "1. Review target tahunan\n2. Pembagian tim proyek\n3. Timeline pengembangan fitur baru\n\nCatatan: Rapat dilaksanakan setiap Senin pukul 09.00 WIB.",
  "lastModified": "2026-01-15T08:30:00.000"
}
```

---

### 6.6 Endpoint Web Browse (HTML)

Endpoint ini menghasilkan halaman HTML interaktif yang bisa dijelajahi langsung dari browser tanpa memahami struktur API JSON.

| Endpoint | Deskripsi |
|----------|-----------|
| `GET /browse/:groupId` | Halaman daftar folder & item dalam grup |
| `GET /browse/:groupId/folder/:folderId` | Halaman isi folder dengan navigasi breadcrumb |
| `GET /browse/:groupId/item/:itemId` | Halaman baca isi dokumen dengan format rapi |

**Fitur Web UI:**
- Desain responsif, berfungsi di mobile browser maupun desktop
- Navigasi breadcrumb di setiap halaman
- Link antar halaman otomatis (password diteruskan via query param)
- Konten dokumen ditampilkan dengan `white-space: pre-wrap` agar format terjaga

---

## 7. Keamanan

### 7.1 Threat Model Sederhana

| Ancaman | Deskripsi | Mitigasi v1.0 |
|---------|-----------|---------------|
| Akses tanpa otentikasi | Pihak lain di jaringan mengakses dokumen | Password wajib di setiap request |
| Password brute-force | Percobaan password berulang | ⚠️ Belum ada (direncanakan v1.1) |
| Man-in-the-Middle (MITM) | Penyadapan traffic HTTP | ⚠️ Belum ada enkripsi transport — gunakan di jaringan terpercaya |
| Path traversal | Akses ke file di luar direktori MyDocuments | Handler hanya membaca dari `StorageService.getAllDocumentGroups()` |
| Denial of Service | Flood request | ⚠️ Belum ada rate limiting |

### 7.2 Implementasi Auth

```
Request diterima
     │
     ▼
Periksa ?password=X di URL
  ATAU Authorization: Bearer X di header
     │
     ├── Tidak ada / salah ──► 401 Unauthorized
     │
     └── Benar ──► Teruskan ke route handler
```

### 7.3 Rekomendasi Password

Gunakan password yang memenuhi kriteria berikut:
- ✅ Minimal 8 karakter
- ✅ Kombinasi huruf + angka (opsional karakter khusus)
- ✅ Berbeda dengan password enkripsi data aplikasi
- ❌ Jangan gunakan password sederhana seperti `1234`, `admin`, atau nama sendiri

> [!WARNING]
> **MyServer menggunakan HTTP biasa (bukan HTTPS).** Password dikirim dalam format teks biasa di URL maupun header. Jangan aktifkan MyServer di jaringan publik (hotspot kafe, bandara, dsb.) tanpa VPN.

> [!CAUTION]
> Jika jaringan Wi-Fi Anda tidak memiliki enkripsi (WPA2/WPA3), semua traffic termasuk password Anda dapat disadap oleh perangkat lain di jaringan yang sama. Selalu gunakan jaringan Wi-Fi yang terenkripsi.

---

## 8. Pengalaman Pengguna (UX)

### 8.1 State Machine UI MyServer Screen

```mermaid
stateDiagram-v2
    [*] --> Idle : Buka MyServerScreen\n(loadConfig dipanggil)

    Idle --> Validating : Ketuk "Aktifkan Server"

    Validating --> ConfigError : Password kosong\nATAU port tidak valid\n(1024–65535)

    Validating --> Starting : Validasi lulus\nsaveConfig() dipanggil

    Starting --> Running : startServer() sukses\nserver terikat ke port
    Starting --> StartError : startServer() gagal\n(port sudah dipakai, dll.)

    Running --> Stopping : Ketuk "Matikan Server"
    Stopping --> Idle : stopServer() selesai

    ConfigError --> Idle : User edit form
    StartError --> Idle : User edit form

    note right of Running
        URL akses ditampilkan
        Form dikunci (tidak bisa diedit)
        Tombol berubah merah "Matikan Server"
    end note

    note right of Idle
        Form bisa diedit
        Tombol hijau "Aktifkan Server"
        URL tidak ditampilkan
    end note
```

### 8.2 Alur Penggunaan Lengkap

```mermaid
flowchart TD
    A["Buka Aplikasi Rutinitasku"] --> B["Ketuk ☰ Menu → Pengaturan"]
    B --> C["Ketuk entri MyServer\n(di bawah Jaringan & Akses)"]
    C --> D["Atur Port (default 8080)"]
    D --> E["Masukkan Password"]
    E --> F["Ketuk 'Aktifkan Server'"]
    F --> G{Validasi OK?}
    G -->|"Port invalid / password kosong"| H["❌ Tampil error\nEdit form"]
    H --> F
    G -->|"OK"| I{Server berhasil start?}
    I -->|"Port sudah dipakai"| J["❌ Tampil error port\nSarankan ganti port"]
    J --> F
    I -->|"Sukses"| K["✅ URL akses ditampilkan\nSalin URL"]
    K --> L["Buka URL dari browser\ndi perangkat lain"]
    L --> M["Jelajahi dokumen\ndari browser"]
    M --> N["Selesai? Ketuk 'Matikan Server'"]
```

### 8.3 Komponen UI MyServer Screen

| Komponen | Deskripsi | State |
|----------|-----------|-------|
| **Header Card** | Gradien warna hijau (running) / abu-abu (mati), ikon server, deskripsi status | Semua state |
| **Status Badge** | AppBar kanan: badge "Berjalan" (hijau) / "Mati" (abu) | Semua state |
| **URL Card** | Tampil URL lengkap + tombol Salin + info IP lokal | Hanya saat Running |
| **Config Card** | Input port & password (dikunci saat Running) | Idle, Error |
| **Toggle Button** | "Aktifkan Server" (hijau) / "Matikan Server" (merah) + loading indicator | Semua state |
| **Error Card** | Pesan error merah saat gagal start | StartError |
| **Panduan Penggunaan** | 5 langkah + 3 info penting | Semua state |
| **Peringatan Keamanan** | Daftar peringatan keamanan, nota khusus Android | Semua state |

---

## 9. Rencana Rilis

```mermaid
flowchart LR
    V10["v1.0 ✅\n2026-11-29\nServer dasar\nWeb UI HTML\nAuth password\nEndpoint read-only\nIntegrasi Settings & AssistiveBall"]
    V11["v1.1 📋\n2027-Q1\nRate limiting\nQR code URL\nTampilkan log request\nAuto-detect port tersedia"]
    V20["v2.0 🔮\n2027-Q2\nAkses Notes (read-only)\nAkses Checklist (read-only)\nFilter per seksi\nEndpoint pencarian /api/search"]
    V30["v3.0 💡\nFuture\nHTTPS / TLS\nToken-based auth\nWebSocket live update"]

    V10 --> V11 --> V20 --> V30
```

| Versi | Fitur Utama | Target |
|-------|------------|--------|
| **v1.0** ✅ | Server dasar, Web UI HTML, auth password, semua endpoint read-only MyDocuments, integrasi Settings & AssistiveBall | 2026-11 |
| **v1.1** | Rate limiting, QR code URL, log request, auto-detect port tersedia | 2027-Q1 |
| **v2.0** | Akses Notes & Checklist (read-only), filter seksi, endpoint pencarian | 2027-Q2 |
| **v3.0** | HTTPS/TLS, token-based auth, WebSocket live update | Future |

---

## 10. Risiko & Mitigasi

| Risiko | Dampak | Probabilitas | Mitigasi |
|--------|--------|-------------|----------|
| Port sudah dipakai proses lain | Server gagal start | Sedang | Tampilkan pesan error + saran ganti port; v1.1 tambah auto-detect |
| Jaringan tidak tersedia / Wi-Fi mati | IP tidak terdeteksi, URL salah | Rendah | Fallback ke `127.0.0.1`; tampilkan pesan "Hubungkan ke Wi-Fi" |
| Password kosong | Akses tidak terlindungi | Rendah | Validasi wajib sebelum mengaktifkan — tidak bisa dilewati |
| Data dokumen terenkripsi AES | Konten tidak terbaca (error parse JSON) | Sedang | File yang gagal diparse di-skip senyap; item tidak muncul di daftar |
| Aplikasi di-background oleh OS Android | Server mati tanpa pemberitahuan | Tinggi | Tampilkan peringatan khusus Android di UI; saran aktifkan "Jangan Tidur" |
| Brute-force password | Akses tidak sah | Rendah (jaringan LAN) | Direncanakan rate limiting di v1.1 |
| Pengguna lupa matikan server | Paparan dokumen terus-menerus | Sedang | Server otomatis mati saat aplikasi ditutup |

---

## 11. Implementasi Aktual

### 11.1 Struktur File

```
lib/features/myserver/
├── models/
│   └── my_server_config.dart          # Model konfigurasi (port, password, isEnabled)
├── data/
│   └── services/
│       └── my_server_service.dart     # HTTP server (shelf), middleware, routing, handler
└── presentation/
    └── screens/
        └── my_server_screen.dart      # UI Flutter lengkap

lib/core/presentation/widgets/
└── settings_dialog.dart               # Dimodifikasi: tambah entri MyServer

problems/myservers/
└── PRD.md                             # Dokumen ini
```

### 11.2 Komponen Utama

#### `MyServerConfig` (`models/my_server_config.dart`)
Model immutable dengan `copyWith`. Tidak ada logika bisnis — hanya data holder.

#### `MyServerService` (`data/services/my_server_service.dart`)
- Singleton via factory constructor
- Extends `ChangeNotifier` untuk reactive UI
- Method utama: `loadConfig()`, `saveConfig()`, `startServer()`, `stopServer()`
- Internal: `_authMiddleware()`, `_router()`, semua `_handle*` dan `_html*` methods
- Memakai `StorageService` untuk membaca data

#### `MyServerScreen` (`presentation/screens/my_server_screen.dart`)
- `StatefulWidget` dengan listener ke `MyServerService`
- Mendaftarkan diri ke `AssistiveBallService` di `initState`
- Widget helper private: `_StatusBadge`, `_SectionCard`, `_GuideStep`, `_InfoRow`, `_WarningRow`

### 11.3 Referensi Commit

| Commit | Tanggal | Deskripsi |
|--------|---------|-----------|
| `26d88e3` | 2026-11-29 | Implementasi awal MyServer (v1.0 lengkap) |

---

## 12. Panduan Penggunaan (End-User)

### 12.1 Mengaktifkan MyServer

**Langkah 1:** Buka menu navigasi (☰) di aplikasi Rutinitasku, lalu pilih **Pengaturan**.

**Langkah 2:** Gulir ke bawah hingga menemukan bagian **Jaringan & Akses**, lalu ketuk **MyServer**.

**Langkah 3:** Di halaman MyServer:
- Pastikan **Port** terisi (default: `8080`). Ubah jika port tersebut sudah dipakai.
- Masukkan **Password** yang ingin Anda gunakan untuk melindungi akses.

**Langkah 4:** Ketuk tombol **Aktifkan Server**. Jika berhasil, URL akses akan muncul di bagian atas halaman.

**Langkah 5:** Ketuk **Salin URL**, lalu buka URL tersebut di browser perangkat lain yang terhubung ke Wi-Fi yang sama.

---

### 12.2 Mengakses dari Browser

1. Pastikan perangkat Anda terhubung ke **Wi-Fi yang sama** dengan handphone
2. Buka browser (Chrome, Firefox, Edge, Safari, dsb.)
3. Ketik atau tempel URL yang sudah disalin, misalnya:
   ```
   http://192.168.1.5:8080/?password=rahasia123
   ```
4. Halaman daftar grup dokumen akan terbuka
5. Klik nama grup untuk menjelajahi folder dan dokumen di dalamnya

---

### 12.3 Mengakses via API (untuk Developer)

Gunakan `curl` atau aplikasi HTTP client seperti Postman/Insomnia:

```bash
# Dapatkan daftar semua grup
curl "http://192.168.1.5:8080/api/groups?password=rahasia123"

# Dapatkan detail grup
curl "http://192.168.1.5:8080/api/groups/ID_GRUP?password=rahasia123"

# Baca konten dokumen
curl "http://192.168.1.5:8080/api/groups/ID_GRUP/items/ID_ITEM?password=rahasia123"
```

Ganti `192.168.1.5` dengan IP yang tertera di halaman MyServer, `8080` dengan port yang dikonfigurasi, dan `rahasia123` dengan password Anda.

---

### 12.4 Mematikan Server

Ketuk tombol **Matikan Server** (merah) di halaman MyServer. Server juga otomatis berhenti saat aplikasi ditutup sepenuhnya.

---

### 12.5 FAQ

**Q: IP yang tertera bukan IP yang bisa diakses dari perangkat lain?**  
A: Pastikan kedua perangkat terhubung ke Wi-Fi yang sama. Jika menggunakan data seluler, MyServer tidak dapat diakses dari luar.

**Q: Browser menampilkan "Connection Refused"?**  
A: Pastikan server dalam status "Berjalan" di aplikasi. Di Android, pastikan aplikasi tidak di-background terlalu lama (OS mungkin telah mematikan server).

**Q: Muncul pesan "401 Unauthorized"?**  
A: Password yang Anda gunakan salah. Periksa URL — pastikan `?password=` sudah disertakan dengan benar.

**Q: Port 8080 tidak bisa dipakai?**  
A: Port tersebut mungkin sudah dipakai aplikasi lain. Coba port lain seperti `8181`, `9000`, atau `3000`.

**Q: Apakah data saya aman?**  
A: Data hanya dapat diakses oleh siapapun yang tahu password Anda DAN terhubung ke jaringan Wi-Fi yang sama. Selalu matikan server saat tidak digunakan.

---

## 13. Panduan Pengembang

### 13.1 Menambah Endpoint Baru

Untuk menambah endpoint baru di `MyServerService`, tambahkan kondisi baru di method `_router()`:

```dart
Future<Response> _router(Request request) async {
  final path = request.url.path;

  // ... existing routes ...

  // Contoh: endpoint baru untuk statistik
  if (path == 'api/stats') {
    return _handleGetStats(corsHeaders);
  }

  return Response.notFound(...);
}

Future<Response> _handleGetStats(Map<String, String> corsHeaders) async {
  // Implementasi handler
  return _jsonResponse({'totalGroups': 5}, corsHeaders);
}
```

### 13.2 Menambah Akses ke Fitur Lain (Notes, Checklist)

Untuk v2.0, ikuti pola yang sama:

1. **Tambah metode `_loadNoteGroup()`** yang analog dengan `_loadGroup()`
2. **Tambah route** di `_router()` untuk `/api/notes/...`
3. **Tambah handler** `_handleGetNotes()`, `_handleGetNoteDetail()`, dll.
4. **Tambah endpoint Web Browse** `/browse/notes/:groupId`
5. **Perbarui halaman root** (`_buildRootHtml`) untuk menampilkan navigasi ke Notes

### 13.3 Memperbarui Auth (Rate Limiting — v1.1)

Pola middleware `shelf` yang digunakan memudahkan penambahan layer baru:

```dart
final handler = const Pipeline()
    .addMiddleware(_rateLimitMiddleware())   // Tambah ini
    .addMiddleware(_authMiddleware())
    .addMiddleware(logRequests())
    .addHandler(_router);
```

### 13.4 Testing Manual

Jalankan aplikasi dalam debug mode, aktifkan MyServer, lalu test semua endpoint:

```bash
# Test auth
curl "http://localhost:8080/api/groups"              # → 401
curl "http://localhost:8080/api/groups?password=salah" # → 401
curl "http://localhost:8080/api/groups?password=BENAR" # → 200

# Test endpoint tidak ada
curl "http://localhost:8080/api/tidak-ada?password=BENAR" # → 404
```

---

## 14. Changelog

| Versi | Tanggal | Perubahan |
|-------|---------|-----------|
| **PRD 1.0** | 2026-11-29 | PRD awal dibuat bersamaan dengan implementasi v1.0 |
| **PRD 1.1** | 2026-11-29 | Perkaya PRD: tambah diagram Mermaid (arsitektur, sequence, state machine, alur UX, roadmap), spesifikasi API lengkap (HTTP status code, contoh curl, error response), endpoint `/browse`, panduan penggunaan end-user, panduan pengembang, FAQ, threat model, dan changelog |

---

*Dokumen ini dikelola oleh Tim Rutinitasku. Untuk pertanyaan atau saran, buka issue di repositori proyek.*
