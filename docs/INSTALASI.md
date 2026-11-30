# Instalasi DuelPoint

Dokumen ini menjelaskan tiga cara memasang DuelPoint ke Roblox Studio, dari
yang paling cepat sampai yang paling fleksibel untuk pengembangan.

---

## Prasyarat

- **Roblox Studio** versi terbaru (2024+).
- Untuk pengujian duel: **2 pemain** — gunakan *Test → Clients and Servers*.
- *(Opsional)* **Python 3.10+** untuk build ulang bundle.
- *(Opsional)* **Node.js 18+** untuk kompilasi Luau & unit test.
- *(Opsional)* **Rojo** ([rojo.space](https://rojo.space)) untuk sync folder.

---

## Cara 1 — Bundle single-file (direkomendasikan untuk mencoba)

### Langkah

1. **Siapkan place**
   - Buka Roblox Studio, buat **Baseplate** baru.
   - Hapus `Baseplate` bawaan bila mau (tidak wajib — arena dibangun otomatis).

2. **Pasang server**
   - Buka `dist/DuelPoint_Server.server.luau` di editor teks, **Ctrl+A**, **Ctrl+C**.
   - Di Studio, pada panel **Explorer**:
     `ServerScriptService` → klik kanan → **Insert Object** → **Script**.
   - Rename jadi `DuelPointServer`, lalu **tempel** isi file ke editor skrip.

3. **Pasang client**
   - Buka `dist/DuelPoint_Client.client.luau`, copy semuanya.
   - Di Explorer:
     `StarterPlayer` → `StarterPlayerScripts` → klik kanan → **Insert Object** → **LocalScript**.
   - Rename jadi `DuelPointClient`, lalu **tempel**.

4. **Uji dengan 2 pemain**
   - Menu **Test** → tab **Clients and Servers**.
   - Atur **Players = 2**, lalu **Start**.
   - Dua jendela klien muncul. Pada masing-masing klik **CARI LAWAN** di layar lobby.
   - Duel otomatis dimulai: ronde 1 diawali banner **BERSIAP**, lalu **MULAI!**

5. **Selesai.** Semua map, senjata, HUD, toko, dan UI dibuat oleh kode.

### Catatan penting

- **Jangan menaruh script server di `ReplicatedStorage`/`StarterPlayer`** — harus
  `ServerScriptService`.
- **Jangan menaruh script client di `ServerScriptService`** — harus
  `StarterPlayerScripts` (atau `StarterGui`).
- Nama instance skrip **tidak** harus persis, yang penting jenisnya (Script vs
  LocalScript) dan lokasinya.

---

## Cara 2 — Rojo (untuk pengembangan)

Rojo menyinkronkan folder `src/` langsung ke Studio sebagai instance asli,
sehingga `require(script.Parent.X)` berjalan seperti proyek normal dan tidak perlu
build ulang setiap kali mengubah kode.

### 1. Pasang Rojo

```bash
# opsi A: cargo
cargo install rojo

# opsi B: unduh binary dari https://github.com/rojo-rbx/rojo/releases
```

### 2. Jalankan server Rojo

Dari root repo:

```bash
rojo serve
```

### 3. Hubungkan dari Studio

- Pasang plugin Rojo (dari rilis GitHub atau Marketplace "Rojo").
- Buka **Baseplate** baru → klik plugin Rojo → **Connect**.
- Rojo membuat struktur berikut:

```
ReplicatedStorage
└─ DuelPoint
   ├─ Config (ModuleScript)
   ├─ Net
   ├─ Util
   ├─ WeaponPhysics
   ├─ Types
   └─ ...
ServerScriptService
└─ DuelPoint
   ├─ Main (Script)
   ├─ DuelService
   ├─ CombatService
   ├─ Loadout
   ├─ ProfileStore
   ├─ MapBuilder
   └─ Game/
      ├─ RoundMachine
      ├─ SpawnManager
      └─ Effects
StarterPlayer
└─ StarterPlayerScripts
   └─ DuelPoint
      ├─ Main (LocalScript)
      ├─ WeaponController
      ├─ Viewmodels
      ├─ CameraController
      ├─ WeaponState
      ├─ Audio
      ├─ MatchSummaryUI
      └─ UI/
         ├─ Theme
         ├─ HUD
         ├─ StoreUI
         └─ MainMenu
```

### 4. Mode Rojo vs bundle

`Main.server.luau` dan `Main.client.luau` mendeteksi mode secara otomatis:

- **Rojo** → penanda `___bundled` tidak ada → `require()` dari folder asli.
- **Bundle** → `tools/build.py` menyisipkan `local ___bundled = true` → memakai
  loader modul tertanam.

Tidak ada perubahan kode yang perlu dilakukan saat berpindah mode.

---

## Cara 3 — Build ulang bundle setelah mengubah source

```bash
python3 tools/build.py
```

Output:

| File | Tujuan |
| --- | --- |
| `dist/DuelPoint_Server.server.luau` | Script di `ServerScriptService` |
| `dist/DuelPoint_Client.client.luau` | LocalScript di `StarterPlayerScripts` |
| `default.project.json` | Konfigurasi Rojo (dibuat ulang) |

Verifikasi sebelum menempel:

```bash
# kompilasi semua file .luau dengan Luau asli (butuh Node)
python3 tools/check.py

# unit test logika murni
cd tools/nodecheck
node test-runner.mjs ../../tests/round_machine_test.luau
node test-runner.mjs ../../tests/weapon_physics_test.luau
```

---

## Pengaturan yang disarankan di Studio

| Setting | Nilai | Di mana |
| --- | --- | --- |
| `Workspace.StreamingEnabled` | **Off** (arena kecil, tidak perlu) | Workspace → Properties |
| `Workspace.FilteringEnabled` | **On** (default modern) | Workspace |
| `StarterPlayer.CharacterWalkSpeed` | biarkan default | — |
| `Players.CharacterAutoLoads` | biarkan default | — |
| `Lighting.Technology` | **Future** (opsional, neon lebih bagus) | Lighting |

### DataStore (opsional, untuk rating permanen)

Rating & statistik memakai `DataStoreService`. Agar tersimpan:

1. **Game Settings → Security → Enable Studio Access to API Services** → **On**
   (hanya perlu di Studio).
2. Publish game (DataStore tidak berjalan di place yang belum dipublish).

Tanpa langkah ini, game tetap jalan: profil disimpan di memori selama server
hidup (ada peringatan di Output).

---

## Troubleshooting

| Gejala | Penyebab & solusi |
| --- | --- |
| Dunia kosong, tidak ada arena | `Main.server` tidak jalan. Cek Output: apakah `DuelPointServer` ada di `ServerScriptService` dan tidak error. |
| "DuelPoint gagal start" | Panel merah muncul. Buka **View → Output**, baca error pertama. Biasanya modul tidak lengkap. |
| HUD tidak muncul | `DuelPointClient` tidak ada di `StarterPlayerScripts`, atau bukan LocalScript. |
| Menu tidak hilang saat duel | State tidak tersinkron. Tekan **P** (debug) atau tunggu 2 detik; server mengirim snapshot berkala. |
| Tidak bisa menembak | Pastikan ronde sudah **MULAI!** — selama *BERSIAP* pemain dibekukan dan combat nonaktif. |
| Damage tidak masuk | Cek `Config.HUD.ShowDebug = true`; Output akan memberi alasan penolakan hit. |
| Match tidak mulai | Butuh 2 pemain. Di Studio: Test → Clients and Servers → 2 players. |
| DataStore error di Studio | Normal bila API Services dimatikan; progres hanya disimpan di memori. |
| Semua pemain spawn di lobby | Normal. Pemain dipindah ke arena saat ronde dimulai. |

---

## Menghapus DuelPoint

Hapus dua instance skrip (`DuelPointServer`, `DuelPointClient`) dan folder
`Workspace/DuelArena`. Remote di `ReplicatedStorage/DuelPointRemotes` dan folder
`ReplicatedStorage/DuelPoint` (mode Rojo) juga bisa dihapus.

Tidak ada aset yang di-upload maupun perubahan `Lighting` yang permanen selain
efek yang dipasang saat runtime (`MapBuilder.setupLighting()`).
