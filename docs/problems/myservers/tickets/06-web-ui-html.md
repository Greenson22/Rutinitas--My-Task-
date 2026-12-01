# 06: Web UI HTML — Navigasi Browser

**What to build:** Pengguna membuka URL server di browser dan melihat halaman beranda yang menampilkan daftar grup (di-load secara async via JavaScript). Mengklik nama grup membuka halaman daftar folder dan dokumen di dalamnya. Mengklik folder membuka isinya dengan sub-folder dan item. Mengklik item menampilkan konten dokumen secara penuh. Setiap halaman memiliki breadcrumb untuk navigasi balik. Tampilan berfungsi baik di browser mobile maupun desktop. Konten dokumen mempertahankan format aslinya (line break, spasi).

**Blocked by:** 03 — Auth Middleware & CORS

**Status:** ready-for-agent

- [x] `GET /` mengembalikan 200 dengan `Content-Type: text/html` dan dokumen HTML valid
- [x] Halaman beranda memuat daftar grup via JavaScript fetch ke `/api/groups?password=X`; jika tidak ada grup, tampil pesan "Belum ada grup dokumen"
- [x] `GET /browse/:groupId` mengembalikan halaman HTML dengan daftar folder root dan item dalam grup
- [x] `GET /browse/:groupId/folder/:fid` mengembalikan halaman HTML dengan sub-folder dan item dalam folder
- [x] `GET /browse/:groupId/item/:iid` mengembalikan halaman HTML dengan konten dokumen
- [x] Setiap halaman browse memiliki breadcrumb yang menautkan ke level di atasnya; password diteruskan dalam link breadcrumb
- [x] Halaman yang menampilkan konten item menggunakan format yang mempertahankan line break dan spasi (`white-space: pre-wrap` atau setara)
- [x] Ketika sebuah grup tidak memiliki folder maupun item, muncul pesan "Grup ini masih kosong"
- [x] Ketika sebuah folder kosong, muncul pesan "Folder ini masih kosong"
- [x] Tanggal `lastModified` setiap item ditampilkan dalam format `YYYY-MM-DD` (10 karakter pertama)
- [x] `GET /browse/:groupId` untuk groupId yang tidak ada mengembalikan 404 (bukan halaman HTML kosong)
- [x] Halaman HTML memiliki tag `<meta name="viewport">` agar bisa dirender di browser mobile
