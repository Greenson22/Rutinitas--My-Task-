# Pembaruan

- **Checklist Detail (Multi-Halaman):**
  - Memperbaiki bug item baru tidak tersimpan setelah menambah atau menghapus halaman daftar item dengan menjaga sinkronisasi referensi `itemPages` dan `subMateri`.
  - Memperbaiki status ekspansi default (*Anak Terbuka*) agar langsung diterapkan saat checklist multi-halaman pertama kali dibuka.
  - Memindahkan aksi **Tambah Sub-Materi Baru**, **Tambah dari Clipboard**, dan **Import dari JSON** ke menu titik tiga (**Opsi Halaman Daftar Item**), menggunakan `BasePopupDialog` untuk dialog tambah sub-materi baru, tambah anak, serta ubah ke tipe progres/hitung mundur, dan menggunakan `ConfirmDialog` untuk dialog hapus sub-materi serta reset progress (tema kuning).
  - Mengubah pemindahan item pada mode edit (ditahan untuk masuk mode edit) dari panah atas/bawah menjadi seret (*drag-and-drop*) dengan ikon seret di paling kiri, termasuk untuk parent dan item pada mode Monitor.
  - Memperbaiki mode Monitor: menampilkan kotak centang saat mode edit untuk pindah/hapus massal, membatasi tujuan pindah kotak list hanya ke tipe Monitor, menampilkan hanya Root dan parent pada pindah posisi internal, serta mendukung tombol Buka/Tutup Semua untuk parent monitor.
- **Riwayat Daily Tracker (Grafik Batang):**
  - Mengurutkan segmen warna stacked bar secara alfabetis (`A–Z`) beserta anak-anaknya di dalam parent agar warna setiap bar konsisten.
  - Menyeragamkan UI: edit entry menggunakan `BasePopupDialog` dengan tampilan kartu lebih rapi serta auto-penuh nilai `progress`/`countdown` saat dicentang, menu AppBar dan menu tahan baris menggunakan `AppPopupMenu`, serta konfirmasi hapus entry dan hapus semua riwayat menggunakan `ConfirmDialog`.
- **Jurnal Aktivitas (Statistik):**
  - Menggunakan warna deterministik berbasis kombinasi huruf nama tugas agar warna bar konsisten.
  - Menambahkan filter interaktif legenda (termasuk opsi `All`), persentase kehadiran, dan grafik garis durasi per tugas.
