# 04: REST API — Grup & Filter isHidden

**What to build:** Developer atau aplikasi lain memanggil `GET /api/groups` dan mendapatkan daftar semua grup My Documents yang tidak disembunyikan dalam format JSON. Memanggil `GET /api/groups/:id` memberikan detail satu grup beserta daftar folder root-nya dan semua item yang tidak disembunyikan. Grup dan item dengan flag `isHidden: true` tidak pernah muncul dalam respons API manapun.

**Blocked by:** 03 — Auth Middleware & CORS

**Status:** ready-for-agent

- [ ] `GET /api/groups` mengembalikan 200 dengan body `{"groups": [...]}` ketika ada grup
- [ ] `GET /api/groups` mengembalikan 200 dengan `{"groups": []}` ketika tidak ada grup (bukan error)
- [ ] Setiap objek grup dalam array berisi field: `id`, `name`, `icon`, `section`
- [ ] Grup dengan `isHidden: true` tidak muncul dalam daftar `groups`
- [ ] `GET /api/groups/:id` yang ada mengembalikan 200 dengan field `id`, `name`, `icon`, `section`, `folders`, `items`
- [ ] Field `folders` hanya berisi folder dengan `parentId == null` (folder root)
- [ ] Field `items` berisi semua item dari semua seksi dalam grup; item dengan `isHidden: true` tidak termasuk
- [ ] `GET /api/groups/:id` yang tidak ada mengembalikan 404 dengan body JSON `{"error": "..."}`
- [ ] File JSON grup yang gagal di-parse (misalnya terenkripsi) di-skip senyap — tidak menyebabkan 500 pada endpoint `GET /api/groups`
