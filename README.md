# DuelPoint — Game Duel 1v1 bergaya RIVALS (Roblox)

Framework FPS **1 vs 1 duel arena** untuk Roblox, ditulis 100% dalam Luau.
Terinspirasi genre "1v1 duel" seperti *RIVALS*, tetapi **seluruh kode, map,
senjata, UI, dan audio dibuat orisinal** — tidak ada aset atau kode milik game
lain, dan **bukan cheat/exploit**: ini game sendiri yang bisa kamu jalankan di
Roblox Studio.

> ⚠️ Catatan penting: script ini **tidak** memodifikasi game RIVALS milik orang
> lain. Ia membangun game duel sendiri dengan aturan dan gameplay serupa. Itu
> cara satu-satunya yang legal dan aman untuk Roblox.

---

## Fitur

| Sistem | Detail |
| --- | --- |
| **Duel 1v1 otomatis** | Dua pemain di server otomatis diadu. Pemain lain jadi penonton. |
| **12 ronde + timer** | State machine `Lobby → Starting → Active → RoundEnd → MatchEnd`, 120 detik/ronde. |
| **Server-authoritative** | Semua damage dihitung server: falloff jarak, hitbox, headshot, anti double-hit, validasi sudut & jarak. |
| **4 senjata** | Pistol gratis, SMG, Rifle (menembus dinding tipis), Shotgun 7 peluru. Stat & harga bisa di-tune di `Config.luau`. |
| **Upgrade per ronde** | Kevlar (HP), amunisi ekstra, stim (speed), jump boots. |
| **Ekonomi** | Uang awal + hadiah menang/kalah ronde + bonus kill. Toko otomatis terbuka saat jeda. |
| **Rangking & progres** | Rating (menang +25, kalah +5), tier Bronze → Rivals, disimpan via DataStore (fallback memori di Studio). |
| **Viewmodel kamera-orang-pertama** | Model senjata prosedural dengan bob, sway, recoil, ADS, animasi reload, kilatan muzzle, casing. |
| **HUD lengkap** | Skor + timer, pips ronde, crosshair dinamis, health bar, amunisi, minimap, hitmarker, popup damage, kill feed, notifikasi. |
| **Menu & toko UI** | Menu lobby dengan profil + papan peringkat live, toko Armory, ringkasan akhir match. |
| **Map otomatis** | Arena 150×150 dengan cover, menara, catwalk, platform sudut, ramp, dan pencahayaan — dibangun via kode. |
| **Audio prosedural** | Suara tembakan/reload/hitmarker memakai aset suara bawaan Roblox (tanpa upload aset). |
| **Tes & bundler** | `tools/build.py` (single-file build), `tools/check.py`, unit test Luau di `tests/`. |

---

## Tanpa Roblox Studio? (Android)

Kamu **tidak perlu Studio** untuk menjalankan DuelPoint. Pakai jalur otomatis
GitHub Actions → Roblox Open Cloud:

1. Buat experience kosong di [create.roblox.com](https://create.roblox.com)
   (bisa dari browser HP), catat **Universe ID** & **Place ID**.
2. Buat **API Key Open Cloud** dengan scope `universe-places` (Write).
3. Simpan sebagai GitHub Secrets: `ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`,
   `ROBLOX_PLACE_ID`.
4. Tab **Actions** → **Build & Publish DuelPoint** → **Run workflow**.
5. Mainkan lewat aplikasi **Roblox di HP**. Sendirian? **SPARBOT** otomatis
   muncul sebagai lawan latihan.

Panduan langkah demi langkah: [`docs/PUBLISH-TANPA-STUDIO.md`](docs/PUBLISH-TANPA-STUDIO.md).

### Mode senyap (tanpa logger)

```lua
Config.DEBUG.Silent = true   -- matikan semua print/warn DuelPoint
Config.DEBUG.ShowHitRejections = false
```

Semua log proyek melewati modul `Log.luau`, jadi satu saklar mematikan
seluruhnya — tidak ada jejak di Output.

### Batasan (baca ini)

| Permintaan | Status |
| --- | --- |
| Game duel 1v1 sendiri, publish & main di Android | ✅ Didukung (jalur Open Cloud) |
| Cheat / mod / reverse-engineer **RIVALS** (game orang lain) | ❌ Tidak dibuat — melanggar ToS Roblox & AUP GitHub |
| Upload APK modding RIVALS ke GitHub Releases | ❌ Tidak didukung — repo bisa di-takedown |
| Upload APK buatanmu sendiri | ⚠️ Boleh secara teknis, tapi APK bukan cara menjalankan game Roblox |

## Mulai cepat (2 menit)

### Cara A — Single-file (paling mudah, tanpa Rojo)

1. Buka [Roblox Studio](https://create.roblox.com) → **Baseplate** baru.
2. Buka `dist/DuelPoint_Server.server.luau` → **copy semua isinya**.
3. Di Explorer: `ServerScriptService` → **+** → **Script** → beri nama `DuelPointServer`
   → tempel isi file tadi.
4. Buka `dist/DuelPoint_Client.client.luau` → copy.
5. Di Explorer: `StarterPlayer` → `StarterPlayerScripts` → **+** → **LocalScript**
   → beri nama `DuelPointClient` → tempel.
6. **Test** → tab **Clients and Servers** → set **Players = 2** → **Start**.
7. Tekan **CARI LAWAN** di layar lobby. Duel mulai otomatis.

> Kenapa harus 2 pemain? Mode 1v1 butuh dua pemain. Di Studio, gunakan
> *Test → Clients and Servers* dengan 2 client. Bisa juga publish game dan main
> berdua.

### Cara B — Rojo (untuk pengembangan)

```bash
# pasang Rojo (https://rojo.space)
rojo serve
```

Lalu di Studio jalankan plugin Rojo → Connect. Struktur yang dibuat:

```
ReplicatedStorage/DuelPoint/{Config, Net, Util, WeaponPhysics, Types}
ServerScriptService/DuelPoint/{Main, DuelService, CombatService, Loadout, ...}
StarterPlayerScripts/DuelPoint/{Main, WeaponController, HUD, UI/*, ...}
```

Lihat panduan lengkap di [`docs/INSTALASI.md`](docs/INSTALASI.md).

---

## Kontrol

| Tombol | Aksi |
| --- | --- |
| **WASD / Space** | Gerak & lompat (normal Roblox) |
| **Klik kiri** | Tembak (tahan untuk senjata otomatis) |
| **Q** | Bidik / ADS (zoom FOV) |
| **R** | Reload |
| **Shift** | Sprint (viewmodel miring, akurasi turun) |
| **M** | Buka/tutup Armory saat jeda ronde |
| **Mouse** | Arahkan kamera |

Detail lengkap: [`docs/KONTROL.md`](docs/KONTROL.md).

---

## Struktur proyek

```
src/
├─ shared/DuelPoint/        # dipakai server & client
│  ├─ Config.luau           # semua angka yang bisa di-tune
│  ├─ Net.luau              # wrapper RemoteEvent/RemoteFunction
│  ├─ Util.luau             # helper math/string/tabel
│  ├─ WeaponPhysics.luau    # damage falloff, hit group, validasi hit
│  └─ Types.luau            # tipe payload remote
├─ server/DuelPoint/
│  ├─ Main.server.luau      # entry point server
│  ├─ DuelService.luau      # alur match & ronde
│  ├─ CombatService.luau    # server-authoritative damage
│  ├─ Loadout.luau          # uang, senjata, upgrade
│  ├─ ProfileStore.luau     # DataStore rating & statistik
│  ├─ MapBuilder.luau       # arena prosedural
│  └─ Game/
│     ├─ RoundMachine.luau  # state machine ronde (murni, bisa dites)
│     ├─ SpawnManager.luau  # spawn & teleport
│     └─ Effects.luau       # part effect server
└─ client/DuelPoint/
   ├─ Main.client.luau      # entry point client
   ├─ WeaponController.luau # input, raycast, recoil, efek
   ├─ Viewmodels.luau       # model senjata orang pertama
   ├─ CameraController.luau # recoil & shake kamera
   ├─ WeaponState.luau      # salinan loadout di client
   ├─ Audio.luau            # audio prosedural
   ├─ MatchSummaryUI.luau   # overlay hasil akhir
   └─ UI/
      ├─ Theme.luau         # token desain & builder UI
      ├─ HUD.luau           # HUD in-game
      ├─ StoreUI.luau       # toko Armory
      └─ MainMenu.luau      # menu lobby & papan peringkat
tools/
├─ build.py                 # bundler single-file + project Rojo
└─ check.py                 # cek require/remote/sintaks
tests/
├─ round_machine_test.luau
├─ weapon_physics_test.luau
└─ mock/                    # mock Roblox + salinan modul murni
dist/                       # hasil build (siap tempel)
docs/                       # dokumentasi
```

---

## Kustomisasi cepat

Semua angka ada di `src/shared/DuelPoint/Config.luau` (atau cari di bundle
`-- ==== modul: Config`).

```lua
Config.ROUND_TIME = 120        -- durasi ronde (detik)
Config.MAX_ROUNDS = 12         -- jumlah ronde per match
Config.ECONOMY.StartCash = 800 -- uang awal
Config.ECONOMY.RoundWinReward = 300
Config.DUEL.MaxHealth = 100
```

Menambah senjata baru: duplikat salah satu entri `Config.WEAPONS`, beri `Id`
unik, lalu tambahkan builder viewmodel di `Viewmodels.luau`
(`BUILDERS[def.ViewModel]`) atau pakai salah satu dari `Pistol/SMG/Rifle/Shotgun`.

Menyesuaikan map: `src/server/DuelPoint/MapBuilder.luau` (fungsi
`buildFloor`, `buildCover`, `buildTower`, dst.).

### Saldo awal mengikuti rating

`Loadout.computeStartCash(rating)` memberi bonus `rating × 2` (maks sebesar
`StartCash`), jadi pemain lama tidak memulai dari nol.

---

## Build & verifikasi

```bash
# 1. Hasilkan bundle single-file
python3 tools/build.py
#    -> dist/DuelPoint_Server.server.luau
#    -> dist/DuelPoint_Client.client.luau
#    -> default.project.json

# 2. Cek require, remote, dan kompilasi Luau
#    (butuh node; sekali: cd tools/nodecheck && npm install)
python3 tools/check.py

# 3. Jalankan unit test logika (butuh node + tools/nodecheck/node_modules)
cd tools/nodecheck
node test-runner.mjs ../../tests/round_machine_test.luau
node test-runner.mjs ../../tests/weapon_physics_test.luau
cd ../..
```

Test saat ini: **11 test state machine + 23 test damage/util = 34 test**, semua
lulus dengan Luau asli (v739) lewat `@luau-rs/luau`.

---

## Arsitektur & keamanan

- **Server otoritatif.** Client hanya melaporkan *part mana* yang terkena dan
  *di mana*. Server menghitung damage dari jarak, bagian tubuh, dan data senjata
  resmi. Klien tidak pernah mengirim angka damage.
- **Anti-cheat dasar.** Rate limit tembakan (40/detik), validasi sudut pandang
  (cos ≥ 0,57), jarak maksimum, cek amunisi server, dan anti double-hit per part.
- **Tidak ada dependency eksternal.** Semua remote dibuat otomatis, semua UI
  dibuat lewat kode, map prosedural.
- **DataStore opsional.** Di Studio tanpa API Services, profil disimpan di
  memori (game tetap jalan). Di published game, rating & statistik tersimpan.

Penjelasan lengkap: [`docs/ARSITEKTUR.md`](docs/ARSITEKTUR.md).

---

## Dokumen lain

- [`docs/INSTALASI.md`](docs/INSTALASI.md) — pemasangan detail, Rojo, troubleshooting.
- [`docs/KONTROL.md`](docs/KONTROL.md) — kontrol, mekanik senjata, ekonomi, tips.
- [`docs/ARSITEKTUR.md`](docs/ARSITEKTUR.md) — desain sistem, model data, keamanan.
- [`docs/CARA-KERJA.md`](docs/CARA-KERJA.md) — matching, penonton, disconnect.

---

## Lisensi

MIT — bebas dipakai, dimodifikasi, dan dipublikasikan. Lihat [`LICENSE`](LICENSE).
