# Kontrol & Gameplay DuelPoint

---

## Kontrol keyboard & mouse

| Input | Aksi | Catatan |
| --- | --- | --- |
| **W A S D** | Gerak | WalkSpeed mengikuti senjata + upgrade |
| **Space** | Lompat | JumpPower dasar 50 (+ boots +12%) |
| **Klik kiri** | Tembak | Tahan untuk senjata otomatis (SMG, Rifle) |
| **Q** | Bidik / ADS | FOV mengecil, spread turun, viewmodel naik |
| **R** | Reload | Durasi per senjata (1,3–2,6 detik) |
| **Shift** | Sprint | Viewmodel miring; akurasi turun 35% saat bergerak |
| **M** | Buka/tutup Armory | Hanya berlaku saat jeda ronde |
| **P** | Paksa sinkronisasi state | Debug — meminta snapshot terbaru dari server |
| **Klik / Tap** | Tembak (layar sentuh) | Tombol UI juga bisa di-tap |

> Kamera: gunakan kamera bawaan Roblox (third-person / first-person shift).
> Viewmodel senjata selalu terlihat saat first-person.

---

## Layar & alur

### 1. Lobby / Main Menu

- **Profil** (kiri atas): avatar, nama, tier, rating, W/L/kill, best cash.
- **CARI LAWAN** (tombol kuning): menandai kamu siap; server memulai duel
  otomatis ketika ada 2 pemain siap (atau 2 pemain di server).
- **Papan peringkat** (kanan): rating live seluruh pemain di server.
- **Cara bermain** (kiri bawah): ringkasan aturan & hadiah.

### 2. Ronde

```
BERSIAP (2,5 dtk)  →  MULAI!  →  bertarung (120 dtk)  →  hasil ronde  →  ronde berikutnya
```

- Selama **BERSIAP** pemain dibekukan di spawn arena; tidak bisa menembak.
- **Satu kill = satu poin ronde.** Ronde juga berakhir bila waktu habis
  (skor tidak bertambah).
- Setelah ronde: banner pemenang, uang masuk, **Armory terbuka** otomatis.
- Match berakhir setelah **12 ronde** atau bila lawan keluar. Pemenang =
  skor ronde tertinggi (seri bila imbang).

### 3. HUD in-game

| Elemen | Lokasi | Arti |
| --- | --- | --- |
| Skor kamu / lawan | atas kiri / kanan | Poin ronde |
| Timer + "RONDE x/12" | atas tengah | Sisa waktu ronde |
| Pips | bawah skor | Riwayat ronde (hijau = kamu menang, merah = lawan) |
| Crosshair | tengah | Melebar saat bergerak/menembak |
| Health bar | kiri bawah | HP (dengan angka) |
| Ammo + cash | kanan bawah | Peluru mag / total, uang belanja |
| Minimap | kanan atas | Posisi kamu + arah kamera |
| Hitmarker | tengah | X putih = hit, kuning = headshot, merah = kill |
| Popup damage | bawah tengah | Angka damage yang kamu hasilkan |
| Notifikasi | kiri atas | Reward, error beli, info ronde |
| Kill feed | kanan tengah | Riwayat kill |

---

## Senjata

| Senjata | Harga | Damage | ROF | Mag | Jarak | Peran |
| --- | --- | --- | --- | --- | --- | --- |
| **Starter Pistol** | gratis | 26 | 3,5/dtk | 12 | 220 | Akurat, gratis, selamatkan uangmu |
| **KM-7 SMG** | $900 | 13 | 12/dtk | 30 | 110 | DPS dekat, cepat, boros |
| **AR-15 Rival** | $1.600 | 22 | 7,5/dtk | 25 | 260 | Serba bisa + tembus dinding tipis |
| **Boomstick 12G** | $1.500 | 11×7 | 1,15/dtk | 6 | 80 | Satu tembakan mematikan di jarak dekat |

### Detail mekanik

- **Falloff jarak**: damage penuh sampai `FalloffStart`, lalu menurun linear
  hingga `FalloffMin` pada `Range`. Contoh rifle: penuh sampai 90 stud, turun
  ke 65% pada 260 stud.
- **Hit group**: head ×1,85 · torso ×1,0 · lengan ×0,85 · kaki/kaki bawah ×0,8.
- **Spread**: hip-fire lebih lebar dari ADS. Bergerak ×1,35. Shotgun
  menyebar 7 peluru dengan pola cincin.
- **Wall penetration**: hanya Rifle (untuk saat ini) — peluru bisa melewati
  cover tipis.
- **ADS**: FOV turun ke nilai `AimZoom` (40–68), spread turun, waktu ADS
  0,12–0,30 detik.
- **Recoil**: dorongan kamera ke atas + sedikit samping, pulih otomatis.
- **Reload**: mengosongkan mag memicu reload otomatis; amunisi tidak ditarik
  ulang, jadi reload di tengah tembak tetap bisa.

---

## Ekonomi & upgrade

### Pemasukan per ronde

| Kejadian | Uang |
| --- | --- |
| Menang ronde | +$300 |
| Kalah ronde | +$120 |
| Kill | +$100 |
| Uang awal match | $800 + bonus rating (maks +$800) |
| Batas uang | $16.000 |

Senjata yang dibeli **permanen untuk match** (tidak hilang saat mati).
Upgrade utilitas berlaku sampai match selesai.

### Upgrade (Armory → panel kanan)

| Upgrade | Harga dasar | Efek per level | Maks |
| --- | --- | --- | --- |
| Kevlar Vest | $500 | +35 HP maks | 2 (170 HP) |
| Extra Ammo | $350 | +50% kapasitas mag | 3 |
| Stim Pack | $400 | +12% kecepatan | 2 |
| Jump Boots | $300 | +12% jump, +5% speed | 1 |

Harga naik 75% per level berikutnya. Contoh Kevlar level 1→2: $875.

### Tips ekonomi

1. Ronde 1–2 pakai pistol, kumpulkan $1.000+.
2. Beli SMG di ronde 2 untuk kontrol jarak dekat.
3. Jangan beli Rifle + armor sekaligus di ronde 1 — kamu akan miskin.
4. Kalah ronde tetap dapat $120 + $100 per kill, jadi tetap belanja.
5. Shotgun sangat kuat di menara & catwalk (ruang sempit).

---

## Rank & progres

| Tier | Rating |
| --- | --- |
| Bronze | 0 |
| Silver | 150 |
| Gold | 400 |
| Platinum | 800 |
| Diamond | 1.400 |
| **Rivals** | 2.200 |

- Menang match: **+25 rating**. Kalah: **+5 rating** (tidak ada penalti).
- Rating & statistik disimpan di DataStore (butuh API Services + game
  published). Tanpa itu, hanya tersimpan selama server hidup.
- `bestCash` dan `bestStreak` dicatat untuk prestise.

---

## Penonton

Pemain ke-3 dan seterusnya menjadi **penonton**:

- Tetap di lobby, HUD menampilkan bar "Menonton duel".
- Tetap melihat skor, banner, dan kill feed.
- Otomatis masuk antrean setelah match selesai (yang ikut antre lebih dulu).

---

## Alur debug cepat

| Masalah | Coba |
| --- | --- |
| Tidak bisa menembak | Pastikan banner **MULAI!** sudah muncul. |
| Hit ditolak terus | Set `Config.HUD.ShowDebug = true` → Output menampilkan alasan. |
| Amunisi tidak sinkron | Tekan **P** untuk minta snapshot; reload ulang dengan **R**. |
| Match tidak mulai | Cek jumlah pemain (≥2) dan apakah ada di lobby. |
| Toko tidak terbuka | Toko hanya saat *Starting* / *RoundEnd*; tekan **M** manual. |
| Kamera aneh setelah mati | Normal — kamera direset saat karakter baru spawn. |

---

## Menyesuaikan "rasa" gameplay

Semua di `Config.luau` (atau cari `-- ==== modul: Config` di bundle):

```lua
-- Lebih cepat & agresif
Config.ROUND_TIME = 90
Config.MAX_ROUNDS = 8
Config.ECONOMY.StartCash = 1200

-- Lebih "tactical"
Config.DUEL.MaxHealth = 150
Config.WEAPONS[3].Damage = 18   -- rifle
Config.WEAPONS[3].FireRate = 6

-- Lebih mudah mengenai target
Config.WEAPONS[2].Spread = 2.0  -- SMG
Config.HUD.CrosshairGap = 8
```
