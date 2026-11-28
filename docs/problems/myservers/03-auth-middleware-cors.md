# 03: Auth Middleware & CORS

**What to build:** Setiap request HTTP ke server yang tidak menyertakan password yang benar langsung ditolak dengan status 401 dan body JSON berisi pesan error. Password dapat dikirim via query parameter `?password=X` atau header `Authorization: Bearer X`. Request OPTIONS (preflight CORS) diteruskan tanpa pengecekan password. Semua respons menyertakan header CORS `Access-Control-Allow-Origin: *` agar bisa dikonsumsi dari aplikasi web di browser.

**Blocked by:** 02 — Lifecycle Server

**Status:** ready-for-agent

- [ ] Request tanpa `?password` dan tanpa header `Authorization` → respons 401 dengan body `{"error": "..."}` (Content-Type: application/json)
- [ ] Request dengan `?password=salah` → respons 401
- [ ] Request dengan `Authorization: Bearer salah` → respons 401
- [ ] Request dengan `?password=BENAR` → diteruskan ke handler (bukan 401)
- [ ] Request dengan `Authorization: Bearer BENAR` → diteruskan ke handler (bukan 401)
- [ ] Request OPTIONS diteruskan tanpa pengecekan password (mendukung CORS preflight)
- [ ] Semua respons (200, 401, 404) menyertakan header `Access-Control-Allow-Origin: *`
- [ ] Semua respons menyertakan header `Access-Control-Allow-Methods: GET, OPTIONS`
- [ ] Query param `?password` diprioritaskan jika keduanya hadir sekaligus
