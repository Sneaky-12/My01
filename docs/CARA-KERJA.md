# Cara kerja matching & penonton (ringkas)

Dokumen singkat untuk memahami siapa bermain kapan.

## Siapa yang bertanding?

- Server memindai pemain tiap 1,5 detik (`checkAutoStart`).
- Bila **tidak ada match berjalan** dan ada **≥ 2 pemain** dengan profil
  termuat, dua pemain dengan `UserId` terkecil otomatis diadu.
- Tidak ada sistem antrean berbasis tombol: tombol **CARI LAWAN** hanya
  memicu pemeriksaan lebih cepat (`RequestReady`).
- Pemain ke-3 dan seterusnya menjadi **penonton** (tetap di lobby).

## Mengapa saya melihat "Menonton duel"?

Karena kamu bukan salah satu dari dua pemain di match aktif. Kamu akan
otomatis dipertimbangkan lagi setelah match selesai.

## Mengapa duel tidak dimulai walau ada 2 pemain?

Kemungkinan:

1. Kedua pemain belum menyelesaikan load karakter (tunggu beberapa detik).
2. DataStore/profil belum termuat (lihat Output).
3. Match sebelumnya masih dalam 7 detik penutupan (`finalizeMatch`).
4. Salah satu pemain keluar tepat saat antrean.

## Apa yang terjadi bila lawan keluar?

`Config.DUEL.KillOnDisconnect = true` (default):

- Ronde yang sedang berjalan dimenangkan otomatis oleh pemain yang tinggal.
- Match langsung difinalisasi; statistik pemain yang keluar tetap disimpan.
- Server kembali ke lobby setelah jeda singkat.

Set `false` bila ingin ronde berlanjut tanpa penalti.

## Mode latihan solo (SPARBOT)

Bila **hanya ada 1 pemain** di server dan `Config.BOT.Enabled = true`, server
langsung memulai match melawan bot:

- Bot adalah rig R6 server-side bernama **SPARBOT** (tidak memakai Humanoid
  fisika, digerakkan `PivotTo`).
- Bot menjaga jarak ideal (±42 stud), strafe, dan hanya menembak bila ada
  line-of-sight.
- Damage bot dihitung server; kamu juga bisa melukai bot — damage dihitung
  `WeaponPhysics` yang sama seperti PvP.
- Kill bot = poin ronde untukmu; mati oleh bot = poin untuk bot.
- Bot nonaktifkan dengan `Config.BOT.Enabled = false`.

Pengaturan bot ada di `Config.BOT` (akurasi, damage, jarak ideal, kecepatan).

## Batas server

Semua aturan di atas berlaku per server Roblox (biasanya maksimal 50 pemain).
Untuk matchmaking lintas-server, dibutuhkan MessagingService/TeleportService —
belum termasuk dalam build ini.
