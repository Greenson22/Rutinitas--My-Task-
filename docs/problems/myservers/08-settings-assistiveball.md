# 08: Settings & AssistiveBall Entry

**What to build:** Pengguna membuka Pengaturan dan menemukan entri "MyServer" di bawah bagian "Jaringan & Akses". Mengetuk entri tersebut menutup dialog Pengaturan dan membuka halaman MyServerScreen. Ketika sudah berada di halaman MyServer, pengguna dapat men-pin halaman ini ke Bola Bantuan (AssistiveBall) untuk teleport cepat di sesi berikutnya.

**Blocked by:** 07 — MyServerScreen UI & State

**Status:** ready-for-agent

- [ ] Entri "MyServer" muncul di `SettingsDialog` di bawah header "Jaringan & Akses"
- [ ] Entri menampilkan ikon `dns_rounded`, judul "MyServer", dan subtitle singkat tentang fungsinya
- [ ] Mengetuk entri menutup `SettingsDialog` (Navigator.pop) lalu membuka `MyServerScreen` via `Navigator.push`
- [ ] `MyServerScreen` dibuka dengan `RouteSettings(name: 'MyServer')` agar terdaftar di `AssistiveBallNavigatorObserver`
- [ ] Saat `MyServerScreen` dibuka, `AssistiveBallService.currentPage` diperbarui ke item dengan id `'myserver_screen'` dan title `'MyServer'`
- [ ] Route builder bertipe `'myserver'` terdaftar di `AssistiveBallService` sehingga tombol teleport di Bola Bantuan bisa membuka kembali `MyServerScreen`
- [ ] Men-pin halaman MyServer dari menu Bola Bantuan dan lalu menekan item pin tersebut berhasil membuka kembali `MyServerScreen`
- [ ] Menutup dan membuka kembali aplikasi: pin MyServer di Bola Bantuan masih ada (persisten via SharedPreferences)
