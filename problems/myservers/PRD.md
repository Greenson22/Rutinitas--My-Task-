# PRD: MyServer — Akses MyDocuments via HTTP

**Versi:** 1.0  
**Tanggal:** 2026-11-29  
**Status:** Diimplementasi  

---

## 1. Latar Belakang & Tujuan

MyServer adalah fitur server HTTP lokal yang tertanam di dalam aplikasi Rutinitasku. Ketika diaktifkan, pengguna dapat menjelajahi dan membaca konten **My Documents** (grup, folder, item/dokumen) langsung dari browser web manapun atau aplikasi lain yang terhubung ke jaringan yang sama, tanpa perlu menginstal perangkat lunak tambahan.

**Tujuan Utama:**
- Memberikan akses read-only ke dokumen pengguna dari perangkat lain (PC, laptop, tablet, dll.)
- Tidak memerlukan sinkronisasi cloud atau akun pihak ketiga
- Semua data tetap berada di perangkat lokal pengguna

---

## 2. Pengguna Sasaran

| Persona | Kebutuhan |
|---------|-----------|
| Pengguna yang menyimpan catatan di handphone | Ingin membuka dokumen dari komputer kerja tanpa transfer manual |
| Pengguna yang sering berganti perangkat | Akses cepat ke konten lokal via browser |
| Pengguna yang bekerja dalam jaringan LAN | Berbagi baca dengan rekan satu ruangan secara aman |

---

## 3. Lingkup Fitur

### 3.1 Yang Termasuk (In-Scope)
- **HTTP Server** berbasis `shelf` yang berjalan di background
- **Konfigurasi Port** yang dapat diubah pengguna (default: `8080`)
- **Password Protection** — setiap request harus menyertakan password yang benar
- **Halaman pengaturan MyServer** yang dapat dibuka dari menu Pengaturan
- **API endpoint** untuk:
  - Daftar grup dokumen
  - Daftar folder dalam grup
  - Daftar item dalam folder
  - Konten teks sebuah dokumen/item
- **Web UI** sederhana berbasis HTML agar dapat digunakan langsung dari browser tanpa konfigurasi tambahan
- **Status server** (Berjalan / Mati) ditampilkan di layar pengaturan
- **Tampilkan URL akses** beserta IP lokal + port

### 3.2 Yang Tidak Termasuk (Out-of-Scope)
- Modifikasi / penulisan data (write operations)
- Akses internet publik (hanya jaringan lokal / LAN)
- Akses ke fitur selain My Documents (Checklist, Notes, dll.)
- Autentikasi berbasis sertifikat TLS/HTTPS
- Multi-user / session management

---

## 4. Arsitektur Teknis

```
┌──────────────────────────────────────┐
│          Aplikasi Rutinitasku         │
│                                      │
│  ┌────────────────┐  ┌────────────┐  │
│  │ MyServerScreen │  │StorageServ │  │
│  │  (UI Flutter)  │◄─┤  (IO JSON) │  │
│  └───────┬────────┘  └─────┬──────┘  │
│          │                 │          │
│  ┌───────▼─────────────────▼──────┐  │
│  │      MyServerService           │  │
│  │  (shelf HTTP Server)           │  │
│  │  - Toggle start/stop           │  │
│  │  - Handler routing             │  │
│  │  - Auth middleware             │  │
│  │  - JSON & HTML response        │  │
│  └────────────────────────────────┘  │
└──────────────────────────────────────┘
            │
       HTTP (port X)
            │
┌───────────▼──────────────┐
│    Browser / App Lain    │
│  (di jaringan yang sama) │
└──────────────────────────┘
```

### 4.1 Package yang Digunakan
- `shelf` ^1.4.2 — framework HTTP server (sudah ada di pubspec.yaml)
- `shelf_io` — adapter untuk mengikat HttpServer ke shelf
- `dart:io` — NetworkInterface untuk mendapatkan IP lokal
- `shared_preferences` — menyimpan konfigurasi MyServer

---

## 5. Model Data Konfigurasi

```dart
class MyServerConfig {
  final bool isEnabled;
  final int port;
  final String password;
}
```

**SharedPreferences Keys:**
| Key | Tipe | Default | Keterangan |
|-----|------|---------|------------|
| `myserver_enabled` | bool | `false` | Status aktif server |
| `myserver_port` | int | `8080` | Port server |
| `myserver_password` | String | `""` | Password akses |

---

## 6. API Endpoints

Semua endpoint memerlukan query parameter `?password=<PASSWORD>` atau header `Authorization: Bearer <PASSWORD>`.

### 6.1 `GET /`
**Deskripsi:** Halaman web UI utama (HTML)  
**Response:** `text/html` — Halaman browser-friendly yang menampilkan daftar grup

### 6.2 `GET /api/groups`
**Deskripsi:** Daftar semua grup dokumen  
**Response:**
```json
{
  "groups": [
    { "id": "grup1", "name": "Catatan Kerja", "icon": "💼", "section": "Pekerjaan" }
  ]
}
```

### 6.3 `GET /api/groups/:groupId`
**Deskripsi:** Detail grup beserta daftar folder dan dokumen root  
**Response:**
```json
{
  "id": "grup1",
  "name": "Catatan Kerja",
  "folders": [
    { "id": "folder1", "name": "Rapat", "icon": "📁" }
  ],
  "items": [
    { "id": "item1", "title": "Agenda Q1", "lastModified": "2026-01-01T00:00:00" }
  ]
}
```

### 6.4 `GET /api/groups/:groupId/folders/:folderId`
**Deskripsi:** Isi folder (sub-folder + item)  
**Response:**
```json
{
  "folderId": "folder1",
  "subFolders": [...],
  "items": [...]
}
```

### 6.5 `GET /api/groups/:groupId/items/:itemId`
**Deskripsi:** Konten teks sebuah item/dokumen  
**Response:**
```json
{
  "id": "item1",
  "title": "Agenda Q1",
  "content": "...",
  "lastModified": "2026-01-01T00:00:00"
}
```

---

## 7. Keamanan

| Aspek | Implementasi |
|-------|-------------|
| Autentikasi | Query param `?password=X` wajib disertakan di setiap request |
| Brute-force | Belum ada rate limiting (v1.0); direncanakan di v1.1 |
| Scope akses | Hanya My Documents; tidak ada traversal ke direktori lain |
| Jaringan | Hanya LAN lokal; tidak diekspos ke internet |
| Data sensitif | Konten dokumen terenkripsi tidak diekspos (layanan enkripsi tetap di sisi aplikasi) |

> **PERINGATAN:** Jangan mengaktifkan MyServer di jaringan publik (misalnya hotspot umum) tanpa VPN, karena password dikirim dalam teks biasa (plain HTTP).

---

## 8. Pengalaman Pengguna (UX)

### Alur Penggunaan
1. Pengguna membuka **Pengaturan** dari menu utama
2. Menemukan entri **MyServer** dan mengetuknya
3. Di layar MyServer:
   - Mengatur **port** (opsional, default 8080)
   - Mengatur **password akses** (wajib sebelum mengaktifkan)
   - Mengetuk tombol **Aktifkan Server**
4. Layar menampilkan **URL akses** (misal `http://192.168.1.5:8080/?password=abc`)
5. Pengguna membuka URL tersebut dari browser di perangkat lain
6. Browser menampilkan daftar grup dokumen, dapat dijelajahi secara interaktif

### Komponen UI MyServer Screen
- Header dengan ikon server dan status (Berjalan / Mati)
- Badge berwarna (hijau = aktif, abu = mati)
- Form port & password
- Tombol Aktifkan / Matikan
- Tampilan URL lengkap + tombol Salin
- Bagian "Panduan Penggunaan" (petunjuk langkah demi langkah)
- Bagian "Peringatan Keamanan"

---

## 9. Rencana Rilis

| Fase | Konten | Target |
|------|--------|--------|
| v1.0 | Server dasar, Web UI HTML, auth password, semua endpoint read-only | 2026-11 |
| v1.1 | Rate limiting, tampilan QR code URL, dukungan enkripsi transport TLS | 2027-Q1 |
| v2.0 | Akses Notes & Checklist (read-only), filter berdasarkan seksi | 2027-Q2 |

---

## 10. Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
|--------|--------|----------|
| Port sudah dipakai | Server gagal start | Tampilkan pesan error dan saran ganti port |
| Jaringan tidak tersedia | IP tidak terdeteksi | Tampilkan pesan "Hubungkan ke jaringan Wi-Fi" |
| Password kosong | Akses tidak terlindungi | Validasi: wajib isi password sebelum aktifkan |
| Data terenkripsi | Konten tidak terbaca | Hanya tampilkan data yang bisa dibaca (non-encrypted) |
