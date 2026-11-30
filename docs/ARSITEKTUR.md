# Arsitektur DuelPoint

Dokumen ini menjelaskan bagaimana sistem bekerja, mengapa dipisah seperti ini,
dan di mana harus menyentuh kode untuk kebutuhan umum.

---

## 1. Prinsip desain

1. **Server otoritatif.** Semua keputusan yang memengaruhi hasil permainan
   (damage, kill, ronde, uang) dihitung server. Client hanya memberi *input* dan
   *petunjuk* (mis. "aku melihat part ini terkena").
2. **Logika murni dipisah dari engine.** `RoundMachine`, `WeaponPhysics`, dan
   `Util` tidak menyentuh `Player`/`Instance` sehingga bisa dites di luar Roblox.
3. **Tanpa dependency.** Tidak ada library pihak ketiga; remote, UI, map, audio
   semuanya dibuat lewat kode.
4. **Satu sumber angka.** Hampir semua tuning ada di `Config.luau`; damage HUD &
   damage server memakai fungsi yang sama (`WeaponPhysics`).

---

## 2. Peta modul

```
                      ┌──────────────────────────┐
                      │  shared/DuelPoint        │
                      │  Config · Net · Util     │
                      │  WeaponPhysics · Types   │
                      └───────────┬──────────────┘
                                  │ require
        ┌─────────────────────────┴─────────────────────────┐
        │                                                   │
 ┌──────▼──────────────┐                          ┌─────────▼────────────┐
 │ Server              │                          │ Client               │
 │ DuelService         │  RemoteEvent/Function    │ Main.client          │
 │  ├─ RoundMachine    │ ◄══════════════════════► │  ├─ WeaponController │
 │  ├─ CombatService   │                          │  │   ├─ Viewmodels   │
 │  ├─ Loadout         │                          │  │   ├─ CameraCtl    │
 │  ├─ ProfileStore    │                          │  │   └─ Audio        │
 │  ├─ MapBuilder      │                          │  ├─ WeaponState      │
 │  └─ SpawnManager    │                          │  └─ UI (HUD, Store,  │
 │     Effects         │                          │      MainMenu, Sum)  │
 └─────────────────────┘                          └──────────────────────┘
```

### Server

| Modul | Tanggung jawab |
| --- | --- |
| `Main.server` | Entry point: menentukan mode Rojo/bundle, memanggil `DuelService.setup()`, menampilkan pesan error bila gagal. |
| `DuelService` | Orkestrasi match: auto-start 2 pemain, ronde, skor, reward, kirim state, handler remote, finalisasi match. |
| `CombatService` | Amunisi server, reload, validasi & penerapan damage, feedback ke kedua pemain. |
| `Loadout` | Uang, senjata aktif, senjata dimiliki, level utilitas, turunan stat (HP/mag/speed). |
| `ProfileStore` | DataStore profil (rating, match, kill, dll.) + fallback memori; autosave. |
| `MapBuilder` | Arena prosedural: lantai, border, cover, menara, catwalk, platform, spawn, lighting. |
| `Game/RoundMachine` | State machine ronde murni (tanpa Player). |
| `Game/SpawnManager` | CFrame spawn, teleport, freeze/unfreeze, efek spawn. |
| `Game/Effects` | Part efek singkat (ring kemenangan, burst kill, tracer, dust). |

### Client

| Modul | Tanggung jawab |
| --- | --- |
| `Main.client` | Entry point: setup UI, audio, senjata; binding remote; update visibilitas HUD/toko. |
| `WeaponController` | Input tembak/ADS/reload/sprint, raycast lokal, efek, laporan hit ke server, recoil. |
| `Viewmodels` | Membuat model senjata orang pertama secara prosedural + weld. |
| `CameraController` | Recoil & shake kamera (diterapkan setelah PlayerModule). |
| `WeaponState` | Salinan loadout & amunisi di client; event perubahan untuk HUD/toko. |
| `Audio` | Audio prosedural (aset bawaan Roblox), profil suara per senjata. |
| `UI/Theme` | Token desain (warna, font, corner, stroke, builder). |
| `UI/HUD` | HUD in-game: skor, timer, pips, crosshair, health, ammo, minimap, banner, feed. |
| `UI/StoreUI` | Toko Armory: kartu senjata, upgrade utilitas, kontrol. |
| `UI/MainMenu` | Lobby: profil, tier, papan peringkat, tombol cari lawan, aturan. |
| `MatchSummaryUI` | Overlay hasil akhir match. |

---

## 3. Alur match

```
        PlayerAdded (≥2 pemain)
                  │
                  ▼
        checkAutoStart() ──► DuelService.startMatch(a,b)
                  │                     │
                  │                     ├─ Loadout.create + CombatService.setup
                  │                     ├─ spawnDuelCharacter
                  │                     └─ RoundMachine:startMatch()
                  ▼
   ┌──────── State machine (RoundMachine) ────────┐
   │  Starting (freeze, banner BERSIAP)           │
   │      │  timer habis                          │
   │      ▼                                       │
   │  Active (combat aktif, timer 120s)           │
   │      │  kill / waktu habis / lawan keluar    │
   │      ▼                                       │
   │  RoundEnd (reward, banner, jeda)             │
   │      │  ronde < MAX_ROUNDS                   │
   │      └────────────► Starting (ronde+1)       │
   │      │  ronde == MAX_ROUNDS                  │
   │      ▼                                       │
   │  MatchEnd ──► finalizeMatch() ──► Lobby      │
   └──────────────────────────────────────────────┘
```

### Peran tiap state

| State | Combat | Toko | Pemain |
| --- | --- | --- | --- |
| `Lobby` | nonaktif | tertutup | di lobby, menu tampil |
| `Starting` | nonaktif | **terbuka** | dibekukan di spawn arena |
| `Active` | **aktif** | tertutup | bertarung |
| `RoundEnd` | nonaktif | **terbuka** | sisa posisi |
| `MatchEnd` | nonaktif | tertutup | overlay hasil → lobby |

---

## 4. Alur tembakan & damage

```
CLIENT                                     SERVER
────────────────────────────────────────────────────────────────
klik kiri
  ├─ cek amunisi & rate (lokal)
  ├─ FireShot ───────────────────────────► cek combat aktif, reload,
  │                                        ammo>0, rate ≥ 1/40s
  │                                        ammo -= 1
  │                                        ◄── LoadoutChanged (ammo)
  ├─ raycast per peluru (spread)
  │    ├─ tracer + impact (lokal)
  │    └─ ReportHit(part,pos,normal) ────► validasi:
  │                                          • target = lawan aktif
  │                                          • jarak ≤ Range + slack
  │                                          • cos(arah, look) ≥ 0.57
  │                                          • ada tembakan sah < 1/ROF+0.35
  │                                          • anti double-hit per part
  │                                        WeaponPhysics.computeHitDamage
  │                                        (falloff × hitgroup)
  │                                        humanoid:TakeDamage
  │                                        ◄── DamageFeedback (korban)
  │                                        ◄── HitConfirm (penembak)
  └─ konsumsi ammo lokal                  kill? → DuelService.handleKill
```

**Mengapa dua remote?** `FireShot` menandai "tembakan sah" di server (ammo,
waktu). `ReportHit` lalu divalidasi terhadap tembakan itu. Dengan mengirim
`FireShot` **lebih dulu**, urutan jaringan tidak bisa membuat hit ditolak palsu,
dan menembak tanpa amunisi tetap ditolak.

**Shotgun:** satu `FireShot` (satu amunisi) + beberapa `ReportHit` (satu per
peluru yang kena), dengan window anti-double-hit 0,02 detik per nama part.

---

## 5. Model data

### Profil (DataStore)

```lua
{
  rating = 0, matches = 0, wins = 0, losses = 0,
  kills = 0, deaths = 0, bestCash = 0, bestStreak = 0,
  version = 1
}
```

### Loadout (server, per pemain per match)

```lua
{
  cash = 800,
  weaponId = "pistol",
  owned = { pistol = true },
  utilityLevels = { armor = 0, ammo = 0, stim = 0, boots = 0 }
}
```

Turunan: `getMaxHealth`, `getMagMultiplier`, `getSpeedMultiplier`,
`getJumpMultiplier`. Semua fungsi ini yang dipakai spawn (max HP), reload
(mag size), dan movement.

### Snapshot state (StateChanged)

```lua
{
  state = "Active", round = 3, maxRounds = 12,
  timeLeft = 84.2, freezeTime = 0,
  roundWinner = nil, roundReason = "",
  players = { {userId, name, index, kills, deaths, streak, alive}, ... },
  scores = { ["123"] = 2, ["456"] = 1 },
  loadouts = { ["123"] = {...}, ["456"] = {...} },
  spectatorCount = 2
}
```

---

## 6. Keamanan (anti-cheat dasar)

| Vektor serangan | Mitigasi |
| --- | --- |
| Kirim damage langsung | Tidak ada remote damage. Server menghitung dari data senjata. |
| Hit dari belakang / jauh | Validasi sudut pandang + jarak + `MaxHitDistance`. |
| Spam hit / shotgun | Anti double-hit per part; rate limit tembak 40/dtk. |
| Amunisi negatif / infinite | Amunisi dihitung di server; reload punya token & timer. |
| Tukar senjata tak sah | `Loadout.trySelectWeapon` memeriksa harga & kepemilikan. |
| Beli upgrade tanpa uang | `Loadout.tryBuyUtility` di server; client hanya "niat". |
| Spoof part target | `targetPart:IsDescendantOf(victim.Character)` + Target hanya lawan. |
| Spawn di tempat salah | Semua teleport dilakukan server pada ronde baru. |

Catatan: ini anti-cheat **ringan** untuk game arcade, bukan anti-cheat komersial.
Untuk publik besar, tambahkan analisis statistik sisi server (akurasi mencurigakan,
laju kill, dsb).

---

## 7. Ekstensi umum

### Menambah senjata

1. Tambah entri di `Config.WEAPONS`:
   ```lua
   {
     Id = "dmr", Name = "DMR-1", Category = "Rifle",
     Price = 2000, Damage = 40, FireRate = 2.2, Automatic = false,
     Range = 400, FalloffStart = 120, FalloffMin = 0.7,
     Spread = 1.2, SpreadAim = 0.2, AimTime = 0.28, AimZoom = 40,
     ReloadTime = 2.4, MagSize = 10,
     MoveSpeed = { Walk = 1.0, RunSpeed = 16, SprintSpeed = 24 },
     Kickback = 2.6, WallPenetration = true,
     Stats = { Damage = 80, FireRate = 25, Range = 95, Mobility = 45 },
     Colors = { Main = Color3.fromRGB(40,44,52), Accent = Color3.fromRGB(180,120,255) },
     ViewModel = "Rifle", -- pakai model rifle yang sudah ada
     Description = "Satu tembakan, satu nyawa.",
   }
   ```
2. (Opsional) buat viewmodel khusus di `Viewmodels.luau`:
   ```lua
   BUILDERS.DMR = function(data, main, accent) ... end
   -- lalu set ViewModel = "DMR" di Config
   ```
3. (Opsional) tambah suara di `Audio.luau` `SHOT_PROFILES.dmr`.
4. Tambahkan id ke urutan toko di `StoreUI.build()` (`local order = {...}`).

Tidak ada perubahan di server yang diperlukan — semua sistem membaca Config.

### Menambah utilitas

1. Tambah di `Config.UTILITIES` + `Config.UTIL_PRICES` + `Config.UTIL_MAX_LEVEL`.
2. Terapkan efeknya di `Loadout.get*` (health/mag/speed/jump).
3. `StoreUI` otomatis menampilkan entri baru (loop `Config.UTILITIES`).

### Mengubah map

`MapBuilder.build()` memanggil fungsi-fungsi terpisah. Untuk map baru, tulis
`MapBuilder.buildMyMap()` lalu panggil dari `build()`, dan sesuaikan
`SpawnManager.DUEL_SPAWNS`.

### Mengganti mode permainan (mis. 2v2 / FFA)

- `DuelService.getOpponent` adalah titik pusat asumsi 1v1.
- `CombatService.reportHit` memakai `activeDuel.getOpponent(player)`.
- Untuk 2v2: buat tim, ganti `getOpponent` menjadi `isEnemy(a,b)` dan ubah
  `RoundMachine` agar menang bila satu tim habis (perlu state HP tim).

---

## 8. Testing

Logika yang sengaja dibuat murni:

- `RoundMachine` — seluruh transisi, timer, pemenang, max rounds.
- `WeaponPhysics` — falloff, hit group, validasi hit.
- `Config` & `Util` — data senjata dan formatting.

Runner: `tools/nodecheck/test-runner.mjs` memakai runtime **Luau asli**
(`@luau-rs/luau`, Lua v739) + `tests/mock/roblox_prelude.luau` yang mengisi
`Vector3`, `Color3`, `Random`, `typeof`, `task`.

```bash
cd tools/nodecheck
node test-runner.mjs ../../tests/round_machine_test.luau   # 11 test
node test-runner.mjs ../../tests/weapon_physics_test.luau   # 23 test
```

Pemeriksaan statis (`tools/check.py`):

1. Semua `require()` menunjuk modul yang ada.
2. Semua nama remote yang dipakai dideklarasikan di `Net.luau` (dan sebaliknya).
3. Semua file dikompilasi dengan Luau asli.

---

## 9. Keputusan desain yang perlu diketahui

| Keputusan | Alasan |
| --- | --- |
| Map prosedural, bukan model | Drop-in tanpa upload aset; mudah diubah kodenya. |
| Viewmodel anak `Camera` + weld | Tidak butuh `Motor6D`/animasi eksternal; cukup CFrame root. |
| Audio dari `rbxasset://sounds` | Tidak butuh upload; suara tetap terdengar. Bisa diganti `rbxassetid` di Config. |
| Rating, bukan MMR Elo penuh | Sederhana & transparan untuk arcade; mudah diganti. |
| Toko terbuka saat jeda, bukan lobby | Meniru loop "beli tiap ronde" genre ini. |
| DataStore opsional | Studio playtest tetap jalan tanpa API Services. |
| Kill = akhir ronde | Format duel klasik; mempercepat loop dan memperjelas reward. |
