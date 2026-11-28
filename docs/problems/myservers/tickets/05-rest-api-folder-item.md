# 05: REST API — Folder & Item

**What to build:** Developer memanggil `GET /api/groups/:id/folders/:fid` dan mendapatkan daftar sub-folder langsung di bawah folder tersebut beserta item-item di dalamnya. Memanggil `GET /api/groups/:id/items/:iid` mengembalikan konten teks penuh dokumen. Keduanya mengembalikan 404 jika grup atau resource tidak ditemukan, dan 401 jika password salah (ditangani oleh middleware).

**Blocked by:** 04 — REST API Grup & Filter isHidden

**Status:** ready-for-agent

- [ ] `GET /api/groups/:id/folders/:fid` yang ada mengembalikan 200 dengan field `folderId`, `folderName`, `subFolders`, `items`
- [ ] `subFolders` hanya berisi folder yang `parentId == folderId` (satu level di bawah)
- [ ] `GET /api/groups/:id/folders/:fid` untuk groupId yang tidak ada mengembalikan 404
- [ ] `GET /api/groups/:id/folders/:fid` untuk folderId yang tidak ada (tapi groupId ada) mengembalikan 404
- [ ] `GET /api/groups/:id/items/:iid` yang ada mengembalikan 200 dengan field `id`, `title`, `content`, `lastModified`
- [ ] `GET /api/groups/:id/items/:iid` untuk groupId yang tidak ada mengembalikan 404
- [ ] `GET /api/groups/:id/items/:iid` untuk itemId yang tidak ada (tapi groupId ada) mengembalikan 404
- [ ] Request ke endpoint yang tidak cocok dengan pola manapun (misal `/api/unknown`) mengembalikan 404 JSON
- [ ] Item dengan `isHidden: true` tidak muncul di field `items` pada respons folder
