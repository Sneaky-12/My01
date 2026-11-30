# Publish DuelPoint TANPA Roblox Studio (dari HP Android)

Panduan ini untuk kamu yang **tidak punya PC/Studio** dan hanya punya HP
Android. Semua langkah di bawah bisa dilakukan dari browser HP.

---

## Ringkasan alur

```
GitHub (repo ini)
      │  tekan "Run workflow"
      ▼
GitHub Actions  ── build bundle ──►  .rbxlx  ──►  Roblox Open Cloud API
                                                      │
                                                      ▼
                                    Game Roblox kamu (bisa dimainkan di HP)
```

Kamu **tidak perlu** membuka Roblox Studio sama sekali. Yang dibutuhkan:

1. Akun Roblox (gratis).
2. Akun GitHub (gratis) — tempat repo ini berada.
3. Satu kali membuat **API key Open Cloud** di situs Roblox.

---

## Langkah 1 — Buat experience kosong di Roblox

Bisa lewat browser HP:

1. Buka [create.roblox.com](https://create.roblox.com) → **Create** → **Experience**.
   (Atau lewat aplikasi Roblox: *Create* → *New Experience*.)
2. Beri nama, mis. **DuelPoint**.
3. Catat dua angka dari halaman experience:
   - **Universe ID** (di URL dashboard / menu ⋯ → *Copy Universe ID*)
   - **Place ID** (di tab *Places* → start place)
4. Experience baru sudah punya place kosong; kita akan menimpanya.

> Jika experience kamu adalah tempat hasil template, biarkan dulu — nanti
> **ditimpa penuh** oleh file place DuelPoint.

---

## Langkah 2 — Buat API key Open Cloud

1. Buka [create.roblox.com/credentials](https://create.roblox.com/credentials)
   (atau **Open Cloud → API Keys → Create API Key**).
2. Nama: `duelpoint-publish`.
3. **Access Permissions**:
   - Centang **Universe · Places** → operasi **Read** dan **Write**
     (scope: `universe-places`).
4. **Security** (penting):
   - Batasi hanya ke experience kamu (*Restrict to experience*).
   - IP allowlist: **kosongkan** agar GitHub Actions bisa memanggil
     (atau isi rentang IP GitHub jika kamu tahu caranya).
   - Masa berlaku: 1–30 hari (buat ulang setelah kedaluwarsa).
5. **Create** → salin kunci (`rbx_...`). **Kunci hanya ditampilkan sekali.**

---

## Langkah 3 — Simpan ke GitHub Secrets

Dari browser HP:

1. Buka repo di GitHub → **Settings** → **Secrets and variables** → **Actions**.
2. **New repository secret**, buat tiga secret:

| Nama | Isi |
| --- | --- |
| `ROBLOX_API_KEY` | kunci `rbx_...` dari langkah 2 |
| `ROBLOX_UNIVERSE_ID` | Universe ID experience kamu |
| `ROBLOX_PLACE_ID` | Place ID place utama experience kamu |

> Jangan pernah menaruh kunci ini di file repo. GitHub Secrets dienkripsi dan
> hanya tersedia untuk workflow.

---

## Langkah 4 — Jalankan publish

1. Buka repo → tab **Actions** (bisa di aplikasi GitHub mobile).
2. Pilih workflow **Build & Publish DuelPoint** → **Run workflow**.
3. Pilih `Published` (langsung rilis) atau `Saved` (simpan versi tanpa rilis).
4. Tekan **Run workflow** dan tunggu ± 2 menit.

Hasil yang diharapkan di log:

```
[ci] place siap: 504,548 byte
[publish] Mengunggah ke universe 123456 / place 987654 (Published) ...
[publish] HTTP 200: {"versionNumber":42}
[publish] Selesai.
```

---

## Langkah 5 — Main di Android

1. Buka aplikasi **Roblox** di HP.
2. Cari nama experience kamu (atau buka link `https://www.roblox.com/games/{placeId}`).
3. Tekan **Play**. Arena, HUD, toko, dan senjata muncul otomatis.
4. Karena hanya ada kamu, server akan memunculkan **SPARBOT** sebagai lawan
   (mode latihan solo — lihat `docs/CARA-KERJA.md`).

### Catatan performa di HP

- Semua UI dibuat ringan (tanpa gambar eksternal), aman untuk HP kelas menengah.
- Jika terasa berat: buka aplikasi Roblox → *Settings → Graphics Quality* →
  turunkan ke 4–5, dan matikan *Shadows*.
- Map otomatis kecil (±150×150 stud) sehingga render distance tidak berat.

---

## Mode senyap (tanpa log)

Untuk build yang "bersih" di Output:

```lua
-- Config.luau
Config.DEBUG.Silent = true
```

Efek:
- Semua `print`/`warn` DuelPoint dimatikan (lewat modul `Log`).
- Pesan error kritis tetap ditangkap secara internal tetapi tidak dicetak.
- Berguna kalau kamu tidak ingin output debug terlihat.

Setelah mengubah, jalankan workflow lagi (build ulang otomatis).

---

## Alternatif: publish manual .rbxlx

Kalau tidak mau memakai Actions, kamu masih bisa:

1. Di HP, buka file `dist/DuelPoint_Place.rbxlx` (dibuat oleh `tools/publish.py`).
2. Unggah lewat CLI di komputer mana pun, atau minta orang lain membuka di
   Studio lalu mem-publish.

Namun cara Actions di atas adalah satu-satunya yang bisa dijalankan **hanya
dengan HP**.

---

## Troubleshooting

| Gejala | Solusi |
| --- | --- |
| `401 API key not valid` | Kunci salah/kedaluwarsa, atau scope bukan `universe-places`. Buat ulang. |
| `403 Publish not allowed on place` | Kunci dibatasi ke experience lain, atau place bukan milik universe itu. |
| `404 Place or universe does not exist` | Universe ID / Place ID tertukar. Place ID ada di tab *Places*, Universe ID di halaman utama experience. |
| `409 Place not part of the universe` | Place kedua di universe lain; gunakan start place. |
| Actions gagal di step **Instal tooling** | Coba jalankan ulang (masalah jaringan sementara). |
| Game tampil kosong / tidak ada UI | Pastikan dua script tertanam. Cek log Actions, lalu pastikan `Published`, bukan `Saved`. |
| "Roblox membatasi akses" | Experience harus **Public** (Creator Dashboard → Settings → Public) dan lolos moderasi nama. |
| DataStore error | Rating tidak tersimpan di place yang belum dipublish; setelah `Published` biasanya beres. |

---

## Apakah ini legal?

Ya. Kamu mem-publish **game milikmu sendiri** memakai API resmi Roblox
(Open Cloud). Yang tidak legal adalah memodifikasi game orang lain (RIVALS) —
lihat penjelasan di `README.md` bagian "Batasan".
