# Panduan Proyek & Struktur File Utama (Rutinitasku)

Dokumen ini menjadi referensi utama bagi AI agent saat membaca, menambah, atau memodifikasi kode di proyek **Rutinitasku**.

## 1. Struktur Direktori Utama

- `lib/core/` — Komponen inti, layanan bersama, dan widget reusable lintas fitur.
  - `lib/core/presentation/widgets/` — Kumpulan widget UI standar yang wajib dipakai ulang.
- `lib/features/` — Fitur-fitur utama aplikasi:
  - `checklist/` — Manajemen checklist, seksi, grup, dan daily tracker.
  - `documents/` — Manajemen grup dokumen, sub-folder, dan berkas fisik.
  - `multimedia/` — Penampil internal gambar, pemutar audio, dan penampil PDF (`MultimediaOpenerService`).
  - `notes/` — Manajemen catatan teks/tabel dan sub-folder (`MyNotes`).

## 2. Aturan Pemindahan (Move) & Dialog Konfirmasi

- **WAJIB** menggunakan `MoveTargetPickerDialog` (`lib/core/presentation/widgets/move_target_picker_dialog.dart`) untuk dialog pemilihan tujuan pemindahan (item, seksi, grup, atau folder) agar tampilan seragam di seluruh aplikasi:
  - `MoveTargetPickerDialog.showSingleLevel(...)` — Untuk daftar tujuan 1 tingkat (contoh: Pindah ke Seksi).
  - `MoveTargetPickerDialog.showGrouped(...)` — Untuk daftar tujuan 2 tingkat Seksi → Item (contoh: Pindah ke Grup Lain).
- **WAJIB** menggunakan `ConfirmDialog` (`lib/core/presentation/widgets/confirm_dialog.dart`) untuk dialog konfirmasi aksi (seperti hapus item, hapus folder, dll.) agar konsisten menggunakan template `BasePopupDialog`:
  - `ConfirmDialog.show(...)` — Mengembalikan `Future<bool>`.
- **WAJIB** menggunakan `DocumentTargetPickerDialog` (`lib/core/presentation/widgets/document_target_picker_dialog.dart`) untuk memilih Group, Folder, atau Berkas dari **My Documents**:
  - `DocumentTargetPickerDialog.show(context)` — Mengembalikan `Future<DocumentFileSelection?>`.
- **WAJIB** menggunakan `AppPopupMenuButton` / `AppPopupMenuHelper` (`lib/core/presentation/widgets/app_popup_menu.dart`) untuk menu opsi popup (`PopupMenuButton` / `PopupMenuEntry`) agar tampilan ikon, divider, dan tipografi menu seragam di seluruh fitur.
- **WAJIB** menggunakan `RawJsonEditorDialog` (`lib/core/presentation/widgets/raw_json_editor_dialog.dart`) untuk dialog pengeditan Raw JSON lintas fitur agar pewarnaan sintaks, validasi JSON langsung, dan format otomatis seragam:
  - `RawJsonEditorDialog.show(context, initialJson: ...)` — Mengembalikan `Future<String?>`.
- **WAJIB** menggunakan `MoveProgressDialog` (`lib/core/presentation/widgets/move_progress_dialog.dart`) untuk menampilkan progres pemindahan banyak item/berkas secara animatif lintas fitur:
  - `MoveProgressDialog.run<T>(context: ..., items: ..., itemLabelBuilder: ..., onMoveItem: ...)` — Mengembalikan `Future<bool>`.

## 3. Daftar Widget Core (`lib/core/presentation/widgets/`)

| File | Keterangan |
| :--- | :--- |
| `app_popup_menu.dart` | Template tombol dan daftar item menu popup (`PopupMenuButton` / `PopupMenuEntry`) yang reusable. |
| `document_target_picker_dialog.dart` | Dialog penjelajah hierarkis Group → Folder → Berkas My Documents yang reusable. |
| `confirm_dialog.dart` | Dialog konfirmasi standar yang reusable berbasis `BasePopupDialog`. |
| `move_target_picker_dialog.dart` | Dialog pemilih tujuan pemindahan yang reusable (mendukung mode 1 tingkat & 2 tingkat). |
| `move_progress_dialog.dart` | Dialog progres pemindahan banyak item/berkas dengan animasi progress bar dan transisi nama item. |
| `base_popup_dialog.dart` | Kerangka dasar popup dialog dengan header berwarna dan sudut membulat standar. |
| `raw_json_editor_dialog.dart` | Dialog editor Raw JSON reusable dengan syntax highlighting berwarna, validasi langsung, dan format otomatis. |
| `base_detail_list_screen.dart` | Kerangka layar daftar detail (search, multi-select, sort, FAB tambah, dan `headerWidget`). |
| `base_detail_app_bar.dart` | AppBar standar untuk halaman detail fitur. |
| `grouped_section_layout.dart` | Layout untuk menampilkan daftar grup yang dikelompokkan berdasarkan seksi. |
| `interactive_section_header.dart` | Header seksi interaktif (collapse/expand, tambah grup, menu seksi). |
| `interactive_grid_card.dart` | Kartu grid interaktif untuk menampilkan item/grup di halaman utama fitur. |
| `universal_empty_state.dart` | Tampilan standar saat daftar/grup masih kosong beserta tombol aksi utama. |
| `adaptive_banner_ad.dart` | Widget banner iklan adaptif di bagian bawah layar. |
| `ad_notice_dialog.dart` | Dialog pemberitahuan terkait iklan saat startup. |
| `settings_dialog.dart` | Dialog pengaturan aplikasi (direktori penyimpanan, enkripsi, tampilan, dan pembukaan file multimedia). |
| `drawer_menu.dart` | Menu navigasi samping (drawer) utama aplikasi. |
| `task_master_entry.dart` | Komponen entri untuk fitur Task Master. |
| `widgets.dart` | Barrel file untuk mengekspor widget-widget core. |
