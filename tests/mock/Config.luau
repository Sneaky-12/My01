--!nocheck
--[[
	DuelPoint :: Config
	Semua angka yang bisa di-tune ada di sini. Ubah nilai di bawah untuk
	menyeimbangkan gameplay tanpa menyentuh logika.
]]

local Config = {}

-- ============================================================
-- 1. IDENTITAS GAME
-- ============================================================

Config.GAME_NAME = "DuelPoint"
Config.GAME_TAGLINE = "1 vs 1. Satu ronde. Tidak ada alasan."
Config.ROUND_TIME = 120 -- detik per ronde (di dalam arena)
Config.MAX_ROUNDS = 12 -- ronde maksimum sebelum match dipaksa selesai
Config.FREEZE_TIME = 2.5 -- detik "BERSIAP" sebelum ronde mulai
Config.END_DELAY = 3 -- detik jeda setelah ronde selesai sebelum reset
Config.ROUND_END_BANNER = 2.5 -- detik banner kemenangan tampil

-- ============================================================
-- 2. UKURAN ARENA (SRP: terrain & build di sekitar titik ini)
-- ============================================================

Config.ARENA = {
	Size = Vector3.new(150, 40, 150), -- luas arena
	FloorThickness = 2,
	PlayAreaMargin = 6,
}

-- ============================================================
-- 3. EKONOMI & PROGRES
-- ============================================================

Config.ECONOMY = {
	StartCash = 800, -- uang awal tiap match
	RoundWinReward = 300, -- hadiah menang ronde
	RoundLoseReward = 120, -- hadiah kalah ronde (tetap dapat)
	KillReward = 100, -- bonus kill (biasanya menang ronde ini sekaligus)
	MaxCash = 16000,
	MaxRoundCash = 3000,
}

-- Ranks dimodelkan dengan rating Elo sederhana.
Config.RANK = {
	BasePoints = 5, -- poin dasar tiap match selesai
	WinBonus = 25,
	RatingFloor = 0,
	-- Tier ditentukan dari Rating (poin progres), bukan dari cash.
	Tiers = {
		{ Ratings = 0, Name = "Bronze", Color = Color3.fromRGB(176, 122, 66) },
		{ Ratings = 150, Name = "Silver", Color = Color3.fromRGB(196, 199, 206) },
		{ Ratings = 400, Name = "Gold", Color = Color3.fromRGB(255, 191, 64) },
		{ Ratings = 800, Name = "Platinum", Color = Color3.fromRGB(96, 220, 220) },
		{ Ratings = 1400, Name = "Diamond", Color = Color3.fromRGB(120, 160, 255) },
		{ Ratings = 2200, Name = "Rivals", Color = Color3.fromRGB(255, 84, 112) },
	},
}

-- ============================================================
-- 4. ATURAN DUEL
-- ============================================================

Config.DUEL = {
	MaxHealth = 100,
	HealthRegen = 0, -- HP regen per detik selama ronde (0 = tidak regen)
	KillOnDisconnect = true, -- lawan menang bila salah satu keluar
}

-- ============================================================
-- 5. SENJATA
-- Setiap senjata punya 4 stat utama:
--   Damage / FireRate / Range / Mobility (0-100, ditampilkan di HUD)
-- Stats gameplay yang sebenarnya tetap di field angka di bawah.
-- ============================================================

export type WeaponDef = {
	Name: string,
	Category: string, -- "Rifle" | "SMG" | "Shotgun" | "Sidearm"
	Price: number,
	Damage: number,
	FireRate: number, -- tembakan per detik (dibatasi ROF)
	Automatic: boolean,
	Range: number, -- stud jarak maksimum
	FalloffStart: number, -- mulai jarak falloff
	FalloffMin: number, -- damage minimum setelah falloff
	Spread: number, -- derajat spread saat hip fire
	SpreadAim: number, -- derajat spread saat ADS
	AimTime: number, -- detik untuk ADS penuh
	AimZoom: number, -- FOV target saat ADS
	ReloadTime: number, -- detik reload
	MagSize: number,
	Speed: number, -- pengali kecepatan jalan saat memegang senjata ini
	Kickback: number, -- recoil kamera (derajat)
	WallPenetration: boolean,
	Pellets: number?, -- untuk shotgun
	PelletSpread: number?,
	Stats: { [string]: number }, -- untuk tampilan UI (0-100)
	Colors: { Main: Color3, Accent: Color3 },
	ViewModel: string, -- key model viewmodel di Client/DuelPoint/Viewmodels
	Description: string,
}

Config.WEAPONS = {
	{
		Id = "pistol",
		Name = "Starter Pistol",
		Category = "Sidearm",
		Price = 0,
		Damage = 26,
		FireRate = 3.5,
		Automatic = false,
		Range = 220,
		FalloffStart = 60,
		FalloffMin = 0.55,
		Spread = 1.4,
		SpreadAim = 0.35,
		AimTime = 0.12,
		AimZoom = 58,
		ReloadTime = 1.3,
		MagSize = 12,
		Speed = 1.06,
		Kickback = 1.4,
		WallPenetration = false,
		Stats = { Damage = 34, FireRate = 42, Range = 40, Mobility = 92 },
		Colors = { Main = Color3.fromRGB(58, 62, 70), Accent = Color3.fromRGB(255, 196, 76) },
		ViewModel = "Pistol",
		Description = "Ringan, gratis, dan jujur. Satu-satunya senjata yang selalu kamu punya.",
	},
	{
		Id = "smg",
		Name = "KM-7 SMG",
		Category = "SMG",
		Price = 900,
		Damage = 13,
		FireRate = 12,
		Automatic = true,
		Range = 110,
		FalloffStart = 35,
		FalloffMin = 0.45,
		Spread = 3.2,
		SpreadAim = 1.0,
		AimTime = 0.18,
		AimZoom = 68,
		ReloadTime = 1.7,
		MagSize = 30,
		Speed = 1.08,
		Kickback = 0.75,
		WallPenetration = false,
		Stats = { Damage = 30, FireRate = 88, Range = 32, Mobility = 88 },
		Colors = { Main = Color3.fromRGB(44, 48, 56), Accent = Color3.fromRGB(96, 220, 180) },
		ViewModel = "SMG",
		Description = "Semburan cepat untuk pertarungan jarak dekat. Boros peluru, tetapi mematikan.",
	},
	{
		Id = "rifle",
		Name = "AR-15 Rival",
		Category = "Rifle",
		Price = 1600,
		Damage = 22,
		FireRate = 7.5,
		Automatic = true,
		Range = 260,
		FalloffStart = 90,
		FalloffMin = 0.65,
		Spread = 1.9,
		SpreadAim = 0.45,
		AimTime = 0.25,
		AimZoom = 55,
		ReloadTime = 2.2,
		MagSize = 25,
		Speed = 1.03,
		Kickback = 1.05,
		WallPenetration = true,
		Stats = { Damage = 66, FireRate = 62, Range = 82, Mobility = 58 },
		Colors = { Main = Color3.fromRGB(38, 42, 50), Accent = Color3.fromRGB(90, 160, 255) },
		ViewModel = "Rifle",
		Description = "Serba bisa. Akurat di semua jarak dan bisa menembus dinding tipis.",
	},
	{
		Id = "shotgun",
		Name = "Boomstick 12G",
		Category = "Shotgun",
		Price = 1500,
		Damage = 11,
		FireRate = 1.15,
		Automatic = false,
		Range = 80,
		FalloffStart = 18,
		FalloffMin = 0.15,
		Spread = 5.5,
		SpreadAim = 3.6,
		AimTime = 0.3,
		AimZoom = 64,
		ReloadTime = 2.6,
		MagSize = 6,
		Speed = 1.05,
		Kickback = 4.5,
		WallPenetration = false,
		Pellets = 7,
		PelletSpread = 2.2,
		Stats = { Damage = 92, FireRate = 22, Range = 26, Mobility = 62 },
		Colors = { Main = Color3.fromRGB(52, 46, 42), Accent = Color3.fromRGB(255, 120, 84) },
		ViewModel = "Shotgun",
		Description = "Tujuh peluru, satu jawaban. Berbahaya di lorong sempit.",
	},
} :: { WeaponDef }

-- ============================================================
-- 6. UPGRADE UTILITAS (per ronde, tidak permanen)
-- ============================================================

Config.UTILITIES = {
	{ Id = "armor", Name = "Kevlar Vest", Price = 500, Description = "+35 HP maksimum ronde ini." },
	{ Id = "ammo", Name = "Extra Ammo", Price = 350, Description = "+50% kapasitas magasin ronde ini." },
	{ Id = "stim", Name = "Stim Pack", Price = 400, Description = "+12% kecepatan gerak ronde ini." },
	{ Id = "boots", Name = "Jump Boots", Price = 300, Description = "Lompat lebih tinggi dan lari lebih cepat." },
}
Config.UTIL_PRICES = {
	armor = 500,
	ammo = 350,
	stim = 400,
	boots = 300,
}
Config.UTIL_MAX_LEVEL = {
	armor = 2,
	ammo = 3,
	stim = 2,
	boots = 1,
}

-- ============================================================
-- 7. MOVEMENT (diterapkan ke Humanoid tiap ronde)
-- ============================================================

Config.MOVEMENT = {
	BaseWalkSpeed = 16,
	SprintMultiplier = 1.55, -- Shift
	DefaultJumpPower = 50,
	UseJumpPower = true, -- modern default; set false untuk JumpHeight lama
	FreezeOnRoundPrepare = true,
	-- Anti-speedhack ringan: server mengoreksi WalkSpeed di atas batas ini.
	MaxSpeedSlack = 1.12,
}

-- ============================================================
-- 8. VIEWMODEL (kamera orang pertama)
-- ============================================================

Config.VIEWMODEL = {
	HipPosition = Vector3.new(0.65, -0.62, -1.15),
	HipRotation = Vector3.new(0, 4, 0),
	AimPosition = Vector3.new(0, -0.22, -0.72),
	AimRotation = Vector3.new(0, 0, 0),
	SprintPosition = Vector3.new(0.75, -0.85, -0.95),
	SprintRotation = Vector3.new(-18, 18, 12),
	SwayAmount = 1.0,
	SwayMax = 2.2,
	BobAmount = 0.022,
	BobSpeed = 9,
	KickAmount = 0.05,
	KickRotation = 2.4,
	RecoverSpeed = 12,
}

-- Bagian di viewmodel yang ikut bergerak: {"Muzzle", "Slide"} dst.
-- Nama harus cocok dengan model rack yang di-generate di Client/DuelPoint/Viewmodels.

-- ============================================================
-- 9. HUD
-- ============================================================

Config.HUD = {
	CrosshairGap = 6,
	HitmarkerTime = 0.18,
	DamagePopupTime = 0.9,
	ShowDebug = false,
}

Config.COLORS = {
	Accent = Color3.fromRGB(255, 196, 76),
	Danger = Color3.fromRGB(255, 84, 112),
	Success = Color3.fromRGB(96, 220, 180),
	Text = Color3.fromRGB(240, 242, 247),
	Muted = Color3.fromRGB(150, 158, 172),
	Panel = Color3.fromRGB(18, 20, 26),
	PanelLight = Color3.fromRGB(28, 31, 40),
	Stroke = Color3.fromRGB(46, 50, 62),
}

-- ============================================================
-- 10. AUDIO
-- ============================================================
-- Suara memakai aset bawaan Roblox (rbxasset://sounds/...), jadi tidak perlu
-- upload apa pun. Untuk kualitas lebih baik, ganti dengan rbxassetid milikmu,
-- mis. "rbxassetid://1234567890".
Config.AUDIO = {
	Enabled = true,
	MasterVolume = 0.55,
	Shot = {
		pistol = { pitch = 1.35, gain = 0.55 },
		smg = { pitch = 1.7, gain = 0.4 },
		rifle = { pitch = 1.0, gain = 0.7 },
		shotgun = { pitch = 0.65, gain = 1.0 },
	},
}

-- ============================================================
-- 11. MODE LATIHAN (BOT)
-- ============================================================
-- SoloPractice = true  -> bila hanya ada 1 pemain, SPARBOT muncul sebagai
-- lawan agar kamu bisa bermain sendirian (mis. di HP Android).
-- Set false untuk hanya bermain melawan manusia.
Config.BOT = {
	Enabled = true,
	Name = "SPARBOT",
	MaxHealth = 100,
	Damage = 14,
	FireInterval = 0.55, -- detik antar tembakan bot
	Accuracy = 0.55, -- 0..1 peluang tembakan mengarah tepat
	ReactionTime = 0.9, -- jeda sebelum bot menembak setelah ronde mulai
	MoveSpeed = 13,
	PreferredRange = 42, -- jarak ideal bot dari pemain (stud)
	StartDelay = 2.0, -- jeda sebelum bot muncul di lobby solo
}

-- ============================================================
-- 12. DEBUG & LOGGING
-- ============================================================
-- Silent = true  -> semua print/warn DuelPoint dimatikan (mode senyap).
-- Berguna untuk build "bersih" tanpa jejak log di Output.
Config.DEBUG = {
	Silent = false,
	ShowHitRejections = false, -- log alasan hit ditolak (untuk tuning)
}

-- ============================================================
-- 13. NETWORK
-- ============================================================

Config.NET = {
	-- Token bucket sederhana untuk remote yang dipanggil cepat (FireShot/ReportHit).
	RequestRateLimit = 0.02, -- detik per token (≈50 request/detik)
	MaxRequestBurst = 20, -- token awal / maksimum
	MaxInvalidHits = 12, -- hit ditolak berturut-turut sebelum remote diabaikan sesaat
	InvalidHitCooldown = 3, -- detik pengabaian setelah batas invalid tercapai
	HitValidationSlack = 2.5, -- toleransi jarak (stud) untuk hit validasi
	MaxHitDistance = 400, -- jarak maksimum hit validasi absolut
}

-- ============================================================
-- UTIL
-- ============================================================

function Config.getWeapon(id: string): WeaponDef?
	for _, weapon in Config.WEAPONS do
		if weapon.Id == id then
			return weapon
		end
	end
	return nil
end

function Config.getDefaultWeapon(): WeaponDef? return Config.getWeapon("pistol") end

function Config.getTier(rating: number)
	local tiers = Config.RANK.Tiers
	local current = tiers[1]
	for _, tier in tiers do
		if rating >= tier.Ratings then
			current = tier
		end
	end
	return current
end

function Config.clampCash(value: number): number
	return math.clamp(math.floor(value), 0, Config.ECONOMY.MaxCash)
end

return Config
