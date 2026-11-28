# 09: Test Suite — MyServerService HTTP

**What to build:** Tersedia serangkaian unit/integration test otomatis yang memverifikasi seluruh perilaku HTTP `MyServerService` tanpa membutuhkan Flutter engine maupun filesystem nyata. Test menggunakan stub `StorageService` yang mengembalikan data `DocumentGroup` dummy. Semua 10 kasus uji dari Testing Decisions di SPEC tercakup, test bisa dijalankan dengan `dart test` atau `flutter test`.

**Blocked by:** 05 — REST API Folder & Item

**Status:** ready-for-agent

- [ ] Test dapat dijalankan dengan perintah `flutter test test/features/myserver/` tanpa error setup
- [ ] `startServer()` dengan password kosong → mengembalikan `false` dan `lastError` tidak null (tidak membuka port nyata)
- [ ] `startServer()` dengan config valid → mengembalikan `true` dan `isRunning == true`; tearDown memanggil `stopServer()`
- [ ] Request `GET /api/groups` tanpa password → status 401 dan body JSON berisi key `"error"`
- [ ] Request `GET /api/groups` dengan password salah → status 401
- [ ] Request `GET /api/groups` dengan password benar → status 200 dan body JSON memiliki key `"groups"` bertipe array
- [ ] Request `GET /api/groups/:id` untuk ID yang tidak ada → status 404
- [ ] Request `GET /api/groups/:id` untuk ID yang ada (dari stub) → status 200 dengan key `"folders"` dan `"items"`
- [ ] Request `GET /api/groups/:id/items/:iid` untuk item yang ada → status 200 dengan key `"content"`
- [ ] `stopServer()` → `isRunning == false`; request HTTP berikutnya ke port yang sama gagal connect (ConnectionRefused)
- [ ] Request ke endpoint tidak dikenal (misal `GET /api/xyz`) → status 404
- [ ] Grup dengan `isHidden: true` di stub tidak muncul dalam respons `GET /api/groups`
- [ ] Item dengan `isHidden: true` di stub tidak muncul dalam respons `GET /api/groups/:id`
- [ ] Setiap test yang menjalankan server menggunakan port berbeda atau menggunakan `addTearDown` untuk memanggil `stopServer()` guna menghindari konflik port antar test
