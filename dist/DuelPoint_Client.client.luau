--[[
	DuelPoint — CLIENT (single file)
	File ini dibuat otomatis oleh tools/build.py — jangan edit langsung.
	Sumber: commit c8fb2cd · 26 modul

	CARA PAKAI
	  1. Buka Roblox Studio pada Baseplate baru.
	  2. Buat LocalScript bernama "DuelPointClient" di StarterPlayer > StarterPlayerScripts.
	  3. Tempel seluruh isi file ini.
	  4. Untuk menguji duel, pakai Test > Clients and Servers dengan 2 pemain.
	  5. Tekan Play.

	Semua UI, map, dan sistem dibuat lewat kode — tidak perlu model/aset.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ============================================================
-- LOADER MODUL
-- ============================================================

local cache = {}
local loaders = {}

local function require_module(name: string)
	local cached = cache[name]
	if cached ~= nil then
		return cached
	end
	local loader = loaders[name]
	if not loader then
		error("[DuelPoint] Modul tertanam tidak ditemukan: " .. tostring(name))
	end
	local value = loader()
	cache[name] = value
	return value
end

-- ============================================================
-- MODUL
-- ============================================================

loaders["Config"] = function()
-- ==== modul: Config (src/shared/DuelPoint/Config.luau) ====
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

end

loaders["Audio"] = function()
-- ==== modul: Audio (src/client/DuelPoint/Audio.luau) ====
--[[
	DuelPoint :: Audio (client)
	Audio prosedural memakai aset suara bawaan Roblox (rbxasset://sounds/...).
	Tidak ada aset eksternal, jadi proyek tetap "drop-in".

	Jika ingin suara tembakan yang lebih berat, isi Config.AUDIO.ShotIds
	dengan rbxassetid milikmu; modul ini otomatis memakainya.

	Semua pemutaran dibungkus pcall: bila aset tidak tersedia (mis. versi
	Roblox yang berbeda), game tetap berjalan tanpa error.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Config = require_module("Config")

local Audio = {}

local DEFAULTS = {
	-- Suara bawaan Roblox yang tersedia secara universal.
	click = "rbxasset://sounds/clickfast.wav",
	switch = "rbxasset://sounds/switch.wav",
	switchAlt = "rbxasset://sounds/switch3.wav",
	ping = "rbxasset://sounds/electronicpingshort.wav",
	impact = "rbxasset://sounds/impact_generic.mp3",
	explosion = "rbxasset://sounds/impact_explosion_04.mp3",
	death = "rbxasset://sounds/uuhhh.mp3",
	land = "rbxasset://sounds/action_landing.mp3",
}

local template: Sound? = nil
local volume = Config.AUDIO.MasterVolume

local function ensureTemplate(): Sound?
	if template and template.Parent then
		return template
	end
	local sound = Instance.new("Sound")
	sound.Name = "DuelPointSound"
	sound.Volume = volume
	sound.Parent = SoundService
	template = sound
	return sound
end

local function play2D(soundId: string, pitch: number?, gain: number?)
	local base = ensureTemplate()
	if not base then
		return
	end
	local sound = base:Clone()
	sound.SoundId = soundId
	sound.PlaybackSpeed = pitch or 1
	sound.Volume = volume * (gain or 1)
	sound.Parent = SoundService
	pcall(function()
		sound:Play()
	end)
	Debris:AddItem(sound, 3)
end

local function playAt(soundId: string, position: Vector3, pitch: number?, gain: number?, maxDistance: number?)
	local base = ensureTemplate()
	if not base then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "DuelPointAudio"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = workspace

	local sound = base:Clone()
	sound.SoundId = soundId
	sound.PlaybackSpeed = pitch or 1
	sound.Volume = volume * (gain or 1)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMaxDistance = maxDistance or 260
	sound.RollOffMinDistance = 8
	sound.Parent = anchor
	pcall(function()
		sound:Play()
	end)
	Debris:AddItem(anchor, 3)
end

-- Suara tembakan per senjata: gabungan click + impact memberi "bass" buatan.
local SHOT_PROFILES = Config.AUDIO.Shot

function Audio.shot(weaponId: string, position: Vector3?, isLocal: boolean?)
	if not Config.AUDIO.Enabled then
		return
	end
	local profile = SHOT_PROFILES[weaponId] or SHOT_PROFILES.pistol
	if isLocal then
		play2D(DEFAULTS.click, profile.pitch, profile.gain)
		play2D(DEFAULTS.impact, profile.pitch * 0.7, profile.gain * 0.6)
	elseif position then
		playAt(DEFAULTS.click, position, profile.pitch, profile.gain)
		playAt(DEFAULTS.impact, position, profile.pitch * 0.7, profile.gain * 0.6)
	end
end

function Audio.hitmarker(kind: string?)
	local pitch = if kind == "kill" then 0.7 elseif kind == "headshot" then 1.15 else 1.45
	play2D(DEFAULTS.ping, pitch, kind == "kill" and 1.0 or 0.55)
end

function Audio.reloadStart()
	play2D(DEFAULTS.switch, 1.2, 0.4)
end

function Audio.reloadEnd()
	play2D(DEFAULTS.switchAlt, 0.95, 0.5)
end

function Audio.emptyClick()
	play2D(DEFAULTS.click, 2.0, 0.12)
end

function Audio.damageTaken()
	play2D(DEFAULTS.land, 0.8, 0.6)
end

function Audio.roundStart()
	play2D(DEFAULTS.ping, 0.9, 0.8)
	task.delay(0.12, function()
		play2D(DEFAULTS.ping, 1.3, 0.6)
	end)
end

function Audio.killConfirm()
	play2D(DEFAULTS.ping, 0.6, 1.0)
	play2D(DEFAULTS.explosion, 0.8, 0.45)
end

function Audio.error()
	play2D(DEFAULTS.switch, 0.5, 0.5)
end

function Audio.setVolume(value: number)
	volume = math.clamp(value, 0, 1)
	if template then
		template.Volume = volume
	end
end

function Audio.setup()
	ensureTemplate()
end

return Audio

end

loaders["Log"] = function()
-- ==== modul: Log (src/shared/DuelPoint/Log.luau) ====
--[[
	DuelPoint :: Log
	Pembungkus tunggal untuk output. Set Config.DEBUG.Silent = true untuk
	mematikan seluruh log DuelPoint (print & warn).

	Semua modul memakai modul ini, bukan print()/warn() langsung, sehingga
	"satu saklar" benar-benar mematikan semuanya.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")

local Log = {}

local function silenced(): boolean
	return Config.DEBUG ~= nil and Config.DEBUG.Silent == true
end

function Log.info(...: any)
	if silenced() then
		return
	end
	print("[DuelPoint]", ...)
end

function Log.warn(...: any)
	if silenced() then
		return
	end
	warn("[DuelPoint]", ...)
end

-- Error kritis tetap ditampilkan kecuali mode senyap aktif.
function Log.error(...: any)
	if silenced() then
		return
	end
	warn("[DuelPoint][ERROR]", ...)
end

return Log

end

loaders["Net"] = function()
-- ==== modul: Net (src/shared/DuelPoint/Net.luau) ====
--[[
	DuelPoint :: Net
	Lapisan jaringan tipis di atas RemoteEvent + RemoteFunction.

	Kenapa tidak pakai library eksternal? Supaya proyek bisa langsung
	dijalankan tanpa dependency. Semua remote dibuat otomatis di
	ReplicatedStorage/DuelPointRemotes dan di-cache per nama.

	Pemakaian (server):
		Net.get("DuelRequest"):FireAllClients(payload)

	Pemakaian (client):
		Net.get("StateChanged"):Connect(function(payload) ... end)
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IS_CLIENT = RunService:IsClient()

local FOLDER_NAME = "DuelPointRemotes"

local Net = {}

export type Remote = RemoteEvent | RemoteFunction

local cache: { [string]: Remote } = {}

local REMOTE_KIND: { [string]: string } = {
	-- RemoteEvent: server -> client
	DuelStarted = "Event",
	DuelEnded = "Event",
	DuelLeft = "Event",
	StateChanged = "Event",
	LoadoutChanged = "Event",
	LeaderboardChanged = "Event",
	RoundBanner = "Event",
	DamageFeedback = "Event",
	HitConfirm = "Event",
	ShotFired = "Event",
	Notify = "Event",
	-- RemoteFunction: server -> client (dua arah)
	RequestMatchSetup = "Function", -- client minta skor awal (rating & progress)
	-- RemoteEvent: client -> server
	SelectWeapon = "Event",
	BuyUtility = "Event",
	ReloadWeapon = "Event",
	SetSprinting = "Event",
	FireShot = "Event",
	ReportHit = "Event",
	PassRound = "Event",
	RequestReady = "Event",
	ReportState = "Event",
}

local function getFolder(): Folder
	local folder: Instance?
	if IS_CLIENT then
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 30)
	else
		folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
	end
	assert(folder ~= nil, "[DuelPoint] Folder remote tidak ditemukan. Pastikan skrip server berjalan.")
	return folder :: Folder
end

function Net.get(name: string): Remote
	local cached = cache[name]
	if cached then
		return cached
	end

	local folder = getFolder()
	local kind = REMOTE_KIND[name] or "Event"
	local remote = folder:FindFirstChild(name)

	if not remote then
		if IS_CLIENT then
			remote = folder:WaitForChild(name, 30)
		elseif kind == "Function" then
			remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = folder
		else
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end

	if not remote then
		error(`[DuelPoint] Remote "{name}" tidak tersedia di server.`)
	end

	cache[name] = remote :: Remote
	return remote :: Remote
end

-- Shortcut yang rapi: Net.event("X"):FireClient(plr)
function Net.event(name: string): RemoteEvent
	return Net.get(name) :: RemoteEvent
end

function Net.function_(name: string): RemoteFunction
	return Net.get(name) :: RemoteFunction
end

-- Hapus remote lama di server (dipanggil sekali saat startup) agar tidak ada
-- duplikat dari versi skrip sebelumnya.
function Net.resetServer()
	if IS_CLIENT then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if folder then
		for _, child in folder:GetChildren() do
			child:Destroy()
		end
	end
	table.clear(cache)
end

return Net

end

loaders["Util"] = function()
-- ==== modul: Util (src/shared/DuelPoint/Util.luau) ====
--[[
	DuelPoint :: Util
	Kumpulan helper kecil. Dijaga tetap murni (tanpa state) supaya mudah dites.
]]

local Util = {}

-- ============================================================
-- STRING / ANGKA
-- ============================================================

function Util.formatNumber(value: number): string
	local n = math.floor(value + 0.5)
	local str = tostring(n)
	local formatted = str:reverse():gsub("(%d%d%d)", "%1."):reverse()
	-- Rapikan titik di awal (mis. ".1.200")
	formatted = formatted:gsub("^%.", "")
	return formatted
end

function Util.formatCash(value: number): string
	return "$" .. Util.formatNumber(value)
end

function Util.formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- 12345 -> "12.3k" (untuk leaderboard sempit)
function Util.abbreviate(value: number): string
	if value >= 1_000_000 then
		return string.format("%.1fM", value / 1_000_000)
	elseif value >= 1_000 then
		return string.format("%.1fk", value / 1_000)
	end
	return tostring(math.floor(value))
end

function Util.clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

-- Lerp yang aman untuk Vector3, CFrame, number.
function Util.lerp(a: any, b: any, alpha: number): any
	local t = Util.clamp01(alpha)
	if typeof(a) == "number" then
		return a + (b - a) * t
	elseif typeof(a) == "Vector3" then
		return a:Lerp(b, t)
	elseif typeof(a) == "CFrame" then
		return a:Lerp(b, t)
	elseif typeof(a) == "Color3" then
		return a:Lerp(b, t)
	end
	error("Util.lerp: tipe tidak didukung: " .. typeof(a))
end

-- Ease out cubic, dipakai untuk animasi UI & kamera.
function Util.easeOutCubic(t: number): number
	local x = Util.clamp01(t)
	return 1 - (1 - x) ^ 3
end

function Util.easeInOutQuad(t: number): number
	local x = Util.clamp01(t)
	if x < 0.5 then
		return 2 * x * x
	end
	return 1 - (-2 * x + 2) ^ 2 / 2
end

-- ============================================================
-- TABEL
-- ============================================================

function Util.shallowCopy<T>(source: { [any]: T }): { [any]: T }
	local out = {}
	for key, value in source do
		out[key] = value
	end
	return out
end

function Util.count<T>(list: { T }, predicate: ((T) -> boolean)?): number
	if not predicate then
		return #list
	end
	local total = 0
	for _, item in list do
		if predicate(item) then
			total += 1
		end
	end
	return total
end

function Util.sum<T>(list: { T }, mapper: (T) -> number): number
	local total = 0
	for _, item in list do
		total += mapper(item)
	end
	return total
end

function Util.weightedPick<T>(entries: { { value: T, weight: number } }, random: Random?): T?
	if #entries == 0 then
		return nil
	end
	local rng = random or Random.new()
	local total = Util.sum(entries, function(entry)
		return math.max(0, entry.weight)
	end)
	if total <= 0 then
		return entries[1].value
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in entries do
		roll -= math.max(0, entry.weight)
		if roll <= 0 then
			return entry.value
		end
	end
	return entries[#entries].value
end

function Util.shuffle<T>(list: { T }, random: Random?): { T }
	local rng = random or Random.new()
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- ============================================================
-- GEOMETRI
-- ============================================================

-- Hitung kerucut penyebaran (spread) dalam derajat pada arah `direction`.
function Util.spreadDirection(direction: Vector3, spreadDegrees: number, random: Random?): Vector3
	if spreadDegrees <= 0 then
		return direction
	end
	local rng = random or Random.new()
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = math.tan(math.rad(spreadDegrees * math.sqrt(rng:NextNumber())))
	local right = direction:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-3 then
		right = direction:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local up = right:Cross(direction).Unit
	return (direction + right * math.cos(angle) * radius + up * math.sin(angle) * radius).Unit
end

-- Cek apakah dua titik benar-benar berhadapan secara kasar.
function Util.isInFront(origin: Vector3, lookVector: Vector3, target: Vector3, maxDot: number?): boolean
	local toTarget = (target - origin)
	if toTarget.Magnitude < 1e-3 then
		return true
	end
	return lookVector:Dot(toTarget.Unit) >= (maxDot or 0)
end

function Util.distance(a: Vector3, b: Vector3): number
	return (a - b).Magnitude
end

function Util.clampMagnitude(v: Vector3, maxLength: number): Vector3
	local length = v.Magnitude
	if length <= maxLength then
		return v
	end
	return v * (maxLength / length)
end

-- ============================================================
-- INSTANCE
-- ============================================================

function Util.destroyChildren(parent: Instance)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
end

-- Buat part sederhana tanpa boilerplate.
function Util.part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	for key, value in props do
		if key == "Parent" then
			continue
		end
		(p :: any)[key] = value
	end
	p.Parent = props.Parent
	return p
end

-- Cari BasePart bernama tertentu di dalam model (rekursif).
function Util.findBasePart(root: Instance, name: string): BasePart?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

-- ============================================================
-- PLAYER
-- ============================================================

function Util.getCharacterParts(player: Player): (Model?, Humanoid?, HumanoidRootPart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, humanoid, root
end

function Util.isAlive(player: Player): boolean
	local _, humanoid = Util.getCharacterParts(player)
	return humanoid ~= nil and humanoid.Health > 0
end

function Util.getDisplayName(player: Player): string
	return player.DisplayName ~= "" and player.DisplayName or player.Name
end

-- ============================================================
-- RNG
-- ============================================================

local sharedRng = Random.new(math.floor(os.clock() * 100000) % 2147483647)

function Util.random(): Random
	return sharedRng
end

function Util.randomInt(min: number, max: number): number
	return sharedRng:NextInteger(min, max)
end

return Util

end

loaders["Effects"] = function()
-- ==== modul: Effects (src/server/DuelPoint/Game/Effects.luau) ====
--[[
	DuelPoint :: Effects (server)
	Efek visual "murah" yang perlu dibuat di server adalah part anchored
	berumur pendek. Efek berat (particle, tracer) dibuat di client agar
	tidak membanjiri jaringan.
]]

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Effects = {}

local function makePart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(part :: any)[key] = value
	end
	return part
end

-- Flash di lokasi kemenangan ronde.
function Effects.celebration(position: Vector3, color: Color3)
	local ring = makePart({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(position + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.2,
	})
	ring.Parent = Workspace

	local tween = TweenService:Create(ring, TweenInfo.new(1.1, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.4, 26, 26),
		Transparency = 1,
	})
	tween:Play()
	task.delay(1.2, function()
		ring:Destroy()
	end)
end

-- Efek ledakan kecil untuk kill.
function Effects.killBurst(position: Vector3, color: Color3)
	local sphere = makePart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(position),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.1,
	})
	sphere.Parent = Workspace

	TweenService:Create(sphere, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(10, 10, 10),
		Transparency = 1,
	}):Play()
	task.delay(0.5, function()
		sphere:Destroy()
	end)
end

-- Garis lintasan peluru (tracer) yang terlihat oleh server & client.
function Effects.tracer(from: Vector3, to: Vector3, color: Color3)
	local distance = (to - from).Magnitude
	if distance < 1 then
		return
	end
	local tracer = makePart({
		Size = Vector3.new(0.12, 0.12, distance),
		CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
	})
	tracer.Parent = Workspace

	TweenService:Create(tracer, TweenInfo.new(0.12, Enum.EasingStyle.Linear), {
		Transparency = 1,
	}):Play()
	task.delay(0.15, function()
		tracer:Destroy()
	end)
end

-- Impact debu saat peluru mengenai dinding.
function Effects.impact(position: Vector3, normal: Vector3)
	local puff = makePart({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(position + normal * 0.2),
		Color = Color3.fromRGB(210, 205, 195),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.35,
	})
	puff.Parent = Workspace
	TweenService:Create(puff, TweenInfo.new(0.3), {
		Size = Vector3.new(2.4, 2.4, 2.4),
		Transparency = 1,
	}):Play()
	task.delay(0.35, function()
		puff:Destroy()
	end)
end

return Effects

end

loaders["BotService"] = function()
-- ==== modul: BotService (src/server/DuelPoint/Game/BotService.luau) ====
--[[
	DuelPoint :: BotService (server) — mode latihan solo
	Menghadirkan lawan AI ("SPARBOT") agar pemain bisa berduel sendirian,
	tanpa perlu pemain kedua. Cocok untuk main di HP Android.

	Cara kerja:
	- Rig R6 sederhana (part anchored) yang digerakkan dengan PivotTo.
	- Bot bergerak menjaga jarak & strafe, menembak dengan line-of-sight.
	- Semua damage dihitung server (bot -> pemain, pemain -> bot).
	- Bot hidup mati per ronde; skor bot disimpan di DuelService.

	Bot TIDAK memakai raycast client, jadi tidak bisa dimanfaatkan untuk
	menipu server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require_module("Config")
local Log = require_module("Log")
local Net = require_module("Net")
local Util = require_module("Util")

local Effects = require_module("Effects")

local BotService = {}

local BOT_NAME = "SPARBOT"
local BOT_ROOT_NAME = "DuelPointBot"

local model: Model? = nil
local humanoid: Humanoid? = nil
local root: BasePart? = nil
local head: BasePart? = nil
local healthBar: TextLabel? = nil

local state = {
	alive = false,
	frozen = true,
	active = false,
	target = nil :: Player?,
	lastShotAt = 0,
	nextThinkAt = 0,
	strafeDir = 1,
	strafeFlipAt = 0,
	spawnedAt = 0,
}

local duelService: any = nil

-- ============================================================
-- RIG
-- ============================================================

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, transparency: number?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true -- digerakkan lewat PivotTo, bukan fisika
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = transparency or 0
	part.Parent = parent
	return part
end

local function buildHealthBar(targetHead: BasePart)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BotHealth"
	billboard.Size = UDim2.new(0, 90, 0, 34)
	billboard.StudsOffset = Vector3.new(0, 1.8, 0)
	billboard.AlwaysOnTop = true
	billboard.ResetOnSpawn = false
	billboard.Parent = targetHead

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.new(1, 0, 0, 16)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 11
	nameLabel.TextColor3 = Config.COLORS.Danger
	nameLabel.Text = BOT_NAME
	nameLabel.Parent = billboard

	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.Position = UDim2.new(0, 0, 0, 18)
	barBg.Size = UDim2.new(1, 0, 0, 6)
	barBg.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	barBg.BorderSizePixel = 0
	barBg.Parent = billboard
	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(1, 0, 1, 0)
	fill.BackgroundColor3 = Config.COLORS.Danger
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = barBg

	healthBar = nameLabel -- placeholder; fill dicari lewat nama di update
	return billboard
end

local function updateHealthBar(health: number, maxHealth: number)
	if not model then
		return
	end
	local billboard = head and head:FindFirstChild("BotHealth")
	if not billboard then
		return
	end
	local barBg = billboard:FindFirstChild("BarBg")
	local fill = barBg and barBg:FindFirstChild("Fill") :: Frame?
	if fill then
		local ratio = math.clamp(health / math.max(1, maxHealth), 0, 1)
		fill.Size = UDim2.new(ratio, 0, 1, 0)
		fill.BackgroundColor3 = if ratio > 0.5 then Config.COLORS.Danger else Config.COLORS.Accent
	end
end

function BotService.getModel(): Model?
	return model
end

function BotService.isAlive(): boolean
	return state.alive and humanoid ~= nil and humanoid.Health > 0
end

function BotService.isActive(): boolean
	return state.active and BotService.isAlive() and not state.frozen
end

-- ============================================================
-- SPAWN / DESPAWN
-- ============================================================

local function destroyModel()
	if model then
		model:Destroy()
	end
	model = nil
	humanoid = nil
	root = nil
	head = nil
	healthBar = nil
end

function BotService.spawn(cframe: CFrame)
	destroyModel()

	local bot = Instance.new("Model")
	bot.Name = BOT_ROOT_NAME
	bot.Parent = Workspace

	local botRoot = makePart(bot, "HumanoidRootPart", Vector3.new(2, 2, 1), Color3.new(1, 1, 1), 1)
	botRoot.CanQuery = false

	local torso = makePart(bot, "Torso", Vector3.new(2, 2, 1), Color3.fromRGB(48, 52, 64))
	local botHead = makePart(bot, "Head", Vector3.new(1.5, 1.5, 1.5), Color3.fromRGB(58, 62, 76))
	makePart(bot, "LeftArm", Vector3.new(1, 2, 1), Color3.fromRGB(44, 48, 58))
	makePart(bot, "RightArm", Vector3.new(1, 2, 1), Color3.fromRGB(44, 48, 58))
	makePart(bot, "LeftLeg", Vector3.new(1, 2, 1), Color3.fromRGB(36, 40, 50))
	makePart(bot, "RightLeg", Vector3.new(1, 2, 1), Color3.fromRGB(36, 40, 50))

	-- Visor neon khas bot
	local visor = makePart(bot, "Visor", Vector3.new(1.35, 0.32, 0.12), Config.COLORS.Danger, 0)
	visor.Material = Enum.Material.Neon
	visor.CFrame = CFrame.new(0, 0.2, -0.72)

	bot.PrimaryPart = botRoot
	bot:PivotTo(cframe)

	local humanoidObj = Instance.new("Humanoid")
	humanoidObj.RigType = Enum.HumanoidRigType.R6
	humanoidObj.MaxHealth = Config.BOT.MaxHealth
	humanoidObj.Health = Config.BOT.MaxHealth
	humanoidObj.WalkSpeed = 0
	humanoidObj.JumpPower = 0
	humanoidObj.DisplayName = BOT_NAME
	humanoidObj.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoidObj.Parent = bot

	-- Posisikan tiap part relatif ke root (pivot model = root).
	local pivot = botRoot.CFrame
	torso.CFrame = pivot
	botHead.CFrame = pivot * CFrame.new(0, 1.75, 0)
	local leftArm = bot:FindFirstChild("LeftArm") :: BasePart
	local rightArm = bot:FindFirstChild("RightArm") :: BasePart
	local leftLeg = bot:FindFirstChild("LeftLeg") :: BasePart
	local rightLeg = bot:FindFirstChild("RightLeg") :: BasePart
	leftArm.CFrame = pivot * CFrame.new(-1.5, 0, 0)
	rightArm.CFrame = pivot * CFrame.new(1.5, 0, 0)
	leftLeg.CFrame = pivot * CFrame.new(-0.5, -2, 0)
	rightLeg.CFrame = pivot * CFrame.new(0.5, -2, 0)
	visor.CFrame = botHead.CFrame * CFrame.new(0, 0.1, -0.72)

	buildHealthBar(botHead)

	model = bot
	humanoid = humanoidObj
	root = botRoot
	head = botHead
	state.alive = true
	state.frozen = true
	state.active = false
	state.lastShotAt = 0
	state.spawnedAt = os.clock()
	state.strafeDir = if math.random(0, 1) == 0 then -1 else 1
	state.strafeFlipAt = os.clock() + math.random(10, 25) / 10

	humanoidObj.Died:Connect(function()
		BotService.onDied()
	end)
	humanoidObj.HealthChanged:Connect(function(health)
		updateHealthBar(health, humanoidObj.MaxHealth)
	end)

	Log.info("SPARBOT muncul di arena.")
end

function BotService.despawn()
	destroyModel()
	state.alive = false
	state.active = false
	state.frozen = true
end

function BotService.setFrozen(frozen: boolean)
	state.frozen = frozen
	if frozen and humanoid then
		humanoid.WalkSpeed = 0
	end
end

function BotService.setActive(active: boolean)
	state.active = active
	if active and humanoid then
		humanoid.WalkSpeed = Config.BOT.MoveSpeed
		state.spawnedAt = os.clock()
	end
end

function BotService.setTarget(player: Player?)
	state.target = player
end

-- Damage diterima bot. HANYA boleh dipanggil server (DuelService) setelah
-- hit dari pemain divalidasi CombatService.
function BotService.applyDamage(amount: number)
	if not humanoid or not BotService.isAlive() then
		return
	end
	humanoid:TakeDamage(math.max(1, math.floor(amount)))
	updateHealthBar(humanoid.Health, humanoid.MaxHealth)
end

-- ============================================================
-- KEMATIAN
-- ============================================================

function BotService.onDied()
	state.alive = false
	state.active = false
	if root then
		Effects.killBurst(root.Position, Config.COLORS.Accent)
	end
	if model then
		-- Sembunyikan mayat bot.
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanQuery = false
			end
		end
		local botHead = head
		if botHead then
			local billboard = botHead:FindFirstChild("BotHealth")
			if billboard then
				billboard:Destroy()
			end
		end
		task.delay(0.4, function()
			if model then
				model:Destroy()
				model = nil
				humanoid = nil
			end
		end)
	end
	if duelService then
		duelService.handleBotDeath()
	end
end

-- ============================================================
-- AI
-- ============================================================

local function getTargetCharacter(): (Model?, Humanoid?, BasePart?)
	if not state.target then
		return nil, nil, nil
	end
	return Util.getCharacterParts(state.target)
end

local function inArena(position: Vector3): boolean
	local half = Config.ARENA.Size.X / 2 - Config.ARENA.PlayAreaMargin
	return math.abs(position.X) < half and math.abs(position.Z) < half
end

local function hasLineOfSight(from: Vector3, to: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, state.target and state.target.Character or nil }
	params.IgnoreWater = true
	local result = Workspace:Raycast(from, to - from, params)
	return result == nil
end

local function tryShoot(targetRoot: BasePart)
	if not root or not head then
		return
	end
	local now = os.clock()
	local interval = Config.BOT.FireInterval
	if now - state.lastShotAt < interval then
		return
	end
	if now - state.spawnedAt < Config.BOT.ReactionTime then
		return
	end
	state.lastShotAt = now

	-- Akurasi: makin dekat, makin tepat.
	local botPos = head.Position
	local targetPos = targetRoot.Position
	local distance = (targetPos - botPos).Magnitude
	local accuracy = Config.BOT.Accuracy
	if distance < 25 then
		accuracy = math.min(0.95, accuracy + 0.2)
	elseif distance > 70 then
		accuracy = math.max(0.15, accuracy - 0.25)
	end

	local direction = (targetPos - botPos).Unit
	local missChance = 1 - accuracy
	if math.random() < missChance then
		-- Meleset dengan sengaja: geser arah beberapa derajat.
		direction = Util.spreadDirection(direction, 4 + math.random() * 6, Util.random())
	end

	-- Efek tembakan terlihat oleh pemain (posisi bot dikirim langsung).
	local shooter = state.target
	if shooter then
		Net.event("ShotFired"):FireClient(shooter, {
			userId = 0,
			weaponId = "bot",
			fromPosition = botPos,
		})
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true
	local result = Workspace:Raycast(botPos, direction * 260, params)
	local hitPos = result and result.Position or (botPos + direction * 260)

	Effects.tracer(botPos, hitPos, Config.COLORS.Danger)
	if result and result.Instance and result.Instance:IsDescendantOf(targetRoot.Parent :: Instance) then
		-- Kena pemain.
		local character = state.target.Character
		local playerHumanoid = character and character:FindFirstChildOfClass("Humanoid")
		if playerHumanoid and playerHumanoid.Health > 0 then
			local damage = Config.BOT.Damage
			playerHumanoid:TakeDamage(damage)
			Net.event("DamageFeedback"):FireClient(state.target, {
				amount = damage,
				distance = distance,
				weaponId = "bot",
				bodyPart = result.Instance.Name,
				killed = playerHumanoid.Health <= 0,
				headshot = result.Instance.Name == "Head",
				shooterName = BOT_NAME,
				fromPosition = botPos,
			})
			if playerHumanoid.Health <= 0 and duelService then
				duelService.handleBotKillPlayer()
			end
		end
	elseif result then
		Effects.impact(result.Position, result.Normal)
	end
end

local function moveBot(dt: number, targetRoot: BasePart)
	if not model or not root then
		return
	end
	local botPos = root.Position
	local targetPos = targetRoot.Position
	local flatDirection = Vector3.new(targetPos.X - botPos.X, 0, targetPos.Z - botPos.Z)
	local distance = flatDirection.Magnitude
	if distance < 0.5 then
		return
	end
	local forward = flatDirection.Unit

	-- Jaga jarak ideal: mendekat bila terlalu jauh, menjauh bila terlalu dekat.
	local ideal = Config.BOT.PreferredRange
	local radial = 0
	if distance > ideal + 6 then
		radial = 1
	elseif distance < ideal - 6 then
		radial = -0.7
	end

	local strafe = Vector3.new(forward.Z, 0, -forward.X) * state.strafeDir
	if os.clock() > state.strafeFlipAt then
		state.strafeDir = -state.strafeDir
		state.strafeFlipAt = os.clock() + math.random(10, 26) / 10
	end

	local move = (forward * radial + strafe * 0.55)
	if move.Magnitude > 0.01 then
		move = move.Unit * Config.BOT.MoveSpeed * dt
	end

	local nextPos = botPos + move
	nextPos = Vector3.new(
		math.clamp(nextPos.X, -Config.ARENA.Size.X / 2 + 6, Config.ARENA.Size.X / 2 - 6),
		4,
		math.clamp(nextPos.Z, -Config.ARENA.Size.Z / 2 + 6, Config.ARENA.Size.Z / 2 - 6)
	)

	-- Jangan menembus cover: bila jarak dekat & pandangan terhalang, geser samping.
	if not inArena(nextPos) then
		nextPos = botPos
	end

	local lookAt = Vector3.new(targetPos.X, nextPos.Y, targetPos.Z)
	model:PivotTo(CFrame.lookAt(nextPos, lookAt))
end

-- ============================================================
-- LOOP
-- ============================================================

function BotService.bind(service: any)
	duelService = service
end

function BotService.setup()
	task.spawn(function()
		while true do
			local dt = task.wait(0.06)
			if state.active and not state.frozen and BotService.isAlive() and state.target then
				local character, playerHumanoid, playerRoot = getTargetCharacter()
				if character and playerHumanoid and playerRoot and playerHumanoid.Health > 0 then
					moveBot(dt, playerRoot)
					if root and head then
						local canSee = hasLineOfSight(head.Position, playerRoot.Position)
						if canSee then
							tryShoot(playerRoot)
						end
					end
				end
			end
		end
	end)
	Log.info("BotService aktif (mode latihan solo).")
end

function BotService.cleanup()
	BotService.despawn()
	state.target = nil
end

return BotService

end

loaders["CameraController"] = function()
-- ==== modul: CameraController (src/client/DuelPoint/CameraController.luau) ====
--[[
	DuelPoint :: CameraController (client)
	Recoil kamera, shake saat menerima damage, dan efek FOV. Modul ini
	menulis offset ke workspace.CurrentCamera tanpa mengganggu kontrol
	PlayerModule (kamera dihitung setelah modul ini via RenderStepped).
]]

local Workspace = game:GetService("Workspace")

local CameraController = {}

local recoil = Vector3.zero -- (pitch, yaw, roll) tersimpan dalam radian
local shake = 0
local shakeDecay = 5.5
local flashUntil = 0

local function applyOffsets(dt: number, camera: Camera)
	if recoil.Magnitude < 1e-4 and shake <= 0 then
		return
	end
	-- Offset pitch/yaw diterapkan langsung ke CFrame kamera.
	local pitch = recoil.X
	local yaw = recoil.Y
	local roll = recoil.Z
	if shake > 0 then
		shake = math.max(0, shake - dt * shakeDecay)
		local magnitude = shake * 0.01
		pitch += math.sin(os.clock() * 40) * magnitude * 0.4
		yaw += math.cos(os.clock() * 33) * magnitude * 0.4
		roll += math.sin(os.clock() * 27) * magnitude
	end
	camera.CFrame = camera.CFrame * CFrame.Angles(pitch, yaw, roll)
end

local function decayRecoil(dt: number)
	recoil = recoil:Lerp(Vector3.zero, math.min(1, dt * 10))
	shake = math.max(0, shake - dt * shakeDecay * 0.5)
end

function CameraController.addRecoil(degrees: number)
	recoil += Vector3.new(math.rad(degrees) * 0.55, math.rad(degrees) * 0.12, 0)
end

-- Panggil di RenderStepped SETELAH kamera dihitung PlayerModule.
function CameraController.update(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	applyOffsets(dt, camera)
	decayRecoil(dt)
end

function CameraController.addShake(amount: number)
	shake = math.min(3, shake + amount)
end

function CameraController.ping(color: Color3?)
	-- Sedikit getar saat menerima damage (tujuan: feedback, bukan gangguan).
	shake = math.min(3, shake + 0.8)
end

return CameraController

end

loaders["WeaponPhysics"] = function()
-- ==== modul: WeaponPhysics (src/shared/DuelPoint/WeaponPhysics.luau) ====
--[[
	DuelPoint :: WeaponPhysics
	Perhitungan statistik senjata yang dipakai bersama oleh server & client:
	damage falloff, hit-group, dan validasi tembakan. Dengan begini angka
	damage di HUD dan damage sungguhan tidak mungkin berbeda.
]]

local Config = require_module("Config")
local Util = require_module("Util")

local WeaponPhysics = {}

-- Kelipatan damage per bagian tubuh.
WeaponPhysics.HIT_GROUPS = {
	Head = 1.85, -- headshot
	Torso = 1.0,
	UpperTorso = 1.0,
	LowerTorso = 1.0,
	HumanoidRootPart = 1.0,
	LeftArm = 0.85,
	RightArm = 0.85,
	LeftLeg = 0.8,
	RightLeg = 0.8,
	LeftUpperArm = 0.85,
	RightUpperArm = 0.85,
	LeftLowerArm = 0.85,
	RightLowerArm = 0.85,
	LeftHand = 0.85,
	RightHand = 0.85,
	LeftFoot = 0.8,
	RightFoot = 0.8,
	LeftUpperLeg = 0.8,
	RightUpperLeg = 0.8,
	LeftLowerLeg = 0.8,
	RightLowerLeg = 0.8,
}

function WeaponPhysics.getHitMultiplier(partName: string): number
	return WeaponPhysics.HIT_GROUPS[partName] or 1.0
end

function WeaponPhysics.isHeadshot(partName: string): boolean
	return partName == "Head"
end

-- Damage setelah falloff jarak.
-- `distance` dalam stud, `range` jarak maksimum senjata.
function WeaponPhysics.computeDamage(def: Config.WeaponDef, distance: number): number
	local falloffStart = def.FalloffStart
	if distance <= falloffStart then
		return def.Damage
	end
	if distance >= def.Range then
		return def.Damage * def.FalloffMin
	end
	local alpha = (distance - falloffStart) / math.max(1e-3, def.Range - falloffStart)
	local factor = 1 + (def.FalloffMin - 1) * alpha
	return def.Damage * factor
end

-- Damage akhir untuk satu hit, dibulatkan ke integer agar HUD stabil.
function WeaponPhysics.computeHitDamage(def: Config.WeaponDef, distance: number, partName: string): (number, boolean)
	local base = WeaponPhysics.computeDamage(def, distance)
	local multiplier = WeaponPhysics.getHitMultiplier(partName)
	local damage = math.max(1, math.floor(base * multiplier + 0.5))
	return damage, WeaponPhysics.isHeadshot(partName)
end

-- Validasi hit dari client. Server tetap otoritatif: klien hanya boleh
-- melaporkan "aku mengenai part X pada waktu Y", bukan damage.
-- Mengembalikan (valid, alasan).
function WeaponPhysics.validateHit(
	def: Config.WeaponDef,
	shooterPosition: Vector3,
	shooterLook: Vector3,
	hitPosition: Vector3
): (boolean, string)
	local distance = (hitPosition - shooterPosition).Magnitude
	if distance > Config.NET.MaxHitDistance then
		return false, "terlalu jauh"
	end
	if distance > def.Range + Config.NET.HitValidationSlack then
		return false, "di luar jangkauan"
	end
	-- Toleransi sudut: tembakan harus mengarah ke titik hit.
	local toHit = (hitPosition - shooterPosition)
	if toHit.Magnitude > 4 then
		local dot = shooterLook:Dot(toHit.Unit)
		-- Cos dari 55 derajat, toleran terhadap lead/flick cepat.
		if dot < 0.57 then
			return false, "tidak searah pandangan"
		end
	end
	return true, "ok"
end

-- Cari tahu jarak efektif + arah untuk raycast tembakan.
-- Hitung spacing peluru shotgun dalam bentuk titik pada target plane
-- (dipakai untuk efek visual & server spread logika).
function WeaponPhysics.sampleShotgunPattern(def: Config.WeaponDef, random: Random?): { Vector3 }
	local pellets = def.Pellets or 1
	local spread = def.PelletSpread or 0
	local rng = random or Random.new()
	local points = {}
	for i = 1, pellets do
		local angle = rng:NextNumber(0, math.pi * 2)
		-- distribusi cincin supaya konsisten terlihat seperti pattern
		local radius = (i / pellets) * spread
		points[i] = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
	end
	return points
end

-- Konversi WeaponDef ke format yang aman dikirim ke client (tanpa fungsi).
function WeaponPhysics.toClient(def: Config.WeaponDef)
	return {
		Id = def.Id,
		Name = def.Name,
		Category = def.Category,
		Price = def.Price,
		Damage = def.Damage,
		FireRate = def.FireRate,
		Automatic = def.Automatic,
		Range = def.Range,
		FalloffStart = def.FalloffStart,
		FalloffMin = def.FalloffMin,
		Spread = def.Spread,
		SpreadAim = def.SpreadAim,
		AimTime = def.AimTime,
		AimZoom = def.AimZoom,
		ReloadTime = def.ReloadTime,
		MagSize = def.MagSize,
		Kickback = def.Kickback,
		Pellets = def.Pellets,
		PelletSpread = def.PelletSpread,
		Stats = Util.shallowCopy(def.Stats),
		Colors = { Main = def.Colors.Main, Accent = def.Colors.Accent },
		Description = def.Description,
		Speed = def.Speed,
	}
end

return WeaponPhysics

end

loaders["ProfileStore"] = function()
-- ==== modul: ProfileStore (src/server/DuelPoint/ProfileStore.luau) ====
--[[
	DuelPoint :: ProfileStore (server)
	Menyimpan progres pemain (rating, total match, total kill, cash terbaik).

	PENTING: DataStore tidak bisa dipakai di Studio kecuali "Enable Studio
	Access to API Services" dinyalakan. ProfileStore menangani itu dengan
	fallback ke memori selama sesi, jadi game tetap bisa dites.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")
local Log = require_module("Log")

local STORE_NAME = "DuelPoint_Profiles_v1"

export type Profile = {
	rating: number,
	matches: number,
	wins: number,
	losses: number,
	kills: number,
	deaths: number,
	bestCash: number,
	bestStreak: number,
	version: number,
}

local DEFAULT_PROFILE: Profile = {
	rating = 0,
	matches = 0,
	wins = 0,
	losses = 0,
	kills = 0,
	deaths = 0,
	bestCash = 0,
	bestStreak = 0,
	version = 1,
}

local ProfileStore = {}

local store: DataStore? = nil
local enabled = false
local profiles: { [number]: Profile } = {}
local dirty: { [number]: boolean } = {}

function ProfileStore.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and result then
		store = result
		enabled = true
	else
		enabled = false
		Log.warn("DataStore tidak tersedia, progres hanya disimpan di memori sesi ini.", result)
	end
end

function ProfileStore.isEnabled(): boolean
	return enabled
end

local function newProfile(): Profile
	return table.clone(DEFAULT_PROFILE)
end

local function sanitize(data: any): Profile
	if typeof(data) ~= "table" then
		return newProfile()
	end
	local profile = newProfile()
	for key in DEFAULT_PROFILE do
		local value = (data :: any)[key]
		if key == "version" then
			profile.version = 1
		elseif typeof(value) == "number" and value == value and value >= 0 then
			(profile :: any)[key] = math.floor(value)
		end
	end
	return profile
end

local function keyFor(player: Player): string
	return `p_{player.UserId}`
end

function ProfileStore.load(player: Player): Profile
	if profiles[player.UserId] then
		return profiles[player.UserId]
	end

	local profile = newProfile()
	if enabled and store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(keyFor(player))
		end)
		if ok and result ~= nil then
			profile = sanitize(result)
		elseif not ok then
			Log.warn(`Gagal memuat profil {player.Name}: {result}`)
		end
	end
	profiles[player.UserId] = profile
	return profile
end

function ProfileStore.get(player: Player): Profile?
	return profiles[player.UserId]
end

function ProfileStore.markDirty(player: Player)
	if profiles[player.UserId] then
		dirty[player.UserId] = true
	end
end

function ProfileStore.addMatch(player: Player, won: boolean, kills: number, deaths: number, cash: number)
	local profile = ProfileStore.load(player)
	profile.matches += 1
	profile.kills += math.max(0, math.floor(kills))
	profile.deaths += math.max(0, math.floor(deaths))
	if won then
		profile.wins += 1
		profile.rating += Config.RANK.WinBonus
	else
		profile.losses += 1
		profile.rating += Config.RANK.BasePoints
	end
	profile.rating = math.max(Config.RANK.RatingFloor, profile.rating)
	profile.bestCash = math.max(profile.bestCash, math.floor(cash))
	ProfileStore.markDirty(player)
	return profile
end

function ProfileStore.updateBestStreak(player: Player, streak: number)
	local profile = ProfileStore.load(player)
	profile.bestStreak = math.max(profile.bestStreak, math.floor(streak))
	ProfileStore.markDirty(player)
end

function ProfileStore.save(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	if enabled and store and dirty[player.UserId] then
		local ok, err = pcall(function()
			(store :: DataStore):SetAsync(keyFor(player), profile)
		end)
		if not ok then
			Log.warn(`Gagal menyimpan profil {player.Name}: {err}`)
		else
			dirty[player.UserId] = false
		end
	end
end

function ProfileStore.release(player: Player)
	ProfileStore.save(player)
	profiles[player.UserId] = nil
	dirty[player.UserId] = nil
end

function ProfileStore.saveAll()
	for userId in profiles do
		local player = Players:GetPlayerByUserId(userId)
		if player then
			ProfileStore.save(player)
		end
	end
end

-- Simpan berkala tiap 120 detik untuk pemain yang sedang online.
function ProfileStore.startAutoSave()
	ProfileStore.init()

	Players.PlayerAdded:Connect(function(player)
		ProfileStore.load(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		ProfileStore.release(player)
	end)

	task.spawn(function()
		while true do
			task.wait(120)
			ProfileStore.saveAll()
		end
	end)

	if RunService:IsStudio() then
		Log.info("Studio terdeteksi, profil memakai penyimpanan memori bila API Services mati.")
	end
end

function ProfileStore.publicView(profile: Profile)
	return {
		rating = profile.rating,
		matches = profile.matches,
		wins = profile.wins,
		losses = profile.losses,
		kills = profile.kills,
		deaths = profile.deaths,
		bestCash = profile.bestCash,
		bestStreak = profile.bestStreak,
		tier = Config.getTier(profile.rating).Name,
		tierColor = Config.getTier(profile.rating).Color,
	}
end

return ProfileStore

end

loaders["Loadout"] = function()
-- ==== modul: Loadout (src/server/DuelPoint/Loadout.luau) ====
--[[
	DuelPoint :: Loadout (server)
	Mengelola uang, senjata aktif, senjata yang dimiliki, dan upgrade
	utilitas untuk setiap pemain dalam satu match.

	Semua perubahan loadout dilakukan di server lewat sini; client hanya
	mengirim niat ("pilih smg", "beli armor") melalui remote.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")
local ProfileStore = require_module("ProfileStore")

export type Loadout = {
	cash: number,
	weaponId: string,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
}

local Loadout = {}

local byPlayer: { [Player]: Loadout } = {}

-- Cash awal: gabungan uang dasar + bonus dari rating (maks 2x).
function Loadout.computeStartCash(rating: number): number
	local bonus = math.min(Config.ECONOMY.StartCash, rating * 2)
	return Config.ECONOMY.StartCash + bonus
end

local function freshLoadout(startCash: number?): Loadout
	local loadout: Loadout = {
		cash = startCash or Config.ECONOMY.StartCash,
		weaponId = "pistol",
		owned = { pistol = true },
		utilityLevels = { armor = 0, ammo = 0, stim = 0, boots = 0 },
	}
	return loadout
end

function Loadout.get(player: Player): Loadout?
	return byPlayer[player]
end

function Loadout.create(player: Player, startCash: number?): Loadout
	local loadout = freshLoadout(startCash)
	byPlayer[player] = loadout
	return loadout
end

function Loadout.remove(player: Player)
	byPlayer[player] = nil
end

function Loadout.reset(loadout: Loadout, startCash: number?)
	loadout.cash = startCash or Config.ECONOMY.StartCash
	loadout.weaponId = "pistol"
	loadout.owned = { pistol = true }
	loadout.utilityLevels = { armor = 0, ammo = 0, stim = 0, boots = 0 }
end

-- ============================================================
-- KEUANGAN
-- ============================================================

function Loadout.addCash(loadout: Loadout, amount: number): number
	loadout.cash = Config.clampCash(loadout.cash + amount)
	Loadout.syncProfile(loadout)
	return loadout.cash
end

function Loadout.canAfford(loadout: Loadout, price: number): boolean
	return loadout.cash >= price
end

-- ============================================================
-- SENJATA
-- ============================================================

function Loadout.trySelectWeapon(player: Player, weaponId: string): (boolean, string)
	local loadout = byPlayer[player]
	if not loadout then
		return false, "Belum ada match."
	end
	local def = Config.getWeapon(weaponId)
	if not def then
		return false, "Senjata tidak dikenal."
	end
	if not loadout.owned[weaponId] then
		-- Beli sekaligus bila uangnya cukup.
		if not Loadout.canAfford(loadout, def.Price) then
			return false, "Uang tidak cukup."
		end
		loadout.cash -= def.Price
		loadout.owned[weaponId] = true
	end
	if loadout.weaponId == weaponId then
		return true, "already"
	end
	loadout.weaponId = weaponId
	Loadout.syncProfile(loadout)
	return true, "ok"
end

function Loadout.getWeaponDef(loadout: Loadout): Config.WeaponDef
	return Config.getWeapon(loadout.weaponId) or Config.getWeapon("pistol") :: Config.WeaponDef
end

-- ============================================================
-- UTILITAS
-- ============================================================

function Loadout.tryBuyUtility(player: Player, utilityId: string): (boolean, string, number)
	local loadout = byPlayer[player]
	if not loadout then
		return false, "Belum ada match.", 0
	end
	local price = Config.UTIL_PRICES[utilityId]
	local maxLevel = Config.UTIL_MAX_LEVEL[utilityId]
	if not price or not maxLevel then
		return false, "Upgrade tidak dikenal.", 0
	end
	local level = loadout.utilityLevels[utilityId] or 0
	if level >= maxLevel then
		return false, "Sudah level maksimum.", level
	end
	local cost = math.floor(price * (1 + level * 0.75))
	if not Loadout.canAfford(loadout, cost) then
		return false, "Uang tidak cukup.", level
	end
	loadout.cash -= cost
	loadout.utilityLevels[utilityId] = level + 1
	Loadout.syncProfile(loadout)
	return true, "ok", level + 1
end

-- ============================================================
-- EFEK UTILITAS
-- ============================================================

function Loadout.getMaxHealth(loadout: Loadout): number
	local level = loadout.utilityLevels.armor or 0
	return Config.DUEL.MaxHealth + level * 35
end

function Loadout.getMagMultiplier(loadout: Loadout): number
	local level = loadout.utilityLevels.ammo or 0
	return 1 + level * 0.5
end

function Loadout.getSpeedMultiplier(loadout: Loadout): number
	local stim = loadout.utilityLevels.stim or 0
	local boots = loadout.utilityLevels.boots or 0
	return 1 + stim * 0.12 + boots * 0.05
end

function Loadout.getJumpMultiplier(loadout: Loadout): number
	local boots = loadout.utilityLevels.boots or 0
	return 1 + boots * 0.12
end

-- ============================================================
-- PROFIL & SINKRONISASI
-- ============================================================

function Loadout.syncProfile(loadout: Loadout)
	-- bestCash disimpan di profil; kita temukan pemilik loadout ini.
	for player, entry in byPlayer do
		if entry == loadout then
			local profile = ProfileStore.get(player)
			if profile and loadout.cash > profile.bestCash then
				profile.bestCash = loadout.cash
				ProfileStore.markDirty(player)
			end
			break
		end
	end
end

function Loadout.getOwner(loadout: Loadout): Player?
	for player, entry in byPlayer do
		if entry == loadout then
			return player
		end
	end
	return nil
end

function Loadout.toClient(loadout: Loadout)
	local def = Loadout.getWeaponDef(loadout)
	return {
		cash = loadout.cash,
		weaponId = loadout.weaponId,
		weaponName = def.Name,
		owned = table.clone(loadout.owned),
		utilityLevels = table.clone(loadout.utilityLevels),
		stats = {
			maxHealth = Loadout.getMaxHealth(loadout),
			magMultiplier = Loadout.getMagMultiplier(loadout),
			speedMultiplier = Loadout.getSpeedMultiplier(loadout),
			jumpMultiplier = Loadout.getJumpMultiplier(loadout),
			magSize = math.floor(def.MagSize * Loadout.getMagMultiplier(loadout) + 0.5),
		},
	}
end

return Loadout

end

loaders["CombatService"] = function()
-- ==== modul: CombatService (src/server/DuelPoint/CombatService.luau) ====
--[[
	DuelPoint :: CombatService (server)
	Server otoritatif untuk semua damage.

	Alur:
	1. Client menembak -> mengirim FireShot (untuk audio/efek ke lawan)
	2. Client melakukan raycast lokal untuk umpan balik instan
	3. Client mengirim ReportHit berisi part target + posisi hit
	4. Server memvalidasi jarak, arah pandangan, amunisi, dan rate of fire
	   sebelum mengurangi HP lawan.

	Tidak ada damage yang diterapkan tanpa validasi.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")
local Net = require_module("Net")
local WeaponPhysics = require_module("WeaponPhysics")
local Log = require_module("Log")

local Loadout = require_module("Loadout")
local ProfileStore = require_module("ProfileStore")

local CombatService = {}

local activeDuel: any = nil -- set oleh DuelService melalui bind()

-- state per player
type ShooterState = {
	lastShotAt: number,
	lastShotId: number,
	ammo: number,
	reloading: boolean,
	reloadToken: number,
	lastHitAt: { [string]: number },

	-- Amunisi dihitung saat pemain MENEMBAK (FireShot) lalu hit divalidasi
	-- terhadap "tembakan sah" terakhir. Ini membuat client dan server
	-- tidak bisa berbeda hitungan hanya karena urutan remote.
}

local state: { [Player]: ShooterState } = {}

local function now(): number
	return os.clock()
end

local function getState(player: Player): ShooterState
	local s = state[player]
	if not s then
		s = {
			lastShotAt = 0,
			lastShotId = 0,
			ammo = 0,
			reloading = false,
			reloadToken = 0,
			lastHitAt = {},
		}
		state[player] = s
	end
	return s
end

-- ============================================================
-- SETUP
-- ============================================================

function CombatService.bind(duelService: any)
	activeDuel = duelService
end

function CombatService.setupPlayer(player: Player)
	local s = getState(player)
	s.ammo = CombatService.getMagSize(player)
	s.reloading = false
	s.lastShotAt = 0
	s.lastHitAt = {}
end

function CombatService.removePlayer(player: Player)
	state[player] = nil
end

function CombatService.resetState()
	table.clear(state)
end

function CombatService.getMagSize(player: Player): number
	local loadout = Loadout.get(player)
	if not loadout then
		return 12
	end
	local def = Loadout.getWeaponDef(loadout)
	return math.floor(def.MagSize * Loadout.getMagMultiplier(loadout) + 0.5)
end

function CombatService.getAmmo(player: Player): number
	return getState(player).ammo
end

function CombatService.refillAmmo(player: Player)
	local s = getState(player)
	s.ammo = CombatService.getMagSize(player)
	s.reloading = false
	s.reloadToken += 1
end

-- ============================================================
-- RELOAD
-- ============================================================

function CombatService.reload(player: Player)
	local loadout = Loadout.get(player)
	if not loadout then
		return
	end
	local s = getState(player)
	if s.reloading or not activeDuel or not activeDuel.isCombatActive() then
		return
	end
	local magSize = CombatService.getMagSize(player)
	if s.ammo >= magSize then
		return
	end
	local def = Loadout.getWeaponDef(loadout)
	s.reloading = true
	s.reloadToken += 1
	local token = s.reloadToken
	task.delay(def.ReloadTime, function()
		if not player.Parent then
			return
		end
		local current = getState(player)
		if current.reloadToken ~= token or not current.reloading then
			return
		end
		current.reloading = false
		current.ammo = CombatService.getMagSize(player)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reload",
			ammo = current.ammo,
			magSize = CombatService.getMagSize(player),
		})
	end)
end

-- ============================================================
-- FIRE (untuk efek, bukan damage)
-- ============================================================

function CombatService.fire(player: Player, aimDirection: unknown)
	local loadout = Loadout.get(player)
	if not loadout or not activeDuel or not activeDuel.isCombatActive() then
		return
	end
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt < 1 / 40 then
		return -- proteksi spam
	end
	s.lastShotAt = t
	if s.reloading then
		return
	end
	if s.ammo <= 0 then
		CombatService.reload(player)
		return
	end
	s.ammo -= 1
	s.lastShotId += 1

	local def = Loadout.getWeaponDef(loadout)
	local opponent = activeDuel.getOpponent(player)
	local pellets = def.Pellets or 1

	-- Broadcast tembakan ke lawan: mereka melihat & mendengar tembakan.
	if opponent then
		Net.event("ShotFired"):FireClient(opponent, {
			userId = player.UserId,
			weaponId = def.Id,
			ammo = s.ammo,
			pellets = pellets,
		})
	end

	-- Konfirmasi ke penembak (HUD amunisi resmi).
	Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
		type = "ammo",
		ammo = s.ammo,
		magSize = CombatService.getMagSize(player),
		automatic = def.Automatic,
	})

	if s.ammo == 0 then
		CombatService.reload(player)
	end
end

-- ============================================================
-- HIT REPORT + DAMAGE
-- ============================================================

function CombatService.reportHit(player: Player, targetPart: Instance?, hitPosition: Vector3?, normal: Vector3?)
	if not activeDuel or not activeDuel.isCombatActive() then
		return
	end

	-- Mode latihan: target adalah model bot.
	local botModel = activeDuel.getBotModel and activeDuel.getBotModel()
	if botModel and targetPart and targetPart:IsDescendantOf(botModel) then
		CombatService.reportBotHit(player, targetPart, hitPosition)
		return
	end

	local target = activeDuel.getOpponent(player)
	if not target or not targetPart then
		return
	end
	local targetCharacter = target.Character
	if not targetCharacter then
		return
	end
	local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if not targetPart:IsDescendantOf(targetCharacter) or not targetPart:IsA("BasePart") then
		return
	end

	local loadout = Loadout.get(player)
	if not loadout then
		return
	end
	local myCharacter = player.Character
	local myHumanoid = myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myRoot or not myHumanoid or myHumanoid.Health <= 0 then
		return
	end

	local def = Loadout.getWeaponDef(loadout)
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt > 1 / math.max(1, def.FireRate) + 0.35 then
		-- Hit datang tanpa tembakan yang sah baru-baru ini.
		return
	end

	local origin = myRoot.Position
	local look = (myCharacter :: Model):GetPivot().LookVector
	local hitPos = hitPosition or (targetPart :: BasePart).Position

	local valid, reason = WeaponPhysics.validateHit(def, origin, look, hitPos)
	if not valid then
		if Config.HUD.ShowDebug then
			Log.warn(`Hit ditolak dari {player.Name}: {reason}`)
		end
		return
	end

	-- Anti double-hit: peluru yang sama boleh mengenai part yang sama
	-- maksimal sekali. Pellet shotgun yang mengenai part berbeda tetap sah.
	local partKey = targetPart.Name
	local lastHit = s.lastHitAt[partKey] or 0
	local window = if (def.Pellets or 1) > 1 then 0.02 else 0.06
	if t - lastHit < window then
		return
	end
	s.lastHitAt[partKey] = t

	local distance = (hitPos - origin).Magnitude
	local damage, headshot = WeaponPhysics.computeHitDamage(def, distance, targetPart.Name)

	humanoid:TakeDamage(damage)
	local killed = humanoid.Health <= 0

	Net.event("DamageFeedback"):FireClient(target, {
		amount = damage,
		distance = distance,
		weaponId = def.Id,
		bodyPart = targetPart.Name,
		killed = killed,
		headshot = headshot,
		shooterName = player.DisplayName,
		fromPosition = origin,
	})
	Net.event("HitConfirm"):FireClient(player, {
		kind = killed and "kill" or (headshot and "headshot" or "normal"),
		damage = damage,
		position = hitPos,
	})

	if killed then
		activeDuel.handleKill(player, target, def.Id)
	end
end

-- Validasi hit terhadap bot (tetap server-authoritative).
function CombatService.reportBotHit(player: Player, targetPart: Instance, hitPosition: Vector3?)
	local loadout = Loadout.get(player)
	local myCharacter = player.Character
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not loadout or not myRoot then
		return
	end
	local def = Loadout.getWeaponDef(loadout)
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt > 1 / math.max(1, def.FireRate) + 0.35 then
		return
	end
	local botPosition = (targetPart :: BasePart).Position
	local hitPos = hitPosition or botPosition
	local origin = myRoot.Position
	local look = (myCharacter :: Model):GetPivot().LookVector

	local valid = WeaponPhysics.validateHit(def, origin, look, hitPos)
	if not valid then
		return
	end

	local partKey = targetPart.Name
	local lastHit = s.lastHitAt[partKey] or 0
	local window = if (def.Pellets or 1) > 1 then 0.02 else 0.06
	if t - lastHit < window then
		return
	end
	s.lastHitAt[partKey] = t

	local distance = (hitPos - origin).Magnitude
	local damage = WeaponPhysics.computeHitDamage(def, distance, targetPart.Name)
	if activeDuel and activeDuel.onBotDamaged then
		activeDuel.onBotDamaged(damage, targetPart.Name)
	end
end

return CombatService

end

loaders["MapBuilder"] = function()
-- ==== modul: MapBuilder (src/server/DuelPoint/MapBuilder.luau) ====
--[[
	DuelPoint :: MapBuilder (server)
	Membangun arena duel secara prosedural supaya proyek bisa langsung
	dijalankan tanpa aset tambahan.

	Struktur:
	- Platform utama dengan border
	- 4 platform sudut (jump pad feel) + cover batu
	- Menara tengah dengan tangga
	- Jalan sempit (catwalk) menghubungkan menara ke dua sisi
	- Spawn point di dua ujung berlawanan

	Semua Instance baru ditaruh di Workspace/DuelArena.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require_module("Config")
local Util = require_module("Util")

local MapBuilder = {}

local ROOT_NAME = "DuelArena"

-- Level permukaan lantai arena. Semua bangunan dibangun relatif terhadap
-- GROUND = 0 (permukaan atas lantai), sehingga tidak ada part yang salah Y.
local GROUND = 0

local PALETTE = {
	floor = Color3.fromRGB(38, 41, 50),
	floorAccent = Color3.fromRGB(58, 63, 76),
	border = Color3.fromRGB(24, 26, 32),
	cover = Color3.fromRGB(52, 57, 68),
	coverAccent = Color3.fromRGB(255, 196, 76),
	tower = Color3.fromRGB(44, 48, 60),
	spawn = Color3.fromRGB(96, 220, 180),
	spawnEnemy = Color3.fromRGB(255, 84, 112),
	neon = Color3.fromRGB(255, 196, 76),
}

local function ensureRoot(): Folder
	local existing = Workspace:FindFirstChild(ROOT_NAME)
	if existing and existing:IsA("Folder") then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = ROOT_NAME
	folder.Parent = Workspace
	return folder
end

local function makeBlock(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = true
	part.Parent = parent
	return part
end

local function makeWedge(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.Parent = parent
	return part
end

local function makeNeon(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	return makeBlock(parent, size, cframe, color, Enum.Material.Neon)
end

-- ============================================================
-- LIGHTING / ATMOSFER
-- ============================================================

local function setupLighting()
	local lighting = game:GetService("Lighting")
	lighting.Ambient = Color3.fromRGB(70, 74, 88)
	lighting.OutdoorAmbient = Color3.fromRGB(60, 64, 80)
	lighting.Brightness = 2.2
	lighting.ClockTime = 18.4
	lighting.GeographicLatitude = 18
	lighting.ExposureCompensation = 0.15
	lighting.EnvironmentDiffuseScale = 0.4
	lighting.EnvironmentSpecularScale = 0.6

	local atmosphere = lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.15
	atmosphere.Color = Color3.fromRGB(199, 190, 173)
	atmosphere.Decay = Color3.fromRGB(106, 112, 125)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2
	atmosphere.Parent = lighting

	local bloom = lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 20
	bloom.Threshold = 1.1
	bloom.Parent = lighting

	local colorCorrection = lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.12
	colorCorrection.TintColor = Color3.fromRGB(255, 249, 240)
	colorCorrection.Parent = lighting

	local sunRays = lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	sunRays.Intensity = 0.08
	sunRays.Spread = 0.6
	sunRays.Parent = lighting
end

-- ============================================================
-- BANGUNAN
-- ============================================================

local function buildFloor(root: Folder): Part
	local size = Config.ARENA.Size
	local thickness = Config.ARENA.FloorThickness
	local floor = makeBlock(
		root,
		Vector3.new(size.X, thickness, size.Z),
		CFrame.new(0, GROUND - thickness / 2, 0),
		PALETTE.floor,
		Enum.Material.Concrete
	)
	floor.Name = "ArenaFloor"

	-- Garis neon di sekeliling lantai, sedikit di atas permukaan.
	local y = GROUND + 0.15
	local lineLength = size.Z / 2 - 4
	for _, cframe in {
		CFrame.new(0, y, size.Z / 2) * CFrame.Angles(0, 0, 0),
		CFrame.new(0, y, -size.Z / 2),
		CFrame.new(size.X / 2, y, 0) * CFrame.Angles(0, math.rad(90), 0),
		CFrame.new(-size.X / 2, y, 0) * CFrame.Angles(0, math.rad(90), 0),
	} do
		makeNeon(root, Vector3.new(lineLength, 0.3, 0.4), cframe, PALETTE.neon)
	end

	return floor
end

local function buildBorder(root: Folder)
	local size = Config.ARENA.Size
	local height = 12
	local thickness = 3
	local y = GROUND + height / 2
	local offsets = {
		{ Vector3.new(size.X / 2 + thickness / 2, y, 0), Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ Vector3.new(-size.X / 2 - thickness / 2, y, 0), Vector3.new(thickness, height, size.Z + thickness * 2) },
		{ Vector3.new(0, y, size.Z / 2 + thickness / 2), Vector3.new(size.X + thickness * 2, height, thickness) },
		{ Vector3.new(0, y, -size.Z / 2 - thickness / 2), Vector3.new(size.X + thickness * 2, height, thickness) },
	}
	for index, entry in offsets do
		local wall = makeBlock(root, entry[2], CFrame.new(entry[1]), PALETTE.border, Enum.Material.Metal)
		wall.Name = `Border{index}`
		wall.Transparency = 0.15
	end
end

local function buildCover(root: Folder)
	local layout = {
		{ Vector3.new(-30, 0, -18), Vector3.new(8, 5, 6), true },
		{ Vector3.new(30, 0, 18), Vector3.new(8, 5, 6), true },
		{ Vector3.new(-14, 0, 32), Vector3.new(10, 3.5, 3), false },
		{ Vector3.new(14, 0, -32), Vector3.new(10, 3.5, 3), false },
		{ Vector3.new(-42, 0, 20), Vector3.new(3, 6, 12), false },
		{ Vector3.new(42, 0, -20), Vector3.new(3, 6, 12), false },
		{ Vector3.new(0, 0, 44), Vector3.new(14, 4, 3), true },
		{ Vector3.new(0, 0, -44), Vector3.new(14, 4, 3), true },
		{ Vector3.new(-52, 0, -42), Vector3.new(6, 8, 6), true },
		{ Vector3.new(52, 0, 42), Vector3.new(6, 8, 6), true },
	}
	for index, entry in layout do
		local pos = entry[1] :: Vector3
		local size = entry[2] :: Vector3
		local accented = entry[3] :: boolean
		local y = GROUND + size.Y / 2

		local block = makeBlock(root, size, CFrame.new(pos + Vector3.new(0, y, 0)), PALETTE.cover, Enum.Material.Concrete)
		block.Name = `Cover{index}`

		if accented then
			-- Garis aksen di puncak cover
			local line = makeNeon(
				root,
				Vector3.new(size.X + 0.2, 0.2, 0.25),
				CFrame.new(pos.x, y + size.Y / 2 + 0.1, pos.z),
				PALETTE.coverAccent
			)
			line.Name = `CoverAccent{index}`
		end
	end
end

local function buildCornerPlatforms(root: Folder)
	local corners = {
		Vector3.new(-58, 0, -58),
		Vector3.new(58, 0, 58),
	}
	for index, base in corners do
		local deckHeight = GROUND + 6
		local platform = makeBlock(
			root,
			Vector3.new(16, 1, 16),
			CFrame.new(base.x, deckHeight, base.z),
			PALETTE.floorAccent,
			Enum.Material.Metal
		)
		platform.Name = `CornerPlatform{index}`

		-- tiang penyangga dari lantai ke platform
		local columnHeight = deckHeight - GROUND
		makeBlock(
			root,
			Vector3.new(1.5, columnHeight, 1.5),
			CFrame.new(base.x + 6, GROUND + columnHeight / 2, base.z + 6),
			PALETTE.border,
			Enum.Material.Metal
		)
		makeBlock(
			root,
			Vector3.new(1.5, columnHeight, 1.5),
			CFrame.new(base.x - 6, GROUND + columnHeight / 2, base.z - 6),
			PALETTE.border,
			Enum.Material.Metal
		)

		-- ramp landai dari lantai ke platform
		local ramp = makeWedge(
			root,
			Vector3.new(6, 1, 18),
			CFrame.new(base.x - 8, GROUND + 3, base.z) * CFrame.Angles(0, 0, math.rad(-25)),
			PALETTE.cover
		)
		ramp.Name = `Ramp{index}`
	end
end

local function buildTower(root: Folder)
	local height = 14
	local column = makeBlock(
		root,
		Vector3.new(10, height, 10),
		CFrame.new(0, GROUND + height / 2, 0),
		PALETTE.tower,
		Enum.Material.Metal
	)
	column.Name = "TowerCore"

	local deckY = GROUND + height
	makeBlock(root, Vector3.new(14, 1, 14), CFrame.new(0, deckY, 0), PALETTE.floorAccent, Enum.Material.Metal).Name = "TowerDeck"

	-- Railing deck
	for _, offset in { Vector3.new(0, 0, 7), Vector3.new(0, 0, -7), Vector3.new(7, 0, 0), Vector3.new(-7, 0, 0) } do
		local vertical = math.abs(offset.Z) > 0
		local railingSize = if vertical then Vector3.new(14, 3, 0.4) else Vector3.new(0.4, 3, 14)
		makeBlock(root, railingSize, CFrame.new(offset + Vector3.new(0, deckY + 2, 0)), PALETTE.cover, Enum.Material.Metal).Transparency = 0.35
	end

	-- Neon ring di atas menara
	for i = 1, 4 do
		local cframe = CFrame.new(0, deckY + 4.2, 0) * CFrame.Angles(0, math.rad(i * 90), 0)
		makeNeon(root, Vector3.new(10, 0.2, 0.2), cframe * CFrame.new(0, 0, 5), PALETTE.neon)
	end

	-- Tangga spiral sederhana: 4 landasan bertingkat
	for step = 1, 4 do
		local stepY = (deckY / 4) * step
		makeBlock(
			root,
			Vector3.new(5, 0.6, 3),
			CFrame.new(-5.5, stepY, -5.5) * CFrame.Angles(0, math.rad(step * 45), 0),
			PALETTE.coverAccent,
			Enum.Material.Metal
		).Name = `TowerStep{step}`
	end
end

local function buildCatwalks(root: Folder)
	local deckY = GROUND + 14
	for index, direction in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local walk = makeBlock(
			root,
			Vector3.new(28, 0.8, 5),
			CFrame.new(direction * 21 + Vector3.new(0, deckY, 0)),
			PALETTE.floorAccent,
			Enum.Material.Metal
		)
		walk.Name = `Catwalk{index}`

		-- Railing tipis di dua sisi
		for _, side in { Vector3.new(0, 0, 2.4), Vector3.new(0, 0, -2.4) } do
			makeBlock(root, Vector3.new(28, 1.2, 0.3), walk.CFrame * CFrame.new(0, 1, 0) * CFrame.new(side), PALETTE.border, Enum.Material.Metal).Transparency = 0.4
		end
	end
end

local function buildSpawn(root: Folder, position: Vector3, facing: Vector3, color: Color3, name: string)
	local pad = makeBlock(root, Vector3.new(14, 0.6, 14), CFrame.new(position + Vector3.new(0, GROUND + 0.3, 0)), color, Enum.Material.Neon)
	pad.Name = name
	pad.Transparency = 0.35
	pad.CanCollide = false

	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Brightness = 2
	glow.Range = 18
	glow.Parent = pad

	local attachment = Instance.new("Attachment")
	attachment.Name = "SpawnPoint"
	attachment.Parent = pad
end

local function buildDecor(root: Folder)
	-- Pilar lampu di sudut
	for _, pos in { Vector3.new(-66, 0, -66), Vector3.new(66, 0, 66), Vector3.new(-66, 0, 66), Vector3.new(66, 0, -66) } do
		makeBlock(root, Vector3.new(1.2, 22, 1.2), CFrame.new(pos + Vector3.new(0, GROUND + 11, 0)), PALETTE.border, Enum.Material.Metal)
		local lamp = makeNeon(root, Vector3.new(3, 0.8, 3), CFrame.new(pos + Vector3.new(0, GROUND + 22, 0)), PALETTE.neon)
		local light = Instance.new("PointLight")
		light.Color = PALETTE.neon
		light.Brightness = 3
		light.Range = 40
		light.Parent = lamp
	end

	-- Langit-langit "fog" ringan di atas arena tengah
	local centralLight = Instance.new("PointLight")
	centralLight.Brightness = 2.4
	centralLight.Range = 60
	centralLight.Color = Color3.fromRGB(200, 214, 255)
	local holder = makeNeon(root, Vector3.new(2, 2, 2), CFrame.new(0, GROUND + 34, 0), Color3.fromRGB(200, 214, 255))
	holder.Transparency = 0.2
	centralLight.Parent = holder
end

function MapBuilder.build()
	setupLighting()
	local root = ensureRoot()
	local arena = Instance.new("Folder")
	arena.Name = "Static"
	arena.Parent = root

	-- Marker agar DuelService tahu pusat arena
	local origin = Instance.new("Part")
	origin.Name = "ArenaCenter"
	origin.Anchored = true
	origin.CanCollide = false
	origin.Transparency = 1
	origin.Size = Vector3.new(1, 1, 1)
	origin.CFrame = CFrame.new(0, GROUND, 0)
	origin.Parent = root

	buildFloor(arena)
	buildBorder(arena)
	buildCover(arena)
	buildCornerPlatforms(arena)
	buildTower(arena)
	buildCatwalks(arena)
	buildDecor(arena)

	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = root

	buildSpawn(spawns, Vector3.new(0, 0, -60), Vector3.new(0, 0, 0), PALETTE.spawn, "SpawnA")
	buildSpawn(spawns, Vector3.new(0, 0, 60), Vector3.new(0, 0, 0), PALETTE.spawnEnemy, "SpawnB")

	-- Spawn location untuk lobby (di luar arena, di atas platform kecil)
	local lobby = Instance.new("Part")
	lobby.Name = "LobbyFloor"
	lobby.Size = Vector3.new(80, 2, 80)
	lobby.Anchored = true
	lobby.Position = Vector3.new(0, 120, 0)
	lobby.Color = PALETTE.floor
	lobby.Material = Enum.Material.Metal
	lobby.Parent = root

	-- Pagar lobby agar pemain tidak jatuh ke arena saat menunggu.
	local railHeight = 6
	for _, offset in {
		Vector3.new(0, 0, 39),
		Vector3.new(0, 0, -39),
		Vector3.new(39, 0, 0),
		Vector3.new(-39, 0, 0),
	} do
		local vertical = math.abs(offset.Z) > 0
		local railSize = if vertical then Vector3.new(80, railHeight, 1) else Vector3.new(1, railHeight, 80)
		makeBlock(
			root,
			railSize,
			CFrame.new(lobby.Position + offset + Vector3.new(0, railHeight / 2, 0)),
			PALETTE.border,
			Enum.Material.Metal
		).Name = "LobbyRail"
	end

	-- Garis aksen di lantai lobby
	makeNeon(root, Vector3.new(30, 0.2, 0.3), CFrame.new(lobby.Position + Vector3.new(0, 1, 0)), PALETTE.neon)

	return root
end

function MapBuilder.getSpawnCFrames(): { CFrame }
	local root = Workspace:FindFirstChild(ROOT_NAME)
	local spawns = root and root:FindFirstChild("Spawns")
	if not spawns then
		return {}
	end
	local list = {}
	for _, pad in spawns:GetChildren() do
		if pad:IsA("BasePart") then
			local look = if pad.Name == "SpawnA" then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
			table.insert(list, CFrame.lookAt(pad.Position + Vector3.new(0, 4, 0), pad.Position + look))
		end
	end
	return list
end

function MapBuilder.getLobbySpawn(): CFrame
	local root = Workspace:FindFirstChild(ROOT_NAME)
	local lobby = root and root:FindFirstChild("LobbyFloor") :: BasePart?
	if lobby then
		-- LobbyFloor setebal 2, jadi permukaan atasnya di Position.Y + 1.
		return CFrame.new(lobby.Position + Vector3.new(0, 1 + 3, 0))
	end
	return CFrame.new(0, 124, 0)
end

function MapBuilder.destroy()
	local existing = Workspace:FindFirstChild(ROOT_NAME)
	if existing then
		existing:Destroy()
	end
end

return MapBuilder

end

loaders["RoundMachine"] = function()
-- ==== modul: RoundMachine (src/server/DuelPoint/Game/RoundMachine.luau) ====
--[[
	DuelPoint :: RoundMachine (server)
	State machine murni untuk alur ronde:
		Lobby -> Starting -> Active -> RoundEnd -> (Starting | MatchEnd)

	Tidak menyentuh Player/Instance sama sekali supaya bisa dites tanpa
	Roblox engine (lihat tests/round_machine_test.luau).
]]

local RoundMachine = {}
RoundMachine.__index = RoundMachine

-- Catatan Luau: field instance dideklarasikan lewat anotasi di konstruktor.
-- (Lihat RoundMachine.new di bawah.)

export type State = "Lobby" | "Starting" | "Active" | "RoundEnd" | "MatchEnd"

export type Config = {
	startingDuration: number, -- freeze / "BERSIAP"
	activeDuration: number, -- durasi ronde
	roundEndDuration: number, -- jeda hasil ronde
	maxRounds: number,
}

export type Events = {
	onStateChanged: ((from: State, to: State) -> ())?,
	onRoundStart: ((round: number) -> ())?,
	onRoundEnd: ((round: number, winner: string?, reason: string) -> ())?,
	onMatchEnd: ((winner: string?) -> ())?,
}

function RoundMachine.new(config: Config, events: Events?)
	local self = setmetatable({}, RoundMachine) :: any
	self.config = config
	self.events = events or {}
	self.state = "Lobby" :: State
	self.round = 0
	self.timeLeft = 0
	self.timer = 0
	self.roundWinner = nil :: string?
	self.roundReason = ""
	self.matchWinner = nil :: string?
	self:_setState("Lobby")
	return self
end

function RoundMachine:_setState(nextState: State)
	local previous = self.state
	self.state = nextState
	local callback = self.events.onStateChanged
	if callback then
		callback(previous, nextState)
	end
end

-- PENTING: state diubah ke RoundEnd SEBELUM callback dipanggil, agar
-- handler (mis. pemberian hadiah) melihat state yang konsisten.
function RoundMachine:_fireRoundEnd(winner: string?, reason: string)
	self.roundWinner = winner
	self.roundReason = reason
	self.timer = self.config.roundEndDuration
	self:_setState("RoundEnd")
	local callback = self.events.onRoundEnd
	if callback then
		callback(self.round, winner, reason)
	end
end

function RoundMachine:isCombatActive(): boolean
	return self.state == "Active"
end

function RoundMachine:isBusy(): boolean
	return self.state == "Starting" or self.state == "Active" or self.state == "RoundEnd"
end

function RoundMachine:startMatch()
	if self:isBusy() then
		return false
	end
	self.round = 0
	self.matchWinner = nil
	self:_beginNextRound()
	return true
end

function RoundMachine:_beginNextRound()
	if self.round >= self.config.maxRounds then
		self:_endMatch("Maksimum ronde tercapai")
		return
	end
	self.round += 1
	self.timeLeft = self.config.activeDuration
	self.timer = self.config.startingDuration
	self.roundWinner = nil
	self.roundReason = ""
	self:_setState("Starting")
	local callback = self.events.onRoundStart
	if callback then
		callback(self.round)
	end
end

-- Dipanggil tiap frame (Heartbeat) dengan delta detik.
function RoundMachine:update(dt: number)
	if self.state == "Starting" then
		self.timer -= dt
		if self.timer <= 0 then
			self.timer = 0
			self:_setState("Active")
		end
	elseif self.state == "Active" then
		self.timeLeft -= dt
		if self.timeLeft <= 0 then
			self.timeLeft = 0
			self:_fireRoundEnd(nil, "Waktu habis")
		end
	elseif self.state == "RoundEnd" then
		self.timer -= dt
		if self.timer <= 0 then
			self.timer = 0
			if self.round >= self.config.maxRounds then
				self:_endMatch("Semua ronde selesai")
			else
				self:_beginNextRound()
			end
		end
	end
end

-- Selesaikan ronde lebih awal (mis. kill atau disconnect).
function RoundMachine:finishRound(winner: string?, reason: string)
	if self.state ~= "Active" and self.state ~= "Starting" then
		return
	end
	self:_fireRoundEnd(winner, reason)
end

function RoundMachine:_endMatch(reason: string)
	self:_setState("MatchEnd")
	local callback = self.events.onMatchEnd
	if callback then
		callback(self.matchWinner)
	end
	self.matchWinner = nil
end

function RoundMachine:finishMatch(winner: string?)
	self.matchWinner = winner
	self.roundReason = self.roundReason ~= "" and self.roundReason or "Match selesai"
	if self.state == "Active" or self.state == "Starting" then
		self:_fireRoundEnd(winner, "Match dihentikan")
	end
	self:_endMatch("Match selesai")
end

function RoundMachine:resetToLobby()
	self.round = 0
	self.timeLeft = 0
	self.timer = 0
	self.roundWinner = nil
	self.roundReason = ""
	self.matchWinner = nil
	self:_setState("Lobby")
end

-- Snapshot untuk client.
function RoundMachine:snapshot()
	return {
		state = self.state,
		round = self.round,
		maxRounds = self.config.maxRounds,
		timeLeft = self.timeLeft,
		freezeTime = self.timer,
		roundWinner = self.roundWinner,
		roundReason = self.roundReason,
	}
end

return RoundMachine

end

loaders["SpawnManager"] = function()
-- ==== modul: SpawnManager (src/server/DuelPoint/Game/SpawnManager.luau) ====
--[[
	DuelPoint :: SpawnManager (server)
	Mengatur spawn, respawn, dan penempatan pemain di area duel.

	Aturan:
	- Spawn untuk tiap ronde selalu berbasis posisi yang fixed di arena.
	- Di lobby, pemain ditempatkan di panggung lobby di atas arena.
	- Selama ronde, CharacterAutoLoads dimatikan agar kita yang mengatur
	  respawn (1v1: mati = ronde selesai, tidak ada respawn di tengah ronde).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require_module("Config")

local SpawnManager = {}

local LOBBY_CFRAME = CFrame.new(0, 130, 0)

-- Spawn duel: dua ujung arena, saling berhadapan.
-- Y = 4 (permukaan lantai + tinggi karakter) supaya karakter tidak terjatuh
-- ke dalam lantai.
local DUEL_SPAWNS: { CFrame } = {
	CFrame.lookAt(Vector3.new(0, 4, -56), Vector3.new(0, 4, 56)),
	CFrame.lookAt(Vector3.new(0, 4, 56), Vector3.new(0, 4, -56)),
}

function SpawnManager.setLobbySpawn(cframe: CFrame)
	LOBBY_CFRAME = cframe
end

function SpawnManager.getDuelSpawn(index: number): CFrame
	local spawn = DUEL_SPAWNS[((index - 1) % #DUEL_SPAWNS) + 1]
	-- Jitter kecil agar dua pemain tidak menempati titik yang sama.
	return spawn + Vector3.new((index % 2 == 0) and 2 or -2, 0, 0)
end

function SpawnManager.freezeCharacter(character: Model, frozen: boolean)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	-- Saat beku kita simpan kecepatan asli di atribut agar bisa dipulihkan.
	if frozen then
		local current = humanoid:GetAttribute("DuelPointWalkSpeed")
		if current == nil then
			humanoid:SetAttribute("DuelPointWalkSpeed", humanoid.WalkSpeed)
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		local saved = humanoid:GetAttribute("DuelPointWalkSpeed")
		humanoid:SetAttribute("DuelPointWalkSpeed", nil)
		humanoid.WalkSpeed = if saved ~= nil then saved else Config.MOVEMENT.BaseWalkSpeed
		-- Nilai jump dipulihkan oleh DuelService.applyMovement agar sesuai
		-- upgrade boots pemain (bukan nilai default).
		humanoid.JumpPower = Config.MOVEMENT.DefaultJumpPower
		humanoid.JumpHeight = Config.MOVEMENT.DefaultJumpPower
	end
end

-- Teleport karakter ke CFrame tertentu tanpa animasi jatuh.
function SpawnManager.teleport(player: Player, cframe: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	character:PivotTo(cframe)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

function SpawnManager.spawnAt(player: Player, cframe: CFrame, freeze: boolean?)
	local character = player.Character
	if not character then
		return
	end
	SpawnManager.teleport(player, cframe)
	if freeze then
		SpawnManager.freezeCharacter(character, true)
	end
end

function SpawnManager.sendToLobby(player: Player)
	SpawnManager.spawnAt(player, LOBBY_CFRAME, false)
end

function SpawnManager.getLobbySpawn(): CFrame
	return LOBBY_CFRAME
end

-- ============================================================
-- PARTICLE: muncul di spawn seperti asap teleport
-- ============================================================

function SpawnManager.spawnEffect(cframe: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.new(4, 8, 4)
	part.CFrame = cframe
	part.Parent = Workspace

	local att = Instance.new("Attachment")
	att.Parent = part

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Rate = 60
	emitter.Speed = NumberRange.new(4, 12)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = att

	task.delay(0.5, function()
		part:Destroy()
	end)
end

-- ============================================================
-- SETUP GLOBAL
-- ============================================================

function SpawnManager.setupGlobalSpawn()
	-- Sembunyikan SpawnLocation default agar tidak bertabrakan dengan arena.
	for _, child in Workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child.Enabled = false
		end
	end
end

-- Dipanggil oleh DuelService setiap kali karakter pemain dibuat.
-- DuelService yang memutuskan apakah pemain harus ke arena atau ke lobby.
function SpawnManager.onCharacterReady(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.UseJumpPower = Config.MOVEMENT.UseJumpPower
	end
end

return SpawnManager

end

loaders["RateLimiter"] = function()
-- ==== modul: RateLimiter (src/server/DuelPoint/RateLimiter.luau) ====
--[[
	DuelPoint :: RateLimiter (server)
	Token bucket sederhana per pemain per remote.

	Kenapa? RemoteEvent bisa dipanggil ratusan kali per detik oleh client
	nakal. CombatService sudah punya limit sendiri untuk tembakan, tetapi
	remote lain (SelectWeapon, BuyUtility, dll.) juga perlu perlindungan.

	Pemakaian:
		local limiter = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst)
		if not limiter:consume(player) then return end
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Bucket = {
	tokens: number,
	lastRefill: number,
}

function RateLimiter.new(ratePerSecond: number, burst: number)
	local self = setmetatable({}, RateLimiter) :: any
	self.rate = math.max(0.001, ratePerSecond)
	self.burst = math.max(1, burst)
	self.buckets = {} :: { [Player]: Bucket }
	return self
end

function RateLimiter:consume(player: Player): boolean
	local now = os.clock()
	local bucket = self.buckets[player]
	if not bucket then
		bucket = { tokens = self.burst, lastRefill = now }
		self.buckets[player] = bucket
	end
	local elapsed = now - bucket.lastRefill
	bucket.tokens = math.min(self.burst, bucket.tokens + elapsed / self.rate)
	bucket.lastRefill = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RateLimiter:forget(player: Player)
	self.buckets[player] = nil
end

function RateLimiter:clear()
	table.clear(self.buckets)
end

return RateLimiter

end

loaders["DuelService"] = function()
-- ==== modul: DuelService (src/server/DuelPoint/DuelService.luau) ====
--[[
	DuelPoint :: DuelService (server) — otak permainan
	Menggabungkan RoundMachine, loadout, spawn, dan combat menjadi satu
	alur match 1v1.

	Alur match:
	  Lobby -> 2 pemain -> Starting (freeze) -> Active
	  -> kill / waktu habis -> RoundEnd -> ronde berikutnya (sampai MAX_ROUNDS)
	  -> MatchEnd -> ringkasan -> kembali ke Lobby

	Desain penting:
	- Hanya dua pemain yang bertanding; pemain lain jadi penonton.
	- Semua perubahan state dikirim ke client lewat remote StateChanged.
	- RoundMachine tidak menyentuh Player; DuelService yang menjembatani.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")
local Log = require_module("Log")

local Loadout = require_module("Loadout")
local ProfileStore = require_module("ProfileStore")
local CombatService = require_module("CombatService")
local MapBuilder = require_module("MapBuilder")
local RoundMachine = require_module("RoundMachine")
local SpawnManager = require_module("SpawnManager")
local Effects = require_module("Effects")
local RateLimiter = require_module("RateLimiter")
local BotService = require_module("BotService")

export type DuelRecord = {
	player: Player,
	index: number,
	kills: number,
	deaths: number,
	damageDealt: number,
	streak: number,
}

local DuelService = {}

local matchPlayers: { Player } = {}
local records: { [Player]: DuelRecord } = {}
local score: { [Player]: number } = {}
local machine: any = nil
local isRunning = false
local isFinalizing = false
local spectators: { [Player]: boolean } = {}
local botMatch = false
local botScore = 0
local rng = Random.new()
local sendingSnapshot = false

-- ============================================================
-- HELPERS
-- ============================================================

local function broadcastState()
	if not machine then
		return
	end
	local payload: any = machine:snapshot()
	payload.players = {}
	payload.scores = {}
	payload.spectatorCount = Util.count(Players:GetPlayers(), function(player)
		return spectators[player] == true and records[player] == nil
	end)
	payload.loadouts = {}
	for _, player in matchPlayers do
		local record = records[player]
		if record then
			table.insert(payload.players, {
				userId = player.UserId,
				name = player.DisplayName,
				index = record.index,
				kills = record.kills,
				deaths = record.deaths,
				streak = record.streak,
				alive = Util.isAlive(player),
			})
			payload.scores[tostring(player.UserId)] = score[player] or 0
		end
	end
	for _, player in matchPlayers do
		local loadout = Loadout.get(player)
		if loadout then
			payload.loadouts[tostring(player.UserId)] = Loadout.toClient(loadout)
		end
	end
	if botMatch then
		table.insert(payload.players, {
			userId = 0,
			name = Config.BOT.Name,
			index = 2,
			kills = 0,
			deaths = 0,
			streak = 0,
			alive = BotService.isAlive(),
			isBot = true,
		})
		payload.scores["0"] = botScore
		payload.botMatch = true
	end
	Net.event("StateChanged"):FireAllClients(payload)
end

local function broadcastLeaderboard()
	local list = {}
	for _, player in Players:GetPlayers() do
		local profile = ProfileStore.get(player)
		if profile then
			local tier = Config.getTier(profile.rating)
			table.insert(list, {
				userId = player.UserId,
				name = player.DisplayName,
				rating = profile.rating,
				wins = profile.wins,
				tier = tier.Name,
				tierColor = tier.Color,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.rating > b.rating
	end)
	Net.event("LeaderboardChanged"):FireAllClients(list)
end

local function notify(player: Player, kind: string, message: string)
	Net.event("Notify"):FireClient(player, { kind = kind, message = message })
end

local function bannerAll(text: string, subtext: string?, duration: number?, color: Color3?)
	Net.event("RoundBanner"):FireAllClients({
		text = text,
		subtext = subtext,
		duration = duration or Config.ROUND_END_BANNER,
		color = color,
	})
end

-- Kecepatan jalan yang sah untuk pemain ini (dipakai juga oleh monitor
-- anti-speedhack).
local function computeWalkSpeed(player: Player): number
	local loadout = Loadout.get(player)
	if not loadout then
		return Config.MOVEMENT.BaseWalkSpeed
	end
	local def = Loadout.getWeaponDef(loadout)
	local perRound = Loadout.getSpeedMultiplier(loadout)
	return Config.MOVEMENT.BaseWalkSpeed * def.Speed * perRound
end

local function applyMovement(player: Player)
	local loadout = Loadout.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not loadout or not humanoid then
		return
	end
	humanoid.UseJumpPower = Config.MOVEMENT.UseJumpPower
	humanoid.WalkSpeed = computeWalkSpeed(player)
	humanoid.JumpPower = Config.MOVEMENT.DefaultJumpPower * Loadout.getJumpMultiplier(loadout)
	humanoid.JumpHeight = humanoid.JumpPower
	humanoid.MaxHealth = Loadout.getMaxHealth(loadout)
	humanoid.Health = math.min(humanoid.Health, humanoid.MaxHealth)
end

local function isSpectator(player: Player): boolean
	return spectators[player] == true and records[player] == nil
end

local function getPlayerByUserIdString(id: string?): Player?
	if not id or id == "0" then
		return nil -- "0" = bot
	end
	for _, player in matchPlayers do
		if tostring(player.UserId) == id then
			return player
		end
	end
	return nil
end

local function waitForCharacter(player: Player, timeout: number?): boolean
	if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
		return true
	end
	local deadline = os.clock() + (timeout or 5)
	while os.clock() < deadline do
		if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
			return true
		end
		task.wait(0.05)
	end
	return false
end

local function spawnDuelCharacter(player: Player, force: boolean?): boolean
	local existing = player.Character
	local humanoid = existing and existing:FindFirstChildOfClass("Humanoid")
	if existing and existing:FindFirstChild("HumanoidRootPart") and humanoid and humanoid.Health > 0 and not force then
		return true
	end
	player:LoadCharacter()
	return waitForCharacter(player, 6)
end

-- Dipasang sekali per pemain saat match dimulai. Menentukan ke mana
-- karakter baru harus muncul (arena ronde aktif atau lobby).
local function attachCharacterSpawnControl(player: Player)
	if player:GetAttribute("DuelPointSpawnBound") then
		return
	end
	player:SetAttribute("DuelPointSpawnBound", true)
	player.CharacterAdded:Connect(function(character)
		task.wait(0.05)
		SpawnManager.onCharacterReady(player, character)
		local record = records[player]
		if record and machine and (machine.state == "Starting" or machine.state == "Active") then
			local spawn = SpawnManager.getDuelSpawn(record.index)
			SpawnManager.spawnAt(player, spawn, machine.state == "Starting")
		elseif not record then
			SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
		end
	end)
end

-- ============================================================
-- RONDE
-- ============================================================

local function beginRound(round: number)
	if not machine then
		return
	end
	machine.timeLeft = Config.ROUND_TIME
	for index, player in matchPlayers do
		if player.Parent then
			spawnDuelCharacter(player)
			waitForCharacter(player, 3)
			local loadout = Loadout.get(player)
			if loadout then
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.MaxHealth = Loadout.getMaxHealth(loadout)
					humanoid.Health = humanoid.MaxHealth
				end
			end
			local spawn = SpawnManager.getDuelSpawn(index)
			SpawnManager.spawnAt(player, spawn, false)
			applyMovement(player)
			if Config.MOVEMENT.FreezeOnRoundPrepare then
				SpawnManager.freezeCharacter(player.Character :: Model, true)
			end
			SpawnManager.spawnEffect(spawn, index == 1 and Config.COLORS.Success or Config.COLORS.Danger)
			CombatService.refillAmmo(player)
			local roundLoadout = Loadout.get(player)
			if roundLoadout then
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(roundLoadout), { type = "roundStart" })
			end
		end
	end
	if botMatch then
		local botSpawn = SpawnManager.getDuelSpawn(2)
		BotService.spawn(botSpawn)
		BotService.setFrozen(true)
		BotService.setActive(false)
		for _, player in matchPlayers do
			BotService.setTarget(player)
			break
		end
		SpawnManager.spawnEffect(botSpawn, Config.COLORS.Danger)
	end
	bannerAll(`RONDE {round}`, "BERSIAP", Config.FREEZE_TIME, Config.COLORS.Accent)
	broadcastState()
end

local function releasePlayersForCombat()
	for _, player in matchPlayers do
		local character = player.Character
		if character then
			SpawnManager.freezeCharacter(character, false)
			applyMovement(player)
			-- Pastikan senjata di tangan tampil benar sejak awal ronde.
			local loadout = Loadout.get(player)
			if loadout then
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), { type = "roundLive" })
			end
		end
	end
	if botMatch then
		BotService.setFrozen(false)
		BotService.setActive(true)
	end
	bannerAll("MULAI!", nil, 0.8, Config.COLORS.Success)
	broadcastState()
end

local function rewardRoundEnd(winnerPlayer: Player?)
	for _, player in matchPlayers do
		local loadout = Loadout.get(player)
		if not loadout then
			continue
		end
		local rewards = if player == winnerPlayer
			then Config.ECONOMY.RoundWinReward
			else Config.ECONOMY.RoundLoseReward
		Loadout.addCash(loadout, rewards)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reward",
			amount = rewards,
		})
	end
end

local function endRound(winnerPlayer: Player?, reason: string)
	if not machine or machine.state ~= "RoundEnd" then
		return
	end
	if winnerPlayer then
		local record = records[winnerPlayer]
		if record then
			record.streak += 1
			ProfileStore.updateBestStreak(winnerPlayer, record.streak)
		end
		score[winnerPlayer] = (score[winnerPlayer] or 0) + 1
		local loser = DuelService.getOpponent(winnerPlayer)
		if loser and records[loser] then
			records[loser].streak = 0
		end
		local character = winnerPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Effects.celebration(root.Position, Config.COLORS.Accent)
		end
		bannerAll(
			`{Util.getDisplayName(winnerPlayer)} MENANG`,
			`Ronde {machine.round} · {reason}`,
			Config.ROUND_END_BANNER,
			Config.COLORS.Accent
		)
	else
		bannerAll("SERI", `Ronde {machine.round} · {reason}`, Config.ROUND_END_BANNER, Config.COLORS.Muted)
	end
	rewardRoundEnd(winnerPlayer)
	broadcastState()
	broadcastLeaderboard()
end

local function onRoundEnd(round: number, winnerKey: string?, reason: string)
	if winnerKey == "0" and botMatch then
		-- Bot memenangkan ronde.
		botScore += 1
		for _, player in matchPlayers do
			local loadout = Loadout.get(player)
			if loadout then
				Loadout.addCash(loadout, Config.ECONOMY.RoundLoseReward)
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
					type = "reward",
					amount = Config.ECONOMY.RoundLoseReward,
				})
			end
		end
		bannerAll(`${Config.BOT.Name} MENANG`, `Ronde {machine.round} · {reason}`, Config.ROUND_END_BANNER, Config.COLORS.Danger)
		broadcastState()
		return
	end
	endRound(getPlayerByUserIdString(winnerKey), reason or "Ronde selesai")
end

-- ============================================================
-- SELESAI MATCH
-- ============================================================

local function finalizeMatch()
	if isFinalizing then
		return
	end
	isFinalizing = true
	isRunning = false

	local winner: Player? = nil
	local best = -1
	local tie = false
	for _, player in matchPlayers do
		local value = score[player] or 0
		if value > best then
			best = value
			winner = player
			tie = false
		elseif value == best then
			tie = true
		end
	end
	if botMatch then
		-- Bandingkan skor pemain vs skor bot.
		local playerScore = 0
		for _, player in matchPlayers do
			playerScore = score[player] or 0
		end
		if botScore > playerScore then
			winner = nil
			tie = false
		elseif botScore == playerScore then
			tie = true
		end
	end

	local summary = {}
	for _, player in matchPlayers do
		local record = records[player]
		local loadout = Loadout.get(player)
		table.insert(summary, {
			userId = player.UserId,
			name = player.DisplayName,
			score = score[player] or 0,
			kills = record and record.kills or 0,
			deaths = record and record.deaths or 0,
			damage = record and math.floor(record.damageDealt) or 0,
			cash = loadout and loadout.cash or 0,
		})
	end
	table.sort(summary, function(a, b)
		return a.score > b.score
	end)

	local winnerName = (winner and not tie) and Util.getDisplayName(winner) or (tie and "Tidak ada" or Config.BOT.Name)
	Net.event("DuelEnded"):FireAllClients({
		winnerUserId = winner and winner.UserId or nil,
		winnerName = winnerName,
		tie = tie,
		players = summary,
	})
	bannerAll(tie and "SERI!" or `{winnerName} MENANG!`, "Match selesai", 4, tie and Config.COLORS.Muted or Config.COLORS.Accent)

	for _, player in matchPlayers do
		local record = records[player]
		local won = (not tie) and player == winner
		if botMatch then
			-- Melawan bot: menang hanya bila skor pemain > skor bot.
			won = (score[player] or 0) > botScore
		end
		local loadout = Loadout.get(player)
		local profile = ProfileStore.addMatch(
			player,
			won,
			record and record.kills or 0,
			record and record.deaths or 0,
			loadout and loadout.cash or 0
		)
		if profile then
			local reward = won and Config.RANK.WinBonus or Config.RANK.BasePoints
			notify(player, won and "success" or "info", `Rating +{reward} · Total {profile.rating}`)
		end
		ProfileStore.save(player)
	end
	broadcastLeaderboard()

	local snapshotPlayers = table.clone(matchPlayers)
	task.delay(7, function()
		for _, player in snapshotPlayers do
			if player.Parent then
				records[player] = nil
				score[player] = nil
				Loadout.remove(player)
				CombatService.removePlayer(player)
				spectators[player] = true
				player:LoadCharacter()
			end
		end
		-- Pemain yang sudah keluar sudah disimpan di handlePlayerRemoving.

		BotService.cleanup()
		botMatch = false
		botScore = 0
		matchPlayers = {}
		isRunning = false
		isFinalizing = false
		if machine then
			machine:resetToLobby()
		end
		Net.event("DuelLeft"):FireAllClients(nil)
		broadcastState()
		checkAutoStart()
	end)
end

-- ============================================================
-- KILL / KELUAR
-- ============================================================

function DuelService.handleKill(killer: Player, victim: Player, weaponId: string)
	if not machine or machine.state ~= "Active" or botMatch then
		return
	end
	local killerRecord = records[killer]
	local victimRecord = records[victim]
	if killerRecord then
		killerRecord.kills += 1
	end
	if victimRecord then
		victimRecord.deaths += 1
		victimRecord.streak = 0
	end
	local loadout = Loadout.get(killer)
	if loadout then
		Loadout.addCash(loadout, Config.ECONOMY.KillReward)
		Net.event("LoadoutChanged"):FireClient(killer, Loadout.toClient(loadout), { type = "reward" })
	end
	local character = victim.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Effects.killBurst(root.Position, Config.COLORS.Danger)
	end
	machine:finishRound(tostring(killer.UserId), `Dikalahkan {Util.getDisplayName(killer)}`)
end

-- Dipanggil BotService saat bot mati.
function DuelService.handleBotDeath()
	if not machine or machine.state ~= "Active" then
		return
	end
	local player = matchPlayers[1]
	if not player then
		return
	end
	local record = records[player]
	if record then
		record.kills += 1
	end
	local loadout = Loadout.get(player)
	if loadout then
		Loadout.addCash(loadout, Config.ECONOMY.KillReward)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reward",
			amount = Config.ECONOMY.KillReward,
		})
	end
	machine:finishRound(tostring(player.UserId), `{Config.BOT.Name} hancur`)
end

-- Dipanggil BotService saat pemain mati oleh bot.
function DuelService.handleBotKillPlayer()
	if not machine or machine.state ~= "Active" then
		return
	end
	machine:finishRound("0", "Kamu dikalahkan SPARBOT")
end

-- Busur kecil: bot menerima damage dari reportHit pemain (lihat CombatService).
function DuelService.onBotDamaged(amount: number, partName: string)
	local player = matchPlayers[1]
	if player then
		local record = records[player]
		if record then
			record.damageDealt += amount
		end
		Net.event("HitConfirm"):FireClient(player, {
			kind = (BotService.isAlive() and "normal") or "kill",
			damage = amount,
			headshot = partName == "Head",
		})
	end
	BotService.applyDamage(amount)
end

function DuelService.recordDamage(player: Player, amount: number)
	local record = records[player]
	if record then
		record.damageDealt += amount
	end
end

-- Panggil sebelum records dihapus (mis. pemain keluar) agar statistik
-- (kill/death) tetap tercatat di profil.
function DuelService.getRecordSnapshot(player: Player)
	local record = records[player]
	if not record then
		return nil
	end
	return {
		kills = record.kills,
		deaths = record.deaths,
		damageDealt = record.damageDealt,
	}
end

local function handlePlayerRemoving(player: Player)
	if botMatch and records[player] and machine then
		records[player] = nil
		spectators[player] = nil
		ProfileStore.release(player)
		BotService.cleanup()
		task.delay(0.2, function()
			if machine then
				machine:finishMatch(nil)
			end
		end)
		return
	end
	local wasDuelist = records[player] ~= nil
	local snapshot = DuelService.getRecordSnapshot(player)
	local loadout = Loadout.get(player)
	local cash = loadout and loadout.cash or 0

	-- Simpan statistik ronde yang sudah berjalan meski match belum selesai.
	if wasDuelist and snapshot then
		ProfileStore.addMatch(player, false, snapshot.kills, snapshot.deaths, cash)
	end
	spectators[player] = nil
	ProfileStore.release(player)
	if not wasDuelist or not machine then
		return
	end
	local opponent = DuelService.getOpponent(player)
	if opponent then
		if Config.DUEL.KillOnDisconnect and (machine.state == "Active" or machine.state == "Starting") then
			machine:finishRound(tostring(opponent.UserId), "Lawan keluar")
		end
		task.delay(0.2, function()
			if isRunning and #matchPlayers <= 1 then
				machine:finishMatch(tostring(opponent.UserId))
				finalizeMatch()
			end
		end)
	else
		task.delay(0.2, function()
			if isRunning then
				machine:finishMatch(nil)
			end
		end)
	end
end

-- ============================================================
-- REMOTE HANDLERS
-- ============================================================

local function bindRemoteHandlers()
	-- Token bucket per pemain per remote (proteksi spam).
	local limiters = {
		selectWeapon = RateLimiter.new(0.15, 6),
		buyUtility = RateLimiter.new(0.15, 6),
		reload = RateLimiter.new(0.08, 6),
		fire = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst),
		hit = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst),
		pass = RateLimiter.new(0.5, 2),
		ready = RateLimiter.new(0.5, 2),
	}

	local function guard(player: Player): boolean
		if not isRunning or not records[player] then
			return false
		end
		return true
	end

	Net.function_("RequestMatchSetup").OnServerInvoke = function(player)
		local profile = ProfileStore.get(player)
		if not profile then
			return nil
		end
		local loadout = Loadout.get(player)
		return {
			profile = ProfileStore.publicView(profile),
			weapons = (function()
				local list = {}
				for _, def in Config.WEAPONS do
					table.insert(list, {
						Id = def.Id,
						Name = def.Name,
						Category = def.Category,
						Price = def.Price,
						Description = def.Description,
						Stats = def.Stats,
						Colors = { Main = def.Colors.Main, Accent = def.Colors.Accent },
						MagSize = def.MagSize,
						ReloadTime = def.ReloadTime,
					})
				end
				return list
			end)(),
			utilities = Config.UTILITIES,
			loadout = loadout and Loadout.toClient(loadout) or nil,
			matchActive = isRunning,
			isDuelist = records[player] ~= nil,
		}
	end

	Net.event("SelectWeapon").OnServerEvent:Connect(function(player, weaponId)
		if not guard(player) or typeof(weaponId) ~= "string" then
			return
		end
		if not limiters.selectWeapon:consume(player) then
			return
		end
		if machine and machine.state ~= "Starting" and machine.state ~= "RoundEnd" and machine.state ~= "Lobby" then
			-- Boleh ganti senjata kapan saja, tetapi efeknya baru saat ronde berikutnya.
			notify(player, "info", "Senjata baru dipakai ronde berikutnya.")
		end
		local ok, message = Loadout.trySelectWeapon(player, weaponId)
		local loadout = Loadout.get(player)
		if not loadout then
			return
		end
		if not ok then
			notify(player, "danger", message)
			return
		end
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), { type = "select", weaponId = weaponId })
		if message ~= "already" then
			notify(player, "success", `{Config.getWeapon(weaponId) and (Config.getWeapon(weaponId) :: any).Name or weaponId} siap dipakai.`)
		end
	end)

	Net.event("BuyUtility").OnServerEvent:Connect(function(player, utilityId)
		if not guard(player) or typeof(utilityId) ~= "string" then
			return
		end
		if not limiters.buyUtility:consume(player) then
			return
		end
		local ok, message, level = Loadout.tryBuyUtility(player, utilityId)
		local loadout = Loadout.get(player)
		if not loadout then
			return
		end
		if not ok then
			notify(player, "danger", message)
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local newMax = Loadout.getMaxHealth(loadout)
			local delta = newMax - humanoid.MaxHealth
			humanoid.MaxHealth = newMax
			humanoid.Health = math.min(humanoid.Health + math.max(0, delta), newMax)
		end
		applyMovement(player)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "utility",
			utilityId = utilityId,
			level = level,
		})
		notify(player, "success", "Upgrade terpasang. Ronde ini berlaku.")
	end)

	Net.event("ReloadWeapon").OnServerEvent:Connect(function(player)
		if not guard(player) or not limiters.reload:consume(player) then
			return
		end
		CombatService.reload(player)
	end)

	Net.event("FireShot").OnServerEvent:Connect(function(player, aim)
		if not guard(player) or not limiters.fire:consume(player) then
			return
		end
		CombatService.fire(player, aim)
	end)

	Net.event("ReportHit").OnServerEvent:Connect(function(player, targetPart, hitPos, normal)
		if not guard(player) or not limiters.hit:consume(player) then
			return
		end
		CombatService.reportHit(player, targetPart, hitPos, normal)
	end)

	Net.event("PassRound").OnServerEvent:Connect(function(player)
		if not guard(player) or not machine or machine.state ~= "Active" then
			return
		end
		if not limiters.pass:consume(player) then
			return
		end
		local opponent = DuelService.getOpponent(player)
		if not opponent then
			return
		end
		local record = records[player]
		if record then
			record.streak = 0
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0
		end
		notify(opponent, "success", "Lawan menyerah. Ronde jadi milikmu!")
		machine:finishRound(tostring(opponent.UserId), "Lawan menyerah")
	end)

	Net.event("RequestReady").OnServerEvent:Connect(function(player)
		if not limiters.ready:consume(player) then
			return
		end
		if not player:GetAttribute("DuelOptOut") and machine and machine.state == "Lobby" then
			notify(player, "info", "Kamu siap. Menunggu lawan...")
			checkAutoStart()
		end
	end)
	Net.event("ReportState").OnServerEvent:Connect(function(player)
		DuelService.requestState(player)
	end)

	-- Sprint: server memperbesar WalkSpeed (client hanya mengabarkan niat).
	Net.event("SetSprinting").OnServerEvent:Connect(function(player, sprinting)
		if not records[player] or typeof(sprinting) ~= "boolean" then
			return
		end
		if not machine or machine.state ~= "Active" then
			return -- jangan ubah kecepatan saat beku / jeda
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local base = computeWalkSpeed(player)
		humanoid.WalkSpeed = sprinting and base * Config.MOVEMENT.SprintMultiplier or base
	end)
end

-- ============================================================
-- API PUBLIK
-- ============================================================

function DuelService.isCombatActive(): boolean
	return machine ~= nil and machine:isCombatActive()
end

function DuelService.getBotModel(): Model?
	return BotService.getModel()
end

function DuelService.getOpponent(player: Player): Player?
	for _, other in matchPlayers do
		if other ~= player then
			return other
		end
	end
	return nil
end

function DuelService.getMatchPlayers(): { Player }
	return table.clone(matchPlayers)
end

function DuelService.isDuelist(player: Player): boolean
	return records[player] ~= nil
end

function DuelService.requestState(player: Player)
	if machine then
		local payload: any = machine:snapshot()
		Net.event("StateChanged"):FireClient(player, payload)
	end
end

function checkAutoStart()
	if isRunning or isFinalizing or not machine then
		return
	end
	if machine:isBusy() or machine.state == "MatchEnd" then
		return
	end
	local candidates: { Player } = {}
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("DuelOptOut") and ProfileStore.get(player) then
			table.insert(candidates, player)
		end
	end
	if #candidates == 1 and Config.BOT.Enabled then
		DuelService.startSoloMatch(candidates[1])
		return
	end
	if #candidates < 2 then
		return
	end
	table.sort(candidates, function(a, b)
		return a.UserId < b.UserId
	end)
	DuelService.startMatch(candidates[1], candidates[2])
end

-- Mulai match latihan melawan SPARBOT (1 pemain).
function DuelService.startSoloMatch(player: Player): boolean
	if isRunning or not machine then
		return false
	end
	isRunning = true
	botMatch = true
	botScore = 0
	matchPlayers = { player }
	score = { [player] = 0 }
	records = {}

	records[player] = {
		player = player,
		index = 1,
		kills = 0,
		deaths = 0,
		damageDealt = 0,
		streak = 0,
	}
	spectators[player] = nil
	local profile = ProfileStore.get(player)
	Loadout.create(player, Loadout.computeStartCash(profile and profile.rating or 0))
	CombatService.setupPlayer(player)
	attachCharacterSpawnControl(player)
	spawnDuelCharacter(player)
	BotService.setTarget(player)

	Net.event("DuelStarted"):FireClient(player, {
		opponentUserId = 0,
		opponentName = Config.BOT.Name,
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
		youAreFirst = true,
		botMatch = true,
	})
	Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(Loadout.get(player) :: any), { type = "matchStart" })
	Net.event("DuelStarted"):FireAllClients({
		players = {
			{ userId = player.UserId, name = player.DisplayName },
			{ userId = 0, name = Config.BOT.Name, isBot = true },
		},
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
		botMatch = true,
	})
	broadcastLeaderboard()
	Log.info(`Mode latihan: {Util.getDisplayName(player)} vs {Config.BOT.Name}`)
	machine:startMatch()
	return true
end

function DuelService.startMatch(a: Player, b: Player): boolean
	if isRunning or not machine then
		return false
	end
	isRunning = true
	botMatch = false
	botScore = 0
	matchPlayers = { a, b }
	score = { [a] = 0, [b] = 0 }
	records = {}
	for index, player in matchPlayers do
		records[player] = {
			player = player,
			index = index,
			kills = 0,
			deaths = 0,
			damageDealt = 0,
			streak = 0,
		}
		spectators[player] = nil
		local profile = ProfileStore.get(player)
		Loadout.create(player, Loadout.computeStartCash(profile and profile.rating or 0))
		CombatService.setupPlayer(player)
		attachCharacterSpawnControl(player)
		spawnDuelCharacter(player)
	end

	-- Setelah spawn: pastikan posisi ronde benar untuk ronde pertama.
	for index, player in matchPlayers do
		if player.Character then
			SpawnManager.spawnAt(player, SpawnManager.getDuelSpawn(index), true)
		end
	end

	for _, player in matchPlayers do
		local opponent = DuelService.getOpponent(player) or player
		Net.event("DuelStarted"):FireClient(player, {
			opponentUserId = opponent.UserId,
			opponentName = Util.getDisplayName(opponent),
			maxRounds = Config.MAX_ROUNDS,
			roundTime = Config.ROUND_TIME,
			youAreFirst = player == a,
		})
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(Loadout.get(player) :: any), { type = "matchStart" })
	end
	broadcastLeaderboard()

	-- Penonton (pemain lain) diberi tahu agar HUD berubah ke mode tonton.
	Net.event("DuelStarted"):FireAllClients({
		players = {
			{ userId = a.UserId, name = a.DisplayName },
			{ userId = b.UserId, name = b.DisplayName },
		},
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
	})

	machine:startMatch()
	return true
end

-- ============================================================
-- SETUP
-- ============================================================

function DuelService.setup()
	Net.resetServer()
	CombatService.resetState()
	machine = RoundMachine.new({
		startingDuration = Config.FREEZE_TIME,
		activeDuration = Config.ROUND_TIME,
		roundEndDuration = Config.END_DELAY,
		maxRounds = Config.MAX_ROUNDS,
	}, {
		onRoundStart = function(round: number)
			task.spawn(beginRound, round)
		end,
		onRoundEnd = function(round: number, winner: string?, reason: string)
			task.spawn(onRoundEnd, round, winner, reason)
		end,
		onMatchEnd = function()
			task.spawn(finalizeMatch)
		end,
	})

	ProfileStore.init()
	ProfileStore.startAutoSave()
	MapBuilder.build()
	SpawnManager.setLobbySpawn(MapBuilder.getLobbySpawn())
	SpawnManager.setupGlobalSpawn()
	CombatService.bind(DuelService)
	BotService.bind(DuelService)
	if Config.BOT.Enabled then
		BotService.setup()
	end
	bindRemoteHandlers()

	-- Timer ronde + deteksi transisi state untuk unlock pemain.
	RunService.Heartbeat:Connect(function(dt: number)
		local previousState = machine.state
		machine:update(dt)
		if previousState ~= machine.state then
			if machine.state == "Active" then
				releasePlayersForCombat()
			end
			broadcastState()
		end
	end)

	-- Timer ringan yang juga aman dari spam: hanya update bila nilai berubah.
	task.spawn(function()
		while true do
			task.wait(1)
			if machine.state ~= "Lobby" and not sendingSnapshot then
				sendingSnapshot = true
				broadcastState()
				sendingSnapshot = false
			end
		end
	end)

	-- Koreksi kecepatan (anti-speedhack ringan) khusus pemain yang bertanding.
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in matchPlayers do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and records[player] and machine.state == "Active" then
					local limit = computeWalkSpeed(player) * Config.MOVEMENT.SprintMultiplier * Config.MOVEMENT.MaxSpeedSlack
					if humanoid.WalkSpeed > limit then
						humanoid.WalkSpeed = computeWalkSpeed(player)
					end
				end
			end
		end
	end)

	-- Watchdog: pemain yang jatuh ke void dikembalikan ke tempat semestinya.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < -50 then
					SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
					notify(player, "info", "Kamu terjatuh — dikembalikan ke lobby.")
				end
			end
		end
	end)

	-- Regen HP opsional (Config.DUEL.HealthRegen per detik).
	if Config.DUEL.HealthRegen > 0 then
		task.spawn(function()
			while true do
				task.wait(1)
				if machine.state == "Active" then
					for _, player in matchPlayers do
						local character = player.Character
						local humanoid = character and character:FindFirstChildOfClass("Humanoid")
						if humanoid and humanoid.Health > 0 then
							humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + Config.DUEL.HealthRegen)
						end
					end
				end
			end
		end)
	end

	-- Sinkronisasi periodik ringan (untuk timer & late joiners).
	task.spawn(function()
		while true do
			task.wait(2)
			if machine.state ~= "Lobby" then
				broadcastState()
			end
		end
	end)

	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	Players.PlayerAdded:Connect(function(player)
		spectators[player] = true
		ProfileStore.load(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.1)
			-- Duelist ditangani attachCharacterSpawnControl, jangan diganggu.
			if records[player] or player:GetAttribute("DuelPointSpawnBound") then
				return
			end
			SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
		end)
		task.spawn(function()
			waitForCharacter(player, 8)
			task.wait(0.6)
			if not records[player] and player.Character then
				SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
			end
			broadcastLeaderboard()
			broadcastState()
			notify(player, "info", `Selamat datang di {Config.GAME_NAME}! Menunggu lawan...`)
			checkAutoStart()
		end)
	end)

	-- Pemain yang sudah ada sebelum skrip jalan (mis. Studio play test).
	for _, player in Players:GetPlayers() do
		spectators[player] = true
		ProfileStore.load(player)
	end

	task.spawn(function()
		while true do
			task.wait(1.5)
			checkAutoStart()
		end
	end)

	Log.info(`Sistem siap. {Config.GAME_NAME} v1.0 · {#Config.WEAPONS} senjata`)
end

return DuelService

end

loaders["WeaponState"] = function()
-- ==== modul: WeaponState (src/client/DuelPoint/WeaponState.luau) ====
--[[
	DuelPoint :: WeaponState (client)
	Sumber kebenaran untuk senjata yang sedang dipegang di sisi client.
	Server tetap otoritatif untuk amunisi & damage; modul ini hanya
	menyimpan salinan agar HUD & viewmodel tidak perlu menanyakan
	server setiap frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")

local WeaponState = {}

export type LoadoutSnapshot = {
	cash: number,
	weaponId: string,
	weaponName: string,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
	stats: { [string]: number },
}

local current: { [string]: any } = {
	loadout = nil :: LoadoutSnapshot?,
	ammo = 0,
	magSize = 0,
	automatic = false,
	weaponDef = nil,
}

local listeners: { (() -> ()) } = {}

local function fireChanged()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

function WeaponState.onChanged(callback: () -> ())
	table.insert(listeners, callback)
end

function WeaponState.setLoadout(snapshot: LoadoutSnapshot)
	current.loadout = snapshot
	local def = Config.getWeapon(snapshot.weaponId)
	current.weaponDef = def
	if not def then
		return
	end
	current.automatic = def.Automatic
	local magSize = snapshot.stats and snapshot.stats.magSize or def.MagSize
	current.magSize = math.floor(magSize + 0.5)
	if current.ammo > current.magSize or current.ammo <= 0 then
		current.ammo = current.magSize
	end
	fireChanged()
end

function WeaponState.setAmmo(ammo: number, magSize: number?)
	current.ammo = math.max(0, math.floor(ammo))
	if magSize then
		current.magSize = math.floor(magSize)
	end
	fireChanged()
end

function WeaponState.consumeAmmo(): boolean
	if current.ammo <= 0 then
		return false
	end
	current.ammo -= 1
	fireChanged()
	return true
end

function WeaponState.getAmmo(): number
	return current.ammo
end

function WeaponState.getMagSize(): number
	return current.magSize
end

function WeaponState.getLoadout(): LoadoutSnapshot?
	return current.loadout
end

function WeaponState.getWeaponDef(): Config.WeaponDef?
	return current.weaponDef
end

function WeaponState.isAutomatic(): boolean
	return current.automatic == true
end

function WeaponState.getCash(): number
	local loadout = current.loadout
	return loadout and loadout.cash or 0
end

function WeaponState.getOwned(): { [string]: boolean }
	local loadout = current.loadout
	return loadout and loadout.owned or { pistol = true }
end

function WeaponState.getUtilityLevels(): { [string]: number }
	local loadout = current.loadout
	return loadout and loadout.utilityLevels or {}
end

function WeaponState.reset()
	current.loadout = nil
	current.weaponDef = nil
	current.ammo = 0
	current.magSize = 0
	fireChanged()
end

return WeaponState

end

loaders["Theme"] = function()
-- ==== modul: Theme (src/client/DuelPoint/UI/Theme.luau) ====
--[[
	DuelPoint :: UI Theme (client)
	Token warna, font, dan helper pembuat instance UI. Semua layar HUD
	memakai modul ini agar tampilannya konsisten.

	Desain: dark tactical — panel gelap, aksen kuning, sudut membulat,
	garis tipis. Semua dibuat lewat kode sehingga tidak butuh aset.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")

local Theme = {}

Theme.Colors = Config.COLORS
Theme.Font = Enum.Font.GothamMedium
Theme.FontBold = Enum.Font.GothamBold
Theme.FontBlack = Enum.Font.GothamBlack
Theme.FontMono = Enum.Font.Code
Theme.Corner = UDim.new(0, 10)
Theme.CornerSmall = UDim.new(0, 6)

-- ============================================================
-- BUILDERS
-- ============================================================

function Theme.new(className: string, props: { [string]: any }, children: { Instance }?): Instance
	local instance = Instance.new(className)
	for key, value in props do
		if key == "Parent" then
			continue
		end
		(instance :: any)[key] = value
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

function Theme.panel(props: { [string]: any }): Frame
	local merged = {
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
	}
	for key, value in props do
		merged[key] = value
	end
	local frame = Theme.new("Frame", merged) :: Frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Corner
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Stroke
	stroke.Thickness = 1
	stroke.Transparency = 0.25
	stroke.Parent = frame
	return frame
end

function Theme.label(props: { [string]: any }): TextLabel
	local merged = {
		BackgroundTransparency = 1,
		Font = Theme.Font,
		TextColor3 = Theme.Colors.Text,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
	}
	for key, value in props do
		merged[key] = value
	end
	return Theme.new("TextLabel", merged) :: TextLabel
end

function Theme.button(props: { [string]: any }): TextButton
	local merged = {
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Theme.FontBold,
		TextColor3 = Theme.Colors.Text,
		TextSize = 14,
	}
	for key, value in props do
		merged[key] = value
	end
	local button = Theme.new("TextButton", merged) :: TextButton
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.CornerSmall
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.Stroke
	stroke.Thickness = 1
	stroke.Parent = button
	return button
end

function Theme.padding(parent: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, pixels)
	padding.PaddingBottom = UDim.new(0, pixels)
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.Parent = parent
end

function Theme.gradient(parent: GuiObject, colorA: Color3, colorB: Color3, rotation: number?)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(colorA, colorB)
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

function Theme.corner(parent: Instance, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.CornerSmall
	corner.Parent = parent
	return corner
end

function Theme.stroke(parent: Instance, color: Color3?, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Colors.Stroke
	stroke.Transparency = transparency or 0
	stroke.Thickness = 1
	stroke.Parent = parent
	return stroke
end

-- Fungsi umum untuk menerapkan efek hover pada tombol.
function Theme.bindHover(button: TextButton, accent: Color3?)
	local hoverColor = accent or Theme.Colors.Accent
	local stroke = button:FindFirstChildOfClass("UIStroke")
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = hoverColor
		button.TextColor3 = Color3.fromRGB(24, 24, 28)
		if stroke then
			stroke.Color = hoverColor
		end
	end)
	button.MouseLeave:Connect(function()
		button.BackgroundColor3 = Theme.Colors.PanelLight
		button.TextColor3 = Theme.Colors.Text
		if stroke then
			stroke.Color = Theme.Colors.Stroke
		end
	end)
end

return Theme

end

loaders["HUD"] = function()
-- ==== modul: HUD (src/client/DuelPoint/UI/HUD.luau) ====
--[[
	DuelPoint :: HUD (client)
	Lapisan HUD in-game:
	  - Crosshair dinamis (melebar saat bergerak / menembak)
	  - Skor ronde + timer besar di atas
	  - Health bar + ammo + cash di bawah
	  - Hitmarker, popup damage, notifikasi, banner ronde
	  - Minimap sederhana di kanan atas

	Semua elemen memakai Theme agar konsisten dengan menu.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")

local WeaponState = require_module("WeaponState")
local CameraController = require_module("CameraController")
local Audio = require_module("Audio")
local Theme = require_module("Theme")

local HUD = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen: ScreenGui
local elements: { [string]: any } = {}

local crosshairParts: { Frame } = {}
local hitmarker: Frame
local hitmarkerLines: { Frame } = {}
local damagePopupContainer: Frame
local notificationContainer: Frame
local bannerFrame: Frame
local bannerTitle: TextLabel
local bannerSubtitle: TextLabel
local killFeed: Frame

local state = {
	health = 100,
	maxHealth = 100,
	scoreMe = 0,
	scoreThem = 0,
	round = 0,
	maxRounds = 0,
	timeLeft = 0,
	roundState = "Lobby",
	spectator = false,
	enemyName = "LAWAN",
	crosshairSpread = 6,
	targetSpread = 6,
	lastScoreUpdate = 0,
}

-- ============================================================
-- HELPER
-- ============================================================

local function makeText(parent: Instance, name: string, props: { [string]: any }): TextLabel
	local merged = {
		Name = name,
		BackgroundTransparency = 1,
		Parent = parent,
	}
	for key, value in props do
		merged[key] = value
	end
	return Theme.label(merged)
end

local function newCorner(parent: Instance, radius: UDim?)
	return Theme.corner(parent, radius)
end

-- ============================================================
-- BUILD
-- ============================================================

local function buildScoreboard()
	local container = Theme.new("Frame", {
		Name = "Scoreboard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.new(0, 460, 0, 74),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	elements.scoreboard = container

	local bar = Theme.panel({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 54),
		Parent = container,
	})

	-- sisi kiri (kamu)
	local left = makeText(bar, "LeftScore", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 18, 0.5, -8),
		Size = UDim2.new(0, 180, 0, 30),
		Font = Theme.FontBlack,
		TextSize = 26,
		TextColor3 = Config.COLORS.Success,
		Text = "0",
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	elements.leftScore = left

	local leftName = makeText(bar, "LeftName", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 20, 0.5, 14),
		Size = UDim2.new(0, 160, 0, 16),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = player.DisplayName,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	elements.leftName = leftName

	-- tengah
	local centerPanel = Theme.new("Frame", {
		Name = "CenterPanel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 150, 0, 54),
		BackgroundColor3 = Config.COLORS.PanelLight,
		BorderSizePixel = 0,
		Parent = container,
	})
	newCorner(centerPanel, UDim.new(0, 8))
	local centerStroke = Theme.stroke(centerPanel, Config.COLORS.Stroke, 0)
	centerStroke.Thickness = 1

	local timer = makeText(centerPanel, "Timer", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -6),
		Size = UDim2.new(1, 0, 0, 28),
		Font = Theme.FontBlack,
		TextSize = 24,
		TextColor3 = Config.COLORS.Text,
		Text = "0:00",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	elements.timer = timer
	elements.timerStroke = Theme.stroke(timer, Config.COLORS.Stroke, 0)

	local roundLabel = makeText(centerPanel, "RoundLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 14),
		Size = UDim2.new(1, 0, 0, 14),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "RONDE 0/0",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	elements.roundLabel = roundLabel

	-- sisi kanan (lawan)
	local right = makeText(bar, "RightScore", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -18, 0.5, -8),
		Size = UDim2.new(0, 180, 0, 30),
		Font = Theme.FontBlack,
		TextSize = 26,
		TextColor3 = Config.COLORS.Danger,
		Text = "0",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	elements.rightScore = right

	local rightName = makeText(bar, "RightName", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0.5, 14),
		Size = UDim2.new(0, 160, 0, 16),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "LAWAN",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	elements.rightName = rightName

	-- pips ronde (menang/kalah)
	local pips = Theme.new("Frame", {
		Name = "Pips",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.new(0, 400, 0, 12),
		BackgroundTransparency = 1,
		Parent = container,
	})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 4)
	layout.Parent = pips
	elements.pipsFrame = pips
	elements.pipLayout = layout
end

local function buildCrosshair()
	local container = Theme.new("Frame", {
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 40, 0, 40),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	elements.crosshair = container

	for i = 1, 4 do
		local line = Theme.new("Frame", {
			Name = "Line" .. i,
			BackgroundColor3 = Config.COLORS.Text,
			BackgroundTransparency = 0.08,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 2, 0, 8),
			Parent = container,
		})
		table.insert(crosshairParts, line)
	end

	-- Titik tengah
	local dot = Theme.new("Frame", {
		Name = "Dot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 3, 0, 3),
		BackgroundColor3 = Config.COLORS.Text,
		BorderSizePixel = 0,
		Parent = container,
	})
	newCorner(dot, UDim.new(1, 0))
	elements.crosshairDot = dot

	local stroke = Theme.stroke(container, Config.COLORS.Text, 1)
	stroke.Thickness = 0
	elements.crosshairStroke = stroke
end

local function buildHitmarker()
	hitmarker = Theme.new("Frame", {
		Name = "Hitmarker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 26, 0, 26),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = screen,
	})
	for i = 1, 4 do
		local line = Theme.new("Frame", {
			Name = "Line" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Config.COLORS.Text,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 2, 0, 9),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Rotation = (i - 1) * 90 + 45,
			Parent = hitmarker,
		})
		line.Position = UDim2.new(0.5, math.cos(math.rad((i - 1) * 90 + 45)) * 9, 0.5, math.sin(math.rad((i - 1) * 90 + 45)) * 9)
		table.insert(hitmarkerLines, line)
	end
end

local function buildBottomBar()
	-- Kiri bawah: health
	local healthPanel = Theme.panel({
		Name = "HealthPanel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -20),
		Size = UDim2.new(0, 260, 0, 62),
		Parent = screen,
	})
	elements.healthPanel = healthPanel

	local healthTitle = makeText(healthPanel, "Title", {
		Position = UDim2.new(0, 14, 0, 8),
		Size = UDim2.new(0, 60, 0, 14),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "HEALTH",
	})
	healthTitle.TextXAlignment = Enum.TextXAlignment.Left

	local healthValue = makeText(healthPanel, "Value", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 6),
		Size = UDim2.new(0, 80, 0, 18),
		Font = Theme.FontBold,
		TextSize = 16,
		TextColor3 = Config.COLORS.Text,
		Text = "100",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	elements.healthValue = healthValue

	local healthBarBg = Theme.new("Frame", {
		Name = "HealthBarBg",
		Position = UDim2.new(0, 14, 0, 30),
		Size = UDim2.new(1, -28, 0, 12),
		BackgroundColor3 = Color3.fromRGB(10, 12, 16),
		BorderSizePixel = 0,
		Parent = healthPanel,
	})
	newCorner(healthBarBg, UDim.new(0, 6))

	local healthFill = Theme.new("Frame", {
		Name = "HealthFill",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Config.COLORS.Success,
		BorderSizePixel = 0,
		Parent = healthBarBg,
	})
	newCorner(healthFill, UDim.new(0, 6))
	Theme.gradient(healthFill, Config.COLORS.Success, Color3.fromRGB(120, 240, 200), 0)
	elements.healthFill = healthFill
	elements.healthBarBg = healthBarBg

	-- Kanan bawah: ammo & cash
	local ammoPanel = Theme.panel({
		Name = "AmmoPanel",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.new(0, 260, 0, 92),
		Parent = screen,
	})
	elements.ammoPanel = ammoPanel

	local weaponName = makeText(ammoPanel, "WeaponName", {
		Position = UDim2.new(0, 14, 0, 8),
		Size = UDim2.new(1, -28, 0, 16),
		TextSize = 12,
		TextColor3 = Config.COLORS.Muted,
		Text = "STARTER PISTOL",
	})
	elements.weaponName = weaponName

	local ammoValue = makeText(ammoPanel, "AmmoValue", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 22),
		Size = UDim2.new(0, 120, 0, 34),
		Font = Theme.FontBlack,
		TextSize = 30,
		TextColor3 = Config.COLORS.Text,
		Text = "12",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	elements.ammoValue = ammoValue

	local ammoMax = makeText(ammoPanel, "AmmoMax", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 54),
		Size = UDim2.new(0, 90, 0, 14),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "/ 12",
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	elements.ammoMax = ammoMax

	local cashLabel = makeText(ammoPanel, "Cash", {
		Position = UDim2.new(0, 14, 1, -26),
		Size = UDim2.new(0, 200, 0, 18),
		Font = Theme.FontBold,
		TextSize = 14,
		TextColor3 = Config.COLORS.Accent,
		Text = "$0",
	})
	elements.cash = cashLabel

	-- Reload indicator
	local reloadLabel = makeText(ammoPanel, "ReloadLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 8),
		Size = UDim2.new(1, 0, 0, 20),
		Font = Theme.FontBold,
		TextSize = 13,
		TextColor3 = Config.COLORS.Accent,
		Text = "RELOAD...",
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	})
	elements.reloadLabel = reloadLabel
end

local function buildMinimap()
	local map = Theme.panel({
		Name = "Minimap",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 18),
		Size = UDim2.new(0, 150, 0, 150),
		BackgroundTransparency = 0.35,
		Parent = screen,
	})
	elements.minimap = map

	local inner = Theme.new("Frame", {
		Name = "Inner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 128, 0, 128),
		BackgroundColor3 = Color3.fromRGB(12, 14, 18),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Parent = map,
	})
	newCorner(inner, UDim.new(1, 0))
	elements.minimapInner = inner

	-- titik-titik: pemain (hijau) dan lawan (merah)
	local selfDot = Theme.new("Frame", {
		Name = "SelfDot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = Config.COLORS.Success,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Parent = inner,
	})
	newCorner(selfDot, UDim.new(1, 0))
	elements.minimapSelf = selfDot

	local enemyDot = Theme.new("Frame", {
		Name = "EnemyDot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = Config.COLORS.Danger,
		BorderSizePixel = 0,
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Visible = false,
		Parent = inner,
	})
	newCorner(enemyDot, UDim.new(1, 0))
	elements.minimapEnemy = enemyDot

	local label = makeText(map, "Label", {
		Position = UDim2.new(0, 8, 0, 6),
		Size = UDim2.new(0, 80, 0, 12),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "ARENA",
	})
	elements.minimapLabel = label
end

local function buildDamagePopups()
	local container = Theme.new("Frame", {
		Name = "DamagePopups",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -40),
		Size = UDim2.new(0, 200, 0, 100),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	damagePopupContainer = container
end

local function buildNotifications()
	local container = Theme.new("Frame", {
		Name = "Notifications",
		Position = UDim2.new(0, 20, 0, 110),
		Size = UDim2.new(0, 320, 0, 200),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = container
	notificationContainer = container
end

local function buildBanner()
	bannerFrame = Theme.new("Frame", {
		Name = "Banner",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.42, 0),
		Size = UDim2.new(0, 520, 0, 96),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = screen,
	})

	bannerTitle = makeText(bannerFrame, "Title", {
		Size = UDim2.new(1, 0, 0, 52),
		Font = Theme.FontBlack,
		TextSize = 44,
		TextColor3 = Config.COLORS.Accent,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	bannerTitle.Position = UDim2.new(0, 0, 0, -10)

	bannerSubtitle = makeText(bannerFrame, "Subtitle", {
		Position = UDim2.new(0, 0, 0, 46),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 15,
		TextColor3 = Config.COLORS.Muted,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	local line = Theme.new("Frame", {
		Name = "Accent",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 78),
		Size = UDim2.new(0, 3, 0, 18),
		BackgroundColor3 = Config.COLORS.Accent,
		BorderSizePixel = 0,
		Parent = bannerFrame,
	})
	newCorner(line, UDim.new(1, 0))
	elements.bannerLine = line
end

local function buildKillFeed()
	local container = Theme.new("Frame", {
		Name = "KillFeed",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 176),
		Size = UDim2.new(0, 260, 0, 120),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.Padding = UDim.new(0, 4)
	layout.Parent = container
	killFeed = container
end

local function buildSpectatorBar()
	local bar = Theme.panel({
		Name = "SpectatorBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -20),
		Size = UDim2.new(0, 380, 0, 40),
		Visible = false,
		Parent = screen,
	})
	elements.spectatorBar = bar
	local label = makeText(bar, "Label", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, -24, 0, 20),
		TextSize = 13,
		TextColor3 = Config.COLORS.Muted,
		Text = "Menonton duel · tunggu ronde berikutnya",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	elements.spectatorLabel = label
end

-- ============================================================
-- RENDER
-- ============================================================

local function updateCrosshair(dt: number)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local speed = 0
	if humanoid then
		speed = humanoid.MoveDirection.Magnitude
	end
	local target = Config.HUD.CrosshairGap + speed * 4
	state.crosshairSpread += (target - state.crosshairSpread) * math.min(1, dt * 10)
	local gap = math.max(Config.HUD.CrosshairGap, state.crosshairSpread)

	local layout = {
		{ position = UDim2.new(0.5, 0, 0.5, -gap - 4), size = UDim2.new(0, 2, 0, 8) },
		{ position = UDim2.new(0.5, 0, 0.5, gap + 4), size = UDim2.new(0, 2, 0, 8) },
		{ position = UDim2.new(0.5, -gap - 4, 0.5, 0), size = UDim2.new(0, 8, 0, 2) },
		{ position = UDim2.new(0.5, gap + 4, 0.5, 0), size = UDim2.new(0, 8, 0, 2) },
	}
	for index, part in crosshairParts do
		local config = layout[index]
		part.Position = config.position
		part.Size = config.size
	end
	elements.crosshair.Visible = not state.spectator
end

local function refreshAmmo()
	local ammo = WeaponState.getAmmo()
	local mag = WeaponState.getMagSize()
	local def = WeaponState.getWeaponDef()
	elements.ammoValue.Text = tostring(ammo)
	elements.ammoMax.Text = "/ " .. tostring(mag)
	elements.ammoValue.TextColor3 = ammo <= math.max(1, math.floor(mag * 0.2)) and Config.COLORS.Danger or Config.COLORS.Text
	if def then
		elements.weaponName.Text = string.upper(def.Name)
	end
	elements.cash.Text = Util.formatCash(WeaponState.getCash())
end

local function refreshHealth()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local ratio = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
	elements.healthFill.Size = UDim2.new(ratio, 0, 1, 0)
	elements.healthFill.BackgroundColor3 = if ratio > 0.55
		then Config.COLORS.Success
		elseif ratio > 0.25 then Config.COLORS.Accent
		else Config.COLORS.Danger
	elements.healthValue.Text = tostring(math.ceil(humanoid.Health))
	elements.healthValue.TextColor3 = ratio <= 0.25 and Config.COLORS.Danger or Config.COLORS.Text
end

local function refreshTimer()
	elements.timer.Text = Util.formatTime(state.timeLeft)
	elements.timer.TextColor3 = state.timeLeft <= 15 and Config.COLORS.Danger or Config.COLORS.Text
	elements.roundLabel.Text = `RONDE {state.round}/{state.maxRounds}`

	if state.timeLeft <= 10 and state.roundState == "Active" then
		elements.timer.TextColor3 = Config.COLORS.Danger
	end
end

local function refreshPips()
	local existing = elements.pipsFrame:GetChildren()
	for _, child in existing do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local total = math.max(state.maxRounds, state.round)
	for i = 1, math.min(total, 20) do
		local won = i <= state.scoreMe
		local lost = i <= state.scoreThem
		local color = Color3.fromRGB(40, 44, 54)
		if won then
			color = Config.COLORS.Success
		elseif lost then
			color = Config.COLORS.Danger
		end
		local pip = Theme.new("Frame", {
			Name = "Pip" .. i,
			Size = UDim2.new(0, 10, 0, 10),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = elements.pipsFrame,
		})
		newCorner(pip, UDim.new(1, 0))
	end
end

function HUD.setScores(me: number, them: number)
	state.scoreMe = me
	state.scoreThem = them
	elements.leftScore.Text = tostring(me)
	elements.rightScore.Text = tostring(them)
	refreshPips()
end

function HUD.setTimer(seconds: number)
	state.timeLeft = seconds
	refreshTimer()
end

function HUD.setRound(round: number, maxRounds: number, roundState: string)
	state.round = round
	state.maxRounds = maxRounds
	state.roundState = roundState
	refreshTimer()
	elements.scoreboard.Visible = roundState ~= "Lobby"
end

function HUD.setOpponent(name: string)
	state.enemyName = string.upper(name)
	elements.rightName.Text = string.upper(name)
end

function HUD.setSelf(name: string)
	elements.leftName.Text = string.upper(name)
end

function HUD.setSpectatorMode(isSpectator: boolean)
	state.spectator = isSpectator
	elements.spectatorBar.Visible = isSpectator
	elements.healthPanel.Visible = not isSpectator
	elements.ammoPanel.Visible = not isSpectator
	elements.crosshair.Visible = not isSpectator
	elements.minimap.Visible = not isSpectator
	if isSpectator then
		elements.spectatorLabel.Text = "Menonton duel · kamu ikut ronde berikutnya"
	end
end

function HUD.show()
	screen.Enabled = true
end

function HUD.hide()
	screen.Enabled = false
end

function HUD.isVisible(): boolean
	return screen.Enabled
end

-- ============================================================
-- EFEK & NOTIFIKASI
-- ============================================================

function HUD.hitmarker(kind: string?)
	local color = Config.COLORS.Text
	if kind == "kill" then
		color = Config.COLORS.Danger
	elseif kind == "headshot" then
		color = Config.COLORS.Accent
	end
	for _, line in hitmarkerLines do
		line.BackgroundColor3 = color
		line.BackgroundTransparency = 0
	end
	hitmarker.Visible = true
	Audio.hitmarker(kind)
	hitmarker.Size = UDim2.new(0, 18, 0, 18)
	TweenService:Create(hitmarker, TweenInfo.new(0.08), { Size = UDim2.new(0, 26, 0, 26) }):Play()
	task.delay(Config.HUD.HitmarkerTime, function()
		hitmarker.Visible = false
	end)
end

function HUD.damagePopup(amount: number, headshot: boolean?)
	local label = makeText(damagePopupContainer, "Damage", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5 + Util.randomInt(-12, 12) / 100, 0, 0.5, 0),
		Size = UDim2.new(0, 120, 0, 30),
		Font = Theme.FontBlack,
		TextSize = headshot and 26 or 20,
		TextColor3 = headshot and Config.COLORS.Accent or Config.COLORS.Danger,
		Text = (headshot and "HEADSHOT " or "-") .. tostring(math.floor(amount)),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 0,
	})
	TweenService:Create(label, TweenInfo.new(Config.HUD.DamagePopupTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = label.Position - UDim2.new(0, 0, 0, 60),
		TextTransparency = 1,
	}):Play()
	game:GetService("Debris"):AddItem(label, Config.HUD.DamagePopupTime + 0.1)
end

-- Indikator arah: busur kecil di sekitar crosshair yang menunjuk ke penembak.
function HUD.showDamageDirection(shooterName: string?, fromPosition: Vector3?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local relativeAngle = 0
	if root and typeof(fromPosition) == "Vector3" then
		local toShooter = (fromPosition - root.Position)
		local look = root.CFrame.LookVector
		local flatTo = Vector3.new(toShooter.X, 0, toShooter.Z)
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatTo.Magnitude > 0.1 and flatLook.Magnitude > 0.1 then
			local signed = math.atan2(flatLook:Cross(flatTo).Y, flatLook:Dot(flatTo))
			relativeAngle = math.deg(-signed)
		end
	end

	local container = elements.damageDirections
	if not container then
		container = Theme.new("Frame", {
			Name = "DamageDirections",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, 160, 0, 160),
			BackgroundTransparency = 1,
			Parent = screen,
		})
		elements.damageDirections = container
	end

	local arc = Theme.new("Frame", {
		Name = "Arc",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -46),
		Size = UDim2.new(0, 34, 0, 5),
		BackgroundColor3 = Config.COLORS.Danger,
		BorderSizePixel = 0,
		Rotation = relativeAngle,
		BackgroundTransparency = 0.1,
		Parent = container,
	})
	Theme.corner(arc, UDim.new(1, 0))
	TweenService:Create(arc, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0.5, -70),
	}):Play()
	game:GetService("Debris"):AddItem(arc, 0.65)

	if shooterName then
		local label = makeText(container, "Shooter", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 60),
			Size = UDim2.new(0, 160, 0, 14),
			TextSize = 10,
			TextColor3 = Config.COLORS.Danger,
			Text = string.upper(shooterName),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 0.25,
		})
		TweenService:Create(label, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		game:GetService("Debris"):AddItem(label, 0.55)
	end
end

function HUD.notify(kind: string, message: string)
	local color = Config.COLORS.Text
	if kind == "success" then
		color = Config.COLORS.Success
	elseif kind == "danger" then
		color = Config.COLORS.Danger
	elseif kind == "cash" then
		color = Config.COLORS.Accent
	end

	local panel = Theme.panel({
		Name = "Notif",
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundTransparency = 0.05,
		LayoutOrder = os.clock() * 1000,
		Parent = notificationContainer,
	})
	local accent = Theme.new("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 8),
		Size = UDim2.new(0, 3, 0, 24),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = panel,
	})
	newCorner(accent, UDim.new(1, 0))
	makeText(panel, "Text", {
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(1, -24, 1, 0),
		TextSize = 13,
		TextColor3 = color,
		Text = message,
		TextWrapped = true,
	})
	panel.BackgroundTransparency = 0.1
	panel.Position = UDim2.new(-0.08, 0, 0, 0)
	TweenService:Create(panel, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 0, 0),
	}):Play()
	task.delay(3.2, function()
		TweenService:Create(panel, TweenInfo.new(0.3), {
			BackgroundTransparency = 1,
		}):Play()
		for _, descendant in panel:GetDescendants() do
			if descendant:IsA("TextLabel") then
				TweenService:Create(descendant, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			end
		end
		task.delay(0.34, function()
			panel:Destroy()
		end)
	end)
end

function HUD.banner(text: string, subtext: string?, duration: number?, color: Color3?)
	bannerTitle.Text = text
	bannerSubtitle.Text = subtext or ""
	bannerTitle.TextColor3 = color or Config.COLORS.Accent
	elements.bannerLine.BackgroundColor3 = color or Config.COLORS.Accent
	bannerFrame.Visible = true
	bannerFrame.Size = UDim2.new(0, 480, 0, 96)
	bannerTitle.TextTransparency = 1
	bannerSubtitle.TextTransparency = 1
	TweenService:Create(bannerTitle, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
	TweenService:Create(bannerSubtitle, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	TweenService:Create(bannerFrame, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 560, 0, 96),
	}):Play()
	task.delay(duration or Config.ROUND_END_BANNER, function()
		TweenService:Create(bannerTitle, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
		TweenService:Create(bannerSubtitle, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
		task.delay(0.28, function()
			bannerFrame.Visible = false
		end)
	end)
end

function HUD.addKillFeed(entry: { name: string, weapon: string, isSelf: boolean })
	local row = Theme.new("Frame", {
		Name = "FeedRow",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundColor3 = Color3.fromRGB(14, 16, 20),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		LayoutOrder = os.clock() * 1000,
		Parent = killFeed,
	})
	newCorner(row, UDim.new(0, 4))
	makeText(row, "Text", {
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -16, 1, 0),
		TextSize = 12,
		TextColor3 = entry.isSelf and Config.COLORS.Success or Config.COLORS.Text,
		Text = `{entry.name}  →  {entry.weapon}`,
	})
	task.delay(4, function()
		if row.Parent then
			row:Destroy()
		end
	end)
end

-- ============================================================
-- MINIMAP
-- ============================================================

local function updateMinimap()
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myRoot then
		return
	end
	local arenaSize = Config.ARENA.Size
	local function toMap(position: Vector3): UDim2
		local x = math.clamp(position.X / (arenaSize.X / 2), -1, 1) * 0.5 + 0.5
		local z = math.clamp(position.Z / (arenaSize.Z / 2), -1, 1) * 0.5 + 0.5
		return UDim2.new(x, 0, z, 0)
	end
	elements.minimapSelf.Position = toMap(myRoot.Position)
	elements.minimapSelf.Rotation = math.deg(math.atan2(
		workspace.CurrentCamera.CFrame.LookVector.X,
		workspace.CurrentCamera.CFrame.LookVector.Z
	))
end

-- ============================================================
-- EVENT BINDING
-- ============================================================

local function bindEvents(stateRef: any)
	Net.event("StateChanged").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		state.roundState = payload.state or "Lobby"
		state.round = payload.round or 0
		state.maxRounds = payload.maxRounds or 0
		-- Timer lokal boleh berjalan mulus, tetapi selalu dikoreksi server.
		state.timeLeft = payload.timeLeft or 0
		HUD.setRound(state.round, state.maxRounds, state.roundState)

		local myScore = payload.scores and payload.scores[tostring(player.UserId)] or 0
		local opponentScore = 0
		if payload.players then
			for _, entry in payload.players do
				if entry.userId ~= player.UserId then
					opponentScore = payload.scores and payload.scores[tostring(entry.userId)] or 0
					HUD.setOpponent(entry.name)
				end
			end
		end
		HUD.setScores(myScore, opponentScore)
	end)

	Net.event("DuelStarted").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		for _, entry in payload.players or {} do
			if entry.userId ~= player.UserId then
				HUD.setOpponent(entry.name)
			else
				HUD.setSelf(entry.name)
			end
		end
		HUD.setSpectatorMode(false)
		if payload.botMatch then
			HUD.banner("MODE LATIHAN", `Lawan: {Config.BOT.Name} · lawan bot untuk latihan`, 2.6, Config.COLORS.Accent)
		else
			HUD.banner("DUEL DIMULAI", "Ronde pertama sebentar lagi", 2.2, Config.COLORS.Accent)
		end
	end)

	Net.event("RoundBanner").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		HUD.banner(payload.text or "", payload.subtext, payload.duration, payload.color)
	end)

	Net.event("HitConfirm").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		HUD.hitmarker(payload.kind)
		if payload.damage then
			HUD.damagePopup(payload.damage, payload.kind == "headshot")
		end
	end)

	Net.event("DamageFeedback").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		CameraController.addShake(0.5 + math.min(1.4, (payload.amount or 10) / 40))
		Audio.damageTaken()
		HUD.showDamageDirection(payload.shooterName, payload.fromPosition)
		if payload.weaponId == "bot" then
			HUD.notify("danger", `{Config.BOT.Name} menembakmu!`)
		end
		--- indikator arah damage sederhana: kilatan merah di pinggir layar
		local vignette = Theme.new("Frame", {
			Name = "DamageVignette",
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 0.72,
			BackgroundColor3 = Config.COLORS.Danger,
			BorderSizePixel = 0,
			Parent = screen,
		})
		TweenService:Create(vignette, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		game:GetService("Debris"):AddItem(vignette, 0.4)
		if payload.killed then
			HUD.banner("KAMU GUGUR", `Dihabisi {payload.shooterName or "lawan"}`, 2, Config.COLORS.Danger)
		end
	end)

	Net.event("Notify").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		HUD.notify(payload.kind or "info", payload.message or "")
	end)

	Net.event("LoadoutChanged").OnClientEvent:Connect(function(snapshot, eventData)
		if snapshot then
			WeaponState.setLoadout(snapshot)
		end
		if eventData then
			if eventData.type == "ammo" then
				WeaponState.setAmmo(eventData.ammo, eventData.magSize)
			elseif eventData.type == "reload" then
				WeaponState.setAmmo(eventData.ammo, eventData.magSize)
				HUD.notify("info", "Reload selesai")
			elseif eventData.type == "reward" and eventData.amount then
				HUD.notify("cash", `+{Util.formatCash(eventData.amount)}`)
			end
		end
		refreshAmmo()
	end)

	Net.event("DuelEnded").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.winnerUserId == player.UserId then
			Audio.roundStart()
			HUD.banner("KAMU MENANG!", `Skor {payload.players and payload.players[1] and payload.players[1].score or ""}`, 4, Config.COLORS.Success)
		elseif payload.tie then
			HUD.banner("SERI", "Skor imbang", 4, Config.COLORS.Muted)
		else
			HUD.banner("KAMU KALAH", `Pemenang: {payload.winnerName or "?"}`, 4, Config.COLORS.Danger)
		end
	end)

	Net.event("DuelLeft").OnClientEvent:Connect(function()
		HUD.setSpectatorMode(false)
		HUD.banner("MATCH SELESAI", "Bersiap untuk duel berikutnya", 3, Config.COLORS.Muted)
	end)
end

-- ============================================================
-- SETUP
-- ============================================================

function HUD.setup()
	screen = Instance.new("ScreenGui")
	screen.Name = "DuelPointHUD"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 5
	screen.Parent = playerGui

	buildScoreboard()
	buildCrosshair()
	buildHitmarker()
	buildBottomBar()
	buildMinimap()
	buildDamagePopups()
	buildNotifications()
	buildBanner()
	buildKillFeed()
	buildSpectatorBar()

	HUD.setSelf(player.DisplayName)
	refreshAmmo()
	bindEvents(state)

	-- Render loop untuk crosshair, health, timer.
	RunService.RenderStepped:Connect(function(dt)
		if not screen.Enabled then
			return
		end
		if player.Character and player.Character:FindFirstChildOfClass("Humanoid") then
			updateCrosshair(dt)
			refreshHealth()
			local ammoPanel = elements.reloadLabel
			local reloading = WeaponState.getAmmo() <= 0 and WeaponState.getMagSize() > 0
			ammoPanel.Visible = reloading
			refreshAmmo()
		end
		updateMinimap()
		if state.roundState == "Active" then
			state.timeLeft = math.max(0, state.timeLeft - dt)
			refreshTimer()
		end
	end)

	return HUD
end

return HUD

end

loaders["MainMenu"] = function()
-- ==== modul: MainMenu (src/client/DuelPoint/UI/MainMenu.luau) ====
--[[
	DuelPoint :: MainMenu (client)
	Layar lobby:
	  - Kartu profil (nama, tier, rating)
	  - Tombol "CARI LAWAN" -> memberi tahu server bahwa pemain siap
	  - Papan peringkat live
	  - Ringkasan aturan dan kontrol
	Menu ini muncul selama state = Lobby dan disembunyikan saat duel.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")

local Theme = require_module("Theme")
local WeaponState = require_module("WeaponState")

local MainMenu = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen: ScreenGui
local ratingLabel: TextLabel
local tierLabel: TextLabel
local statsLabel: TextLabel
local statusLabel: TextLabel
local leaderboardFrame: Frame
local loadoutLabel: TextLabel
local readyButton: TextButton
local isReady = false
local inMenu = true
local isDuelist = false
local leaderboardRows: { Frame } = {}

local function bindTap(button: GuiButton, callback: () -> ())
	button.MouseButton1Click:Connect(callback)
	button.Activated:Connect(callback)
end

-- ============================================================
-- KOMPONEN
-- ============================================================

local function createLeaderboardRow(entry: any, rank: number): Frame
	local row = Theme.new("Frame", {
		Name = "Rank" .. rank,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = rank == 1 and Color3.fromRGB(46, 40, 24) or Color3.fromRGB(20, 22, 28),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		LayoutOrder = rank,
		Parent = leaderboardFrame,
	})
	Theme.corner(row, UDim.new(0, 6))
	if entry.userId == player.UserId then
		local stroke = Theme.stroke(row, Config.COLORS.Accent, 0.15)
		stroke.Thickness = 1.5
	end
	Theme.label({
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(0, 26, 1, 0),
		Font = Theme.FontBold,
		TextSize = 13,
		TextColor3 = rank <= 3 and Config.COLORS.Accent or Config.COLORS.Muted,
		Text = "#" .. rank,
		Parent = row,
	})
	Theme.label({
		Position = UDim2.new(0, 40, 0, 0),
		Size = UDim2.new(1, -150, 1, 0),
		TextSize = 13,
		TextColor3 = Config.COLORS.Text,
		Text = entry.name,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0, 90, 1, 0),
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = entry.tierColor or Config.COLORS.Muted,
		Text = string.upper(entry.tier or "") .. " · " .. tostring(entry.rating),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	return row
end

local function refreshLeaderboard(list: { any })
	for _, row in leaderboardRows do
		row:Destroy()
	end
	leaderboardRows = {}
	for index, entry in list do
		if index > 8 then
			break
		end
		table.insert(leaderboardRows, createLeaderboardRow(entry, index))
	end
end

local function refreshProfile()
	task.spawn(function()
		local ok, data = pcall(function()
			return Net.function_("RequestMatchSetup"):InvokeServer()
		end)
		if not ok or not data or not data.profile then
			statusLabel.Text = "Gagal memuat profil."
			return
		end
		local profile = data.profile
		ratingLabel.Text = tostring(profile.rating) .. " RP"
		tierLabel.Text = string.upper(profile.tier)
		tierLabel.TextColor3 = profile.tierColor
		statsLabel.Text = string.format(
			"%d W · %d L · %d KILL · BEST %s",
			profile.wins,
			profile.losses,
			profile.kills,
			Util.formatCash(profile.bestCash)
		)
		if data.matchActive then
			isDuelist = data.isDuelist == true
			statusLabel.Text = isDuelist and "Duel sedang berlangsung..." or "Menonton duel berlangsung."
		end
	end)
end

local function setStatus(text: string, color: Color3?)
	statusLabel.Text = text
	statusLabel.TextColor3 = color or Config.COLORS.Muted
end

-- ============================================================
-- BUILD
-- ============================================================

local function build()
	screen = Instance.new("ScreenGui")
	screen.Name = "DuelPointMenu"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 8
	screen.Parent = playerGui

	local background = Theme.new("Frame", {
		Name = "Background",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(8, 9, 12),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = screen,
	})
	Theme.gradient(background, Color3.fromRGB(22, 24, 32), Color3.fromRGB(6, 7, 10), 115)

	-- Header
	local header = Theme.new("Frame", {
		Name = "Header",
		Position = UDim2.new(0, 40, 0, 32),
		Size = UDim2.new(1, -80, 0, 72),
		BackgroundTransparency = 1,
		Parent = screen,
	})
	Theme.label({
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, 400, 0, 40),
		Font = Theme.FontBlack,
		TextSize = 40,
		TextColor3 = Config.COLORS.Text,
		Text = string.upper(Config.GAME_NAME),
		Parent = header,
	})
	Theme.label({
		Position = UDim2.new(0, 4, 0, 40),
		Size = UDim2.new(0, 400, 0, 20),
		TextSize = 12,
		TextColor3 = Config.COLORS.Accent,
		Text = Config.GAME_TAGLINE,
		Parent = header,
	})
	local version = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 4),
		Size = UDim2.new(0, 200, 0, 16),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "v1.0 · 1v1 DUEL ARENA",
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = header,
	})
	_ = version

	-- Kartu profil
	local profileCard = Theme.panel({
		Name = "Profile",
		Position = UDim2.new(0, 40, 0, 128),
		Size = UDim2.new(0, 360, 0, 190),
		BackgroundTransparency = 0.05,
		Parent = screen,
	})
	local avatar = Theme.new("ImageLabel", {
		Name = "Avatar",
		Position = UDim2.new(0, 20, 0, 20),
		Size = UDim2.new(0, 64, 0, 64),
		BackgroundColor3 = Color3.fromRGB(30, 33, 42),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
		Parent = profileCard,
	})
	Theme.corner(avatar, UDim.new(1, 0))

	Theme.label({
		Position = UDim2.new(0, 98, 0, 22),
		Size = UDim2.new(1, -118, 0, 24),
		Font = Theme.FontBold,
		TextSize = 18,
		Text = player.DisplayName,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = profileCard,
	})
	tierLabel = Theme.label({
		Position = UDim2.new(0, 98, 0, 48),
		Size = UDim2.new(1, -118, 0, 18),
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = Config.COLORS.Muted,
		Text = "BRONZE",
		Parent = profileCard,
	})
	ratingLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 22),
		Size = UDim2.new(0, 120, 0, 22),
		Font = Theme.FontBold,
		TextSize = 16,
		TextColor3 = Config.COLORS.Accent,
		Text = "0 RP",
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = profileCard,
	})
	statsLabel = Theme.label({
		Position = UDim2.new(0, 20, 0, 100),
		Size = UDim2.new(1, -40, 0, 16),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "0 W · 0 L · 0 KILL",
		Parent = profileCard,
	})

	readyButton = Theme.button({
		Name = "Ready",
		Position = UDim2.new(0, 20, 0, 132),
		Size = UDim2.new(1, -40, 0, 42),
		Font = Theme.FontBlack,
		TextSize = 16,
		TextColor3 = Color3.fromRGB(20, 20, 24),
		BackgroundColor3 = Config.COLORS.Accent,
		Text = "CARI LAWAN",
		Parent = profileCard,
	})
	Theme.bindHover(readyButton, Config.COLORS.Success)
	bindTap(readyButton, function()
		isReady = not isReady
		if isReady then
			readyButton.Text = "SIAP · MENUNGGU LAWAN"
			readyButton.BackgroundColor3 = Config.COLORS.Success
			Net.event("RequestReady"):FireServer()
			setStatus("Kamu siap. Menunggu pemain lain...", Config.COLORS.Success)
		else
			readyButton.Text = "CARI LAWAN"
			readyButton.BackgroundColor3 = Config.COLORS.Accent
			setStatus("Tekan cari lawan untuk memulai duel.", Config.COLORS.Muted)
		end
	end)

	statusLabel = Theme.label({
		Position = UDim2.new(0, 40, 0, 330),
		Size = UDim2.new(0, 360, 0, 36),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "Mencari lawan...",
		TextWrapped = true,
		Parent = screen,
	})

	-- Papan peringkat
	local board = Theme.panel({
		Name = "Leaderboard",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -40, 0, 128),
		Size = UDim2.new(0, 380, 0, 380),
		BackgroundTransparency = 0.05,
		Parent = screen,
	})
	Theme.label({
		Position = UDim2.new(0, 18, 0, 14),
		Size = UDim2.new(1, -36, 0, 20),
		Font = Theme.FontBlack,
		TextSize = 16,
		TextColor3 = Config.COLORS.Text,
		Text = "PAPAN PERINGKAT",
		Parent = board,
	})
	Theme.label({
		Position = UDim2.new(0, 18, 0, 34),
		Size = UDim2.new(1, -36, 0, 14),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "Rating direset setiap season. Menang +25, kalah +5.",
		Parent = board,
	})
	leaderboardFrame = Theme.new("Frame", {
		Name = "Rows",
		Position = UDim2.new(0, 14, 0, 56),
		Size = UDim2.new(1, -28, 1, -70),
		BackgroundTransparency = 1,
		Parent = board,
	})
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = leaderboardFrame

	-- Panel aturan
	local rules = Theme.panel({
		Name = "Rules",
		Position = UDim2.new(0, 40, 0, 380),
		Size = UDim2.new(0, 360, 0, 200),
		Parent = screen,
	})
	Theme.label({
		Position = UDim2.new(0, 18, 0, 12),
		Size = UDim2.new(1, -36, 0, 18),
		Font = Theme.FontBold,
		TextSize = 13,
		TextColor3 = Config.COLORS.Accent,
		Text = "CARA BERMAIN",
		Parent = rules,
	})
	Theme.label({
		Name = "BotInfo",
		Position = UDim2.new(0, 18, 0, 120),
		Size = UDim2.new(1, -36, 0, 34),
		TextSize = 10,
		TextColor3 = Config.COLORS.Accent,
		Text = Config.BOT.Enabled
			and `Solo? Kamu akan melawan {Config.BOT.Name} otomatis bila sendirian.`
			or "Mode bot dimatikan (Config.BOT.Enabled = false).",
		TextWrapped = true,
		Parent = rules,
	})

	Theme.label({
		Position = UDim2.new(0, 18, 0, 34),
		Size = UDim2.new(1, -36, 0, 130),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = string.format(
			"• Duel 1v1, %d ronde, %d detik per ronde.\n• Satu kill = satu poin ronde.\n• Menang ronde: +%s · Kalah: +%s untuk belanja.\n• Belanja senjata saat jeda ronde (menu ARMORY).\n• Kalahkan lawan sebelum waktu habis untuk memenangkan ronde.",
			Config.MAX_ROUNDS,
			Config.ROUND_TIME,
			Util.formatCash(Config.ECONOMY.RoundWinReward),
			Util.formatCash(Config.ECONOMY.RoundLoseReward)
		),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = rules,
	})

	-- Kartu loadout ringkas (terlihat saat menonton / menunggu)
	loadoutLabel = Theme.label({
		Name = "LoadoutInfo",
		Position = UDim2.new(0, 40, 0, 574),
		Size = UDim2.new(0, 360, 0, 40),
		TextSize = 11,
		TextColor3 = Config.COLORS.Accent,
		Text = "",
		TextWrapped = true,
		Parent = screen,
	})

	-- Footer
	Theme.label({
		Name = "Footer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.new(0, 600, 0, 16),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "LMB tembak · Q bidik · R reload · Shift sprint · M buka armory saat jeda",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = screen,
	})
end

-- ============================================================
-- API
-- ============================================================

local function refreshLoadoutInfo()
	if not loadoutLabel then
		return
	end
	local loadout = WeaponState.getLoadout()
	if not loadout then
		loadoutLabel.Text = ""
		return
	end
	local levels = loadout.utilityLevels or {}
	loadoutLabel.Text = string.format(
		"Senjata: %s · Uang: %s · Armor %d · Ammo %d · Stim %d",
		loadout.weaponName,
		Util.formatCash(loadout.cash),
		levels.armor or 0,
		levels.ammo or 0,
		levels.stim or 0
	)
end

function MainMenu.show()
	if not screen then
		return
	end
	screen.Enabled = true
	inMenu = true
	refreshProfile()
	refreshLoadoutInfo()
end

function MainMenu.hide()
	if not screen then
		return
	end
	screen.Enabled = false
	inMenu = false
end

function MainMenu.isOpen(): boolean
	return inMenu
end

function MainMenu.setReady(value: boolean)
	isReady = value
	if readyButton then
		readyButton.Text = value and "SIAP · MENUNGGU LAWAN" or "CARI LAWAN"
		readyButton.BackgroundColor3 = value and Config.COLORS.Success or Config.COLORS.Accent
	end
end

function MainMenu.setup()
	build()
	refreshProfile()

	WeaponState.onChanged(refreshLoadoutInfo)

	Net.event("LeaderboardChanged").OnClientEvent:Connect(function(list)
		if typeof(list) == "table" then
			refreshLeaderboard(list)
		end
	end)

	Net.event("StateChanged").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local roster = payload.players or {}
		local isDuelistInRound = false
		for _, entry in roster do
			if entry.userId == player.UserId then
				isDuelistInRound = true
				break
			end
		end

		if payload.state == "Lobby" then
			if not inMenu then
				MainMenu.show()
			end
			if #roster > 0 then
				setStatus("Duel sedang berjalan. Kamu akan ikut setelah selesai.", Config.COLORS.Accent)
			elseif isReady then
				setStatus("Menunggu pemain kedua...", Config.COLORS.Success)
			else
				setStatus("Tekan CARI LAWAN untuk masuk antrean duel.", Config.COLORS.Muted)
			end
		elseif not isDuelistInRound then
			-- Penonton: tetap di menu dengan status.
			if not inMenu then
				MainMenu.show()
			end
			setStatus(`Menonton duel: {roster[1] and roster[1].name or "?"} vs {roster[2] and roster[2].name or "?"}`, Config.COLORS.Muted)
			readyButton.Visible = false
		else
			readyButton.Visible = true
			if inMenu then
				MainMenu.hide()
			end
		end
	end)

	Net.event("DuelStarted").OnClientEvent:Connect(function(payload)
		-- Hanya duelist yang keluar dari menu; penonton tetap melihat status.
		if typeof(payload) == "table" and payload.opponentUserId ~= nil then
			MainMenu.hide()
		end
	end)

	Net.event("DuelLeft").OnClientEvent:Connect(function()
		MainMenu.setReady(false)
		MainMenu.show()
	end)

	-- Refresh profil sesekali (rating bisa berubah setelah match).
	task.spawn(function()
		while true do
			task.wait(20)
			if inMenu then
				refreshProfile()
			end
		end
	end)

	return MainMenu
end

return MainMenu

end

loaders["MatchSummaryUI"] = function()
-- ==== modul: MatchSummaryUI (src/client/DuelPoint/MatchSummaryUI.luau) ====
--[[
	DuelPoint :: MatchSummaryUI (client)
	Overlay hasil akhir match: pemenang, skor, statistik per pemain, dan
	perubahan rating. Muncul saat remote DuelEnded diterima.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")

local Theme = require_module("Theme")

local MatchSummaryUI = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen: ScreenGui
local content: Frame

local function clear()
	for _, child in content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function addStatRow(parent: Instance, label: string, value: string, color: Color3?, order: number?)
	local row = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		LayoutOrder = order or 3,
		Parent = parent,
	})
	Theme.label({
		Size = UDim2.new(0.5, 0, 1, 0),
		TextSize = 12,
		TextColor3 = Theme.Colors.Muted,
		Text = label,
		Parent = row,
	})
	Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = color or Theme.Colors.Text,
		Text = value,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
end

local function show(payload: any)
	clear()
	screen.Enabled = true

	local won = payload.winnerUserId == player.UserId
	local tie = payload.tie == true
	local titleColor = tie and Theme.Colors.Muted or (won and Theme.Colors.Success or Theme.Colors.Danger)

	Theme.label({
		Size = UDim2.new(1, 0, 0, 44),
		Font = Theme.FontBlack,
		TextSize = 32,
		TextColor3 = titleColor,
		Text = tie and "SERI" or (won and "KAMU MENANG!" or "KAMU KALAH"),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = content,
	})

	Theme.label({
		Size = UDim2.new(1, 0, 0, 18),
		TextSize = 11,
		TextColor3 = Theme.Colors.Muted,
		Text = if tie then "Tidak ada pemenang" else `Pemenang: {payload.winnerName or "?"}`,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = content,
	})

	-- Tabel pemain
	local myEntry = nil
	local theirEntry = nil
	for _, entry in payload.players or {} do
		if entry.userId == player.UserId then
			myEntry = entry
		else
			theirEntry = entry
		end
	end

	local tableFrame = Theme.panel({
		Size = UDim2.new(1, 0, 0, 220),
		BackgroundTransparency = 0.3,
		Parent = content,
	})
	Theme.padding(tableFrame, 14)
	local tableLayout = Instance.new("UIListLayout")
	tableLayout.Padding = UDim.new(0, 4)
	tableLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tableLayout.Parent = tableFrame

	local myScore = myEntry and myEntry.score or 0
	local theirScore = theirEntry and theirEntry.score or 0

	local scoreRow = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = tableFrame,
	})
	Theme.label({
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 18),
		TextSize = 10,
		TextColor3 = Theme.Colors.Muted,
		Text = "SKOR AKHIR",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = scoreRow,
	})
	Theme.label({
		Position = UDim2.new(0, 0, 0, 18),
		Size = UDim2.new(0.4, 0, 0, 28),
		Font = Theme.FontBlack,
		TextSize = 24,
		TextColor3 = Theme.Colors.Success,
		Text = tostring(myScore),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = scoreRow,
	})
	Theme.label({
		Position = UDim2.new(0.4, 0, 0, 22),
		Size = UDim2.new(0.2, 0, 0, 24),
		Font = Theme.FontBold,
		TextSize = 14,
		TextColor3 = Theme.Colors.Muted,
		Text = "VS",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = scoreRow,
	})
	Theme.label({
		Position = UDim2.new(0.6, 0, 0, 18),
		Size = UDim2.new(0.4, 0, 0, 28),
		Font = Theme.FontBlack,
		TextSize = 24,
		TextColor3 = Theme.Colors.Danger,
		Text = tostring(theirScore),
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = scoreRow,
	})

	Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Colors.Stroke,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		Parent = tableFrame,
	})

	addStatRow(tableFrame, "Kill", tostring(myEntry and myEntry.kills or 0), Theme.Colors.Success, 3)
	addStatRow(tableFrame, "Death", tostring(myEntry and myEntry.deaths or 0), Theme.Colors.Danger, 4)
	addStatRow(tableFrame, "Damage", tostring(myEntry and myEntry.damage or 0), Theme.Colors.Accent, 5)
	addStatRow(tableFrame, "Sisa Uang", Util.formatCash(myEntry and myEntry.cash or 0), Theme.Colors.Accent, 6)

	Theme.label({
		Size = UDim2.new(1, 0, 0, 16),
		TextSize = 10,
		TextColor3 = Theme.Colors.Muted,
		Text = won and `Rating +{Config.RANK.WinBonus} · kembali ke lobby dalam beberapa detik`
			or `Rating +{Config.RANK.BasePoints} · kembali ke lobby dalam beberapa detik`,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = content,
	})

	content.Position = UDim2.new(0.5, 0, 0.5, 20)
	TweenService:Create(content, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0.5, 0),
	}):Play()

	task.delay(6, function()
		screen.Enabled = false
	end)
end

function MatchSummaryUI.setup()
	screen = Instance.new("ScreenGui")
	screen.Name = "DuelPointSummary"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 20
	screen.Enabled = false
	screen.Parent = playerGui

	local backdrop = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(5, 6, 9),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = screen,
	})

	content = Theme.panel({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 460, 0, 500),
		BackgroundTransparency = 0.02,
		Parent = screen,
	})
	Theme.padding(content, 24)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content

	Net.event("DuelEnded").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			show(payload)
		end
	end)

	return MatchSummaryUI
end

return MatchSummaryUI

end

loaders["StoreUI"] = function()
-- ==== modul: StoreUI (src/client/DuelPoint/UI/StoreUI.luau) ====
--[[
	DuelPoint :: StoreUI (client)
	Menu loadout yang muncul tiap jeda antar-ronde:
	  - Daftar senjata dengan harga & stat bar
	  - Upgrade utilitas
	  - Petunjuk kontrol
	Membeli = klik senjata/upgrade; server memvalidasi uang.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")

local WeaponState = require_module("WeaponState")
local Audio = require_module("Audio")
local Theme = require_module("Theme")

local StoreUI = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen: ScreenGui
local isOpen = false
local weaponRows: { [string]: Frame } = {}
local utilityRows: { [string]: Frame } = {}
local cashLabel: TextLabel
local infoLabel: TextLabel
local weaponList: Frame
local utilityList: Frame

local function bindTap(button: GuiButton, callback: () -> ())
	button.MouseButton1Click:Connect(callback)
	button.Activated:Connect(callback)
end

-- ============================================================
-- KOMPONEN
-- ============================================================

local function createWeaponRow(def: Config.WeaponDef): Frame
	local card = Theme.panel({
		Name = def.Id,
		Size = UDim2.new(1, -8, 0, 116),
		BackgroundTransparency = 0.2,
		Parent = weaponList,
	})

	-- Aksen warna senjata di kiri
	local accent = Theme.new("Frame", {
		Name = "Accent",
		Position = UDim2.new(0, 0, 0, 10),
		Size = UDim2.new(0, 4, 0, 96),
		BackgroundColor3 = def.Colors.Accent,
		BorderSizePixel = 0,
		Parent = card,
	})
	Theme.corner(accent, UDim.new(1, 0))

	local name = Theme.label({
		Name = "Name",
		Position = UDim2.new(0, 16, 0, 10),
		Size = UDim2.new(1, -140, 0, 20),
		Font = Theme.FontBold,
		TextSize = 15,
		Text = def.Name,
		Parent = card,
	})

	local category = Theme.label({
		Name = "Category",
		Position = UDim2.new(0, 16, 0, 30),
		Size = UDim2.new(1, -140, 0, 14),
		TextSize = 10,
		TextColor3 = def.Colors.Accent,
		Text = string.upper(def.Category) .. " · " .. (def.Automatic and "AUTO" or "SEMI"),
		Parent = card,
	})

	local desc = Theme.label({
		Name = "Description",
		Position = UDim2.new(0, 16, 0, 46),
		Size = UDim2.new(1, -150, 0, 32),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = def.Description,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})

	local statsHolder = Theme.new("Frame", {
		Name = "Stats",
		Position = UDim2.new(0, 16, 0, 82),
		Size = UDim2.new(1, -170, 0, 30),
		BackgroundTransparency = 1,
		Parent = card,
	})
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.FillDirection = Enum.FillDirection.Horizontal
	statsLayout.Padding = UDim.new(0, 12)
	statsLayout.Parent = statsHolder
	for statName in { "Damage", "FireRate", "Range", "Mobility" } do
		local value = def.Stats[statName] or 0
		local statBox = Theme.new("Frame", {
			Name = statName,
			Size = UDim2.new(0, 92, 1, 0),
			BackgroundTransparency = 1,
			Parent = statsHolder,
		})
		Theme.label({
			Size = UDim2.new(1, 0, 0, 10),
			TextSize = 9,
			TextColor3 = Config.COLORS.Muted,
			Text = string.upper(statName),
			Parent = statBox,
		})
		local bb = Theme.new("Frame", {
			Position = UDim2.new(0, 0, 0, 14),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundColor3 = Color3.fromRGB(38, 42, 52),
			BorderSizePixel = 0,
			Parent = statBox,
		})
		Theme.corner(bb, UDim.new(1, 0))
		local ff = Theme.new("Frame", {
			Size = UDim2.new(value / 100, 0, 1, 0),
			BackgroundColor3 = def.Colors.Accent,
			BorderSizePixel = 0,
			Parent = bb,
		})
		Theme.corner(ff, UDim.new(1, 0))
	end

	local price = Theme.label({
		Name = "Price",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 10),
		Size = UDim2.new(0, 110, 0, 18),
		Font = Theme.FontBold,
		TextSize = 15,
		TextColor3 = def.Price == 0 and Config.COLORS.Success or Config.COLORS.Accent,
		Text = def.Price == 0 and "GRATIS" or Util.formatCash(def.Price),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})

	local action = Theme.button({
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 36),
		Size = UDim2.new(0, 110, 0, 30),
		Text = "BELI & PAKAI",
		Parent = card,
	})
	Theme.bindHover(action)
	bindTap(action, function()
		if def.Price > 0 and not WeaponState.getOwned()[def.Id] and WeaponState.getCash() < def.Price then
			StoreUI.flashInfo("Uang tidak cukup untuk " .. def.Name, Config.COLORS.Danger)
			Audio.error()
			return
		end
		Audio.reloadEnd()
		Net.event("SelectWeapon"):FireServer(def.Id)
	end)

	local equipped = Theme.label({
		Name = "Equipped",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 74),
		Size = UDim2.new(0, 110, 0, 16),
		TextSize = 10,
		TextColor3 = Config.COLORS.Success,
		Text = "SEDANG DIPAKAI",
		TextXAlignment = Enum.TextXAlignment.Right,
		Visible = false,
		Parent = card,
	})

	card:SetAttribute("Price", def.Price)
	card:SetAttribute("Id", def.Id)
	weaponRows[def.Id] = card
	return card
end

local function createUtilityRow(util: { Id: string, Name: string, Price: number, Description: string }): Frame
	local card = Theme.panel({
		Name = util.Id,
		Size = UDim2.new(1, -8, 0, 62),
		BackgroundTransparency = 0.2,
		Parent = utilityList,
	})
	local name = Theme.label({
		Name = "Name",
		Position = UDim2.new(0, 14, 0, 8),
		Size = UDim2.new(1, -130, 0, 18),
		Font = Theme.FontBold,
		TextSize = 13,
		Text = util.Name,
		Parent = card,
	})
	local level = Theme.label({
		Name = "Level",
		Position = UDim2.new(0, 14, 0, 26),
		Size = UDim2.new(1, -130, 0, 14),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = util.Description,
		Parent = card,
	})
	local price = Theme.label({
		Name = "Price",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.new(0, 100, 0, 16),
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = Config.COLORS.Accent,
		Text = Util.formatCash(util.Price),
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = card,
	})
	local action = Theme.button({
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 28),
		Size = UDim2.new(0, 100, 0, 26),
		Text = "BELI",
		TextSize = 12,
		Parent = card,
	})
	Theme.bindHover(action)
	bindTap(action, function()
		Audio.reloadEnd()
		Net.event("BuyUtility"):FireServer(util.Id)
	end)
	utilityRows[util.Id] = card
	return card
end

-- ============================================================
-- STATE UI
-- ============================================================

function StoreUI.flashInfo(message: string, color: Color3?)
	infoLabel.Text = message
	infoLabel.TextColor3 = color or Config.COLORS.Text
	infoLabel.TextTransparency = 0
	TweenService:Create(infoLabel, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
end

local function refresh()
	local loadout = WeaponState.getLoadout()
	if not loadout then
		return
	end
	cashLabel.Text = Util.formatCash(loadout.cash)
	local owned = WeaponState.getOwned()
	for id, card in weaponRows do
		local action = card:FindFirstChild("Action") :: TextButton?
		local equipped = card:FindFirstChild("Equipped") :: TextLabel?
		local price = card:FindFirstChild("Price")
		if action then
			if loadout.weaponId == id then
				action.Text = "DIPAKAI"
				action.BackgroundColor3 = Config.COLORS.Success
				_ = price
			elseif owned[id] then
				action.Text = "PAKAI"
				action.BackgroundColor3 = Theme.Colors.PanelLight
			else
				local def = Config.getWeapon(id)
				local canAfford = def ~= nil and loadout.cash >= def.Price
				action.Text = canAfford and "BELI & PAKAI" or "BELI"
				action.BackgroundColor3 = Theme.Colors.PanelLight
				action.TextTransparency = canAfford and 0 or 0.45
			end
			if equipped then
				equipped.Visible = loadout.weaponId == id
			end
		end
	end

	for id, card in utilityRows do
		local level = loadout.utilityLevels[id] or 0
		local maxLevel = Config.UTIL_MAX_LEVEL[id] or 1
		local action = card:FindFirstChild("Action") :: TextButton?
		local levelLabel = card:FindFirstChild("Level") :: TextLabel?
		local priceLabel = card:FindFirstChild("Price") :: TextLabel?
		if action then
			if level >= maxLevel then
				action.Text = "MAX"
				action.BackgroundColor3 = Config.COLORS.Success
			else
				action.Text = `BELI ({level}/{maxLevel})`
				action.BackgroundColor3 = Theme.Colors.PanelLight
			end
		end
		if levelLabel then
			local util = Config.UTILITIES
			for _, entry in util do
				if entry.Id == id then
					levelLabel.Text = `{entry.Description} · LV {level}/{maxLevel}`
					break
				end
			end
		end
		if priceLabel then
			local base = Config.UTIL_PRICES[id] or 0
			priceLabel.Text = Util.formatCash(math.floor(base * (1 + level * 0.75)))
		end
	end
end

-- ============================================================
-- BUILD
-- ============================================================

local function build()
	screen = Instance.new("ScreenGui")
	screen.Name = "DuelPointStore"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 10
	screen.Enabled = false
	screen.Parent = playerGui

	local backdrop = Theme.new("Frame", {
		Name = "Backdrop",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(6, 7, 10),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = screen,
	})

	local window = Theme.panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 900, 0, 520),
		BackgroundTransparency = 0.02,
		Parent = screen,
	})

	local title = Theme.label({
		Position = UDim2.new(0, 24, 0, 18),
		Size = UDim2.new(0, 400, 0, 26),
		Font = Theme.FontBlack,
		TextSize = 22,
		Text = "ARMORY",
		Parent = window,
	})

	local subtitle = Theme.label({
		Position = UDim2.new(0, 24, 0, 44),
		Size = UDim2.new(0, 500, 0, 16),
		TextSize = 11,
		TextColor3 = Config.COLORS.Muted,
		Text = "Pilih senjata & upgrade. Pembelian berlaku ronde berikutnya.",
		Parent = window,
	})

	cashLabel = Theme.label({
		Name = "Cash",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -60, 0, 18),
		Size = UDim2.new(0, 220, 0, 26),
		Font = Theme.FontBold,
		TextSize = 20,
		TextColor3 = Config.COLORS.Accent,
		Text = "$0",
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = window,
	})

	local closeButton = Theme.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 14),
		Size = UDim2.new(0, 32, 0, 32),
		Text = "X",
		TextSize = 14,
		Font = Theme.FontBlack,
		Parent = window,
	})
	Theme.bindHover(closeButton, Config.COLORS.Danger)
	bindTap(closeButton, function()
		StoreUI.close()
	end)

	infoLabel = Theme.label({
		Name = "Info",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -24, 0, 44),
		Size = UDim2.new(0, 400, 0, 16),
		TextSize = 11,
		TextColor3 = Config.COLORS.Text,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTransparency = 1,
		Parent = window,
	})

	-- Panel kiri: senjata
	local weaponPanel = Theme.new("Frame", {
		Name = "WeaponPanel",
		Position = UDim2.new(0, 24, 0, 78),
		Size = UDim2.new(0, 552, 1, -150),
		BackgroundColor3 = Color3.fromRGB(14, 16, 20),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = window,
	})
	Theme.corner(weaponPanel)
	Theme.padding(weaponPanel, 8)

	local weaponScroll = Theme.new("ScrollingFrame", {
		Name = "Scroll",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = weaponPanel,
	})
	local weaponLayout = Instance.new("UIListLayout")
	weaponLayout.Padding = UDim.new(0, 8)
	weaponLayout.Parent = weaponScroll
	weaponList = weaponScroll :: any

	-- Panel kanan: utilitas + kontrol
	local utilPanel = Theme.new("Frame", {
		Name = "UtilityPanel",
		Position = UDim2.new(0, 592, 0, 78),
		Size = UDim2.new(1, -616, 0, 268),
		BackgroundColor3 = Color3.fromRGB(14, 16, 20),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = window,
	})
	Theme.corner(utilPanel)
	Theme.padding(utilPanel, 8)

	Theme.label({
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -16, 0, 18),
		Font = Theme.FontBold,
		TextSize = 13,
		TextColor3 = Config.COLORS.Accent,
		Text = "UPGRADE RONDE",
		Parent = utilPanel,
	})

	local utilScroll = Theme.new("ScrollingFrame", {
		Name = "Scroll",
		Position = UDim2.new(0, 0, 0, 24),
		Size = UDim2.new(1, 0, 1, -24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = utilPanel,
	})
	local utilLayout = Instance.new("UIListLayout")
	utilLayout.Padding = UDim.new(0, 6)
	utilLayout.Parent = utilScroll
	utilityList = utilScroll :: any

	-- Panel kontrol
	local controls = Theme.panel({
		Name = "Controls",
		Position = UDim2.new(0, 592, 0, 360),
		Size = UDim2.new(1, -616, 0, 96),
		Parent = window,
	})
	Theme.label({
		Position = UDim2.new(0, 12, 0, 8),
		Size = UDim2.new(1, -24, 0, 16),
		Font = Theme.FontBold,
		TextSize = 12,
		TextColor3 = Config.COLORS.Accent,
		Text = "KONTROL",
		Parent = controls,
	})
	Theme.label({
		Position = UDim2.new(0, 12, 0, 26),
		Size = UDim2.new(1, -24, 0, 64),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "LMB: tembak · Q: bidik (ADS) · R: reload · Shift: sprint · WASD: gerak · Space: lompat",
		TextWrapped = true,
		Parent = controls,
	})

	-- Footer hint
	Theme.label({
		Name = "Footer",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -48, 0, 16),
		TextSize = 10,
		TextColor3 = Config.COLORS.Muted,
		Text = "Ikuti brief toko saat jeda ronde. Uang sisa tidak dibawa ke match berikutnya.",
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = window,
	})

	-- Isi senjata
	local order = { "pistol", "smg", "rifle", "shotgun" }
	for _, id in order do
		local def = Config.getWeapon(id)
		if def then
			createWeaponRow(def)
		end
	end
	for _, util in Config.UTILITIES do
		createUtilityRow(util)
	end
end

-- ============================================================
-- API
-- ============================================================

function StoreUI.open()
	if not screen then
		return
	end
	refresh()
	screen.Enabled = true
	isOpen = true
end

function StoreUI.close()
	if not screen then
		return
	end
	screen.Enabled = false
	isOpen = false
end

function StoreUI.toggle()
	if isOpen then
		StoreUI.close()
	else
		StoreUI.open()
	end
end

function StoreUI.isOpen(): boolean
	return isOpen
end

function StoreUI.setup()
	build()
	WeaponState.onChanged(refresh)
	Net.event("LoadoutChanged").OnClientEvent:Connect(function()
		if isOpen then
			refresh()
		end
	end)
	return StoreUI
end

return StoreUI

end

loaders["Types"] = function()
-- ==== modul: Types (src/shared/DuelPoint/Types.luau) ====
--[[
	DuelPoint :: Types
	Tipe data bersama untuk payload remote. Berguna untuk autocomplete
	di Luau dan mencegah salah nama field.
]]

export type WeaponId = string

export type PlayerLoadout = {
	cash: number,
	weaponId: WeaponId,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
}

export type RoundState = "Lobby" | "Starting" | "Active" | "Ending" | "Finished"

export type DuelState = {
	state: RoundState,
	round: number,
	maxRounds: number,
	timeLeft: number,
	freezeTime: number,
	players: { Player },
	scores: { [number]: number },
	lastWinnerUserId: number?,
	lastReason: string?,
}

export type DamageEvent = {
	amount: number,
	distance: number,
	weaponId: string,
	bodyPart: string,
	killed: boolean,
}

export type HitmarkerKind = "normal" | "headshot" | "kill"

export type NotifyKind = "info" | "success" | "danger" | "cash"

return {}

end

loaders["Viewmodels"] = function()
-- ==== modul: Viewmodels (src/client/DuelPoint/Viewmodels.luau) ====
--[[
	DuelPoint :: Viewmodels (client)
	Membuat model senjata orang pertama secara prosedural (tanpa aset
	eksternal). Setiap viewmodel adalah Model dengan PrimaryPart "Root"
	yang di-CFrame setiap RenderStepped.

	Nama part yang dipakai Controller:
	  - "Muzzle" : titik api & asap
	  - "Slide"  : bagian yang mundur saat menembak (pistol/rifle)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require_module("Config")

local Viewmodels = {}

export type ViewmodelData = {
	model: Model,
	root: Part,
	muzzle: BasePart?,
	slide: BasePart?,
	parts: { BasePart },
	weaponId: string,
}

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.Metal
	-- Viewmodel harus unanchored agar WeldConstraint benar-benar mengikuti
	-- root yang di-CFrame setiap frame.
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function buildPistol(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Slide", Vector3.new(0.16, 0.22, 0.62), CFrame.new(0, 0.02, 0), main).Parent = root
	part("Grip", Vector3.new(0.14, 0.34, 0.16), CFrame.new(0, -0.22, 0.18) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(32, 34, 40)).Parent = root
	part("TriggerGuard", Vector3.new(0.1, 0.05, 0.16), CFrame.new(0, -0.12, 0.02), Color3.fromRGB(24, 26, 30)).Parent = root
	part("Barrel", Vector3.new(0.09, 0.09, 0.2), CFrame.new(0, 0.02, -0.4), Color3.fromRGB(20, 22, 26)).Parent = root
	local sight = part("SightAccent", Vector3.new(0.06, 0.035, 0.05), CFrame.new(0, 0.145, -0.26), accent, Enum.Material.Neon)
	sight.Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.12, 0.12, 0.06), CFrame.new(0, 0.02, -0.52), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
	data.slide = root:FindFirstChild("Slide") :: BasePart?
end

local function buildSMG(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.18, 0.26, 0.72), CFrame.new(0, 0.02, 0.02), main).Parent = root
	part("Handle", Vector3.new(0.14, 0.3, 0.16), CFrame.new(0, -0.22, 0.18) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(30, 32, 38)).Parent = root
	part("Stock", Vector3.new(0.12, 0.14, 0.3), CFrame.new(0, 0.04, 0.52), Color3.fromRGB(34, 36, 42)).Parent = root
	part("Magazine", Vector3.new(0.1, 0.3, 0.12), CFrame.new(0, -0.24, -0.08) * CFrame.Angles(math.rad(8), 0, 0), accent).Parent = root
	part("Barrel", Vector3.new(0.1, 0.1, 0.26), CFrame.new(0, 0.02, -0.46), Color3.fromRGB(20, 22, 26)).Parent = root
	part("Rail", Vector3.new(0.08, 0.04, 0.4), CFrame.new(0, 0.17, -0.05), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.14, 0.14, 0.06), CFrame.new(0, 0.02, -0.6), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local function buildRifle(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.19, 0.28, 0.92), CFrame.new(0, 0.02, 0.04), main).Parent = root
	part("Handguard", Vector3.new(0.16, 0.2, 0.5), CFrame.new(0, 0.01, -0.6), Color3.fromRGB(30, 33, 40)).Parent = root
	part("Handle", Vector3.new(0.15, 0.32, 0.18), CFrame.new(0, -0.24, 0.24) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(28, 30, 36)).Parent = root
	part("Stock", Vector3.new(0.14, 0.2, 0.4), CFrame.new(0, 0.02, 0.66), Color3.fromRGB(32, 34, 40)).Parent = root
	part("Magazine", Vector3.new(0.12, 0.36, 0.16), CFrame.new(0, -0.28, -0.12) * CFrame.Angles(math.rad(6), 0, 0), Color3.fromRGB(40, 42, 48)).Parent = root
	part("Barrel", Vector3.new(0.1, 0.1, 0.34), CFrame.new(0, 0.01, -0.98), Color3.fromRGB(18, 20, 24)).Parent = root
	part("Scope", Vector3.new(0.1, 0.1, 0.3), CFrame.new(0, 0.2, -0.12), Color3.fromRGB(22, 24, 30)).Parent = root
	part("RailAccent", Vector3.new(0.07, 0.04, 0.6), CFrame.new(0, 0.17, -0.02), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.14, 0.14, 0.06), CFrame.new(0, 0.01, -1.18), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local function buildShotgun(data: ViewmodelData, main: Color3, accent: Color3)
	local root = data.root
	part("Body", Vector3.new(0.2, 0.24, 0.7), CFrame.new(0, 0.02, 0.04), main).Parent = root
	part("BarrelTop", Vector3.new(0.12, 0.12, 0.66), CFrame.new(0, 0.11, -0.7), Color3.fromRGB(26, 28, 34)).Parent = root
	part("BarrelBottom", Vector3.new(0.1, 0.1, 0.62), CFrame.new(0, -0.04, -0.7), Color3.fromRGB(22, 24, 30)).Parent = root
	part("Handle", Vector3.new(0.15, 0.32, 0.18), CFrame.new(0, -0.24, 0.22) * CFrame.Angles(math.rad(-10), 0, 0), Color3.fromRGB(28, 30, 36)).Parent = root
	part("Stock", Vector3.new(0.14, 0.22, 0.42), CFrame.new(0, 0.0, 0.6), Color3.fromRGB(34, 30, 28)).Parent = root
	part("PumpAccent", Vector3.new(0.16, 0.06, 0.3), CFrame.new(0, -0.04, -0.52), accent, Enum.Material.Neon).Parent = root
	local muzzle = part("Muzzle", Vector3.new(0.16, 0.16, 0.06), CFrame.new(0, 0.03, -1.06), Color3.fromRGB(10, 10, 12))
	muzzle.Transparency = 1
	muzzle.Parent = root
	data.muzzle = muzzle
end

local BUILDERS: { [string]: (ViewmodelData, Color3, Color3) -> () } = {
	Pistol = buildPistol,
	SMG = buildSMG,
	Rifle = buildRifle,
	Shotgun = buildShotgun,
}

-- Model viewmodel dibuat sebagai anak dari kamera. Di Roblox, model yang
-- menjadi anak Camera otomatis mengikuti kamera, sehingga cukup mengatur
-- CFrame part root: part lain di-weld ke root.
function Viewmodels.create(weaponId: string, camera: Camera): ViewmodelData?
	local def = Config.getWeapon(weaponId)
	if not def then
		return nil
	end
	local root = part("Root", Vector3.new(0.2, 0.2, 0.2), camera.CFrame, Color3.new(1, 1, 1))
	root.Transparency = 1
	root.Material = Enum.Material.SmoothPlastic
	local model = Instance.new("Model")
	model.Name = "Viewmodel_" .. weaponId
	model.Parent = camera
	root.Parent = model
	model.PrimaryPart = root

	local data: ViewmodelData = {
		model = model,
		root = root,
		muzzle = nil,
		slide = nil,
		parts = {},
		weaponId = weaponId,
	}

	local builder = BUILDERS[def.ViewModel]
	if builder then
		builder(data, def.Colors.Main, def.Colors.Accent)
	end

	-- Weld semua part ke root agar ikut bergerak saat root di-CFrame.
	local rootCFrame = root.CFrame
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= root then
			local relative = rootCFrame:ToObjectSpace(descendant.CFrame)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = descendant
			descendant.CFrame = rootCFrame * relative
			table.insert(data.parts, descendant)
		end
	end
	return data
end

-- Kilatan muzzle dibuat sebagai bagian dari model (ter-weld) sehingga
-- mengikuti kamera tanpa jitter.
function Viewmodels.attachMuzzleFlash(data: ViewmodelData?, color: Color3): Part?
	if not data or not data.muzzle then
		return nil
	end
	local flash = part("MuzzleFlash", Vector3.new(0.34, 0.34, 0.34), data.muzzle.CFrame, color, Enum.Material.Neon)
	flash.Transparency = 0.15
	flash.Parent = data.model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = data.root
	weld.Part1 = flash
	weld.Parent = flash
	flash.CFrame = data.muzzle.CFrame
	return flash
end

function Viewmodels.destroy(data: ViewmodelData?)
	if data and data.model then
		data.model:Destroy()
	end
end

return Viewmodels

end

loaders["WeaponController"] = function()
-- ==== modul: WeaponController (src/client/DuelPoint/WeaponController.luau) ====
--[[
	DuelPoint :: WeaponController (client)
	Menangani:
	- Input tembak / ADS / reload
	- Viewmodel (bob, sway, kick, ADS blend)
	- Efek tembakan lokal: flash, tracer, casing, recoil kamera
	- Raycast lokal untuk umpan balik instan, lalu lapor ke server
	  (server tetap memutuskan damage)

	Tidak ada logika yang bisa "menipu" server di sini: damage selalu
	dihitung ulang di server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Config = require_module("Config")
local Net = require_module("Net")
local Util = require_module("Util")

local WeaponState = require_module("WeaponState")
local Viewmodels = require_module("Viewmodels")
local CameraController = require_module("CameraController")
local Audio = require_module("Audio")

local WeaponController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local viewmodel: Viewmodels.ViewmodelData? = nil

local state = {
	inputBlocked = false,
	canFire = true,
	lastShot = 0,
	holdingFire = false,
	aiming = false,
	aimAlpha = 0,
	reloading = false,
	reloadStartedAt = 0,
	reloadDuration = 1,
	reloadEndsAt = 0,
	sprinting = false,
	bobTime = 0,
	sway = Vector2.new(),
	kick = Vector3.new(),
	kickRotation = Vector3.new(),
	muzzleFlash = nil :: PointLight?,
}

local userInputSprint = false

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

-- ============================================================
-- VIEWMODEL
-- ============================================================

local function ensureViewmodel()
	local def = WeaponState.getWeaponDef()
	if not def then
		return
	end
	if viewmodel and viewmodel.weaponId == def.Id then
		return
	end
	Viewmodels.destroy(viewmodel)
	viewmodel = Viewmodels.create(def.Id, camera)
	if viewmodel and viewmodel.muzzle then
		local light = Instance.new("PointLight")
		light.Color = def.Colors.Accent
		light.Brightness = 0
		light.Range = 16
		light.Shadows = false
		light.Parent = viewmodel.muzzle
		state.muzzleFlash = light
	end
	state.aimAlpha = 0
end

local function refreshAfterLoadoutChanged()
	ensureViewmodel()
end

WeaponState.onChanged(refreshAfterLoadoutChanged)

-- ============================================================
-- EFEK TEMBAKAN
-- ============================================================

local function muzzleWorldPosition(): Vector3
	if viewmodel and viewmodel.muzzle then
		return viewmodel.muzzle.Position
	end
	return camera.CFrame.Position + camera.CFrame.LookVector * 1.5
end

local function flashMuzzle()
	local data = viewmodel
	if not data then
		return
	end
	if state.muzzleFlash then
		state.muzzleFlash.Brightness = 4
		task.delay(0.045, function()
			if state.muzzleFlash then
				state.muzzleFlash.Brightness = 0
			end
		end)
	end
	local def = WeaponState.getWeaponDef()
	local flash = Viewmodels.attachMuzzleFlash(data, def and def.Colors.Accent or Color3.fromRGB(255, 210, 120))
	if flash then
		Debris:AddItem(flash, 0.055)
	end
end

local function spawnTracer(from: Vector3, to: Vector3, color: Color3)
	local distance = (to - from).Magnitude
	if distance < 2 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Size = Vector3.new(0.08, 0.08, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = color
	tracer.Transparency = 0.25
	tracer.Parent = workspace
	TweenService:Create(tracer, TweenInfo.new(0.09), { Transparency = 1 }):Play()
	Debris:AddItem(tracer, 0.12)
end

local function spawnImpact(position: Vector3, normal: Vector3)
	local puff = Instance.new("Part")
	puff.Shape = Enum.PartType.Ball
	puff.Size = Vector3.new(0.22, 0.22, 0.22)
	puff.Color = Color3.fromRGB(230, 226, 216)
	puff.Material = Enum.Material.SmoothPlastic
	puff.Anchored = true
	puff.CanCollide = false
	puff.CanQuery = false
	puff.CFrame = CFrame.new(position + normal * 0.1)
	puff.Parent = workspace
	TweenService:Create(puff, TweenInfo.new(0.22), { Size = Vector3.new(1.1, 1.1, 1.1), Transparency = 1 }):Play()
	Debris:AddItem(puff, 0.26)
end

local function spawnCasing()
	if not viewmodel or not viewmodel.muzzle then
		return
	end
	local casing = Instance.new("Part")
	casing.Size = Vector3.new(0.06, 0.06, 0.14)
	casing.Color = Color3.fromRGB(214, 176, 88)
	casing.Material = Enum.Material.Metal
	casing.CanCollide = false
	casing.CanQuery = false
	casing.CFrame = camera.CFrame * CFrame.new(0.7, -0.4, -1.2)
	casing.Parent = workspace
	casing.AssemblyLinearVelocity = camera.CFrame.RightVector * Util.randomInt(4, 9) + Vector3.new(0, 6, 0)
	casing.AssemblyAngularVelocity = Vector3.new(Util.randomInt(-15, 15), Util.randomInt(-15, 15), Util.randomInt(-15, 15))
	Debris:AddItem(casing, 1.2)
end

-- ============================================================
-- RAYCAST
-- ============================================================

local function getShooterRoot(): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function performShot()
	local def = WeaponState.getWeaponDef()
	local character = player.Character
	local humanoid = getHumanoid()
	if not def or not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if state.reloading then
		return
	end

	local now = os.clock()
	if now - state.lastShot < 1 / def.FireRate then
		return
	end
	state.lastShot = now

	local ammo = WeaponState.getAmmo()
	if ammo <= 0 then
		Audio.emptyClick()
		WeaponController.reload()
		return
	end

	local root = getShooterRoot()
	if not root then
		return
	end

	local origin = camera.CFrame.Position
	local baseDirection = camera.CFrame.LookVector
	local spread = def.Spread
	if state.aimAlpha > 0.5 then
		spread = def.SpreadAim
	end
	-- Bergerak mengurangi akurasi, berdiri diam sempurna.
	if humanoid.MoveDirection.Magnitude > 0.1 then
		spread *= 1.35
	end

	local function castOne(direction: Vector3): (RaycastResult?, Vector3)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character, camera, viewmodel and viewmodel.model or camera }
		local result = workspace:Raycast(origin, direction * def.Range, params)
		if result then
			return result, result.Position
		end
		return nil, origin + direction * def.Range
	end

	-- Server harus tahu tembakan INI dulu sebelum laporan hit, agar
	-- validasi rate-of-fire & amunisi di server sinkron.
	Net.event("FireShot"):FireServer(baseDirection)

	local pellets = def.Pellets or 1
	local muzzlePos = muzzleWorldPosition()

	for i = 1, pellets do
		local direction = Util.spreadDirection(baseDirection, spread, Util.random())
		local result, hitPos = castOne(direction)

		if result then
			spawnImpact(result.Position, result.Normal)
			local targetCharacter = result.Instance and result.Instance:FindFirstAncestorOfClass("Model")
			local targetPlayer = targetCharacter and Players:GetPlayerFromCharacter(targetCharacter)
			if targetPlayer and targetPlayer ~= player then
				Net.event("ReportHit"):FireServer(result.Instance, result.Position, result.Normal)
			end
		end
		spawnTracer(muzzlePos, hitPos, def.Colors.Accent)
	end

	-- Umpan balik lokal
	WeaponState.consumeAmmo()
	flashMuzzle()
	spawnCasing()
	Audio.shot(def.Id, nil, true)

	-- Recoil kamera: dorongan kecil ke atas + sedikit ke samping.
	CameraController.addRecoil(def.Kickback)
	if state.muzzleFlash then
		state.muzzleFlash.Brightness = 3.5
	end

	-- Kick viewmodel
	state.kick += Vector3.new(0, 0, Config.VIEWMODEL.KickAmount * (def.Pellets and 2 or 1))
	state.kickRotation += Vector3.new(
		Config.VIEWMODEL.KickRotation,
		Util.randomInt(-40, 40) / 100 * Config.VIEWMODEL.KickRotation,
		0
	)

end

-- ============================================================
-- RELOAD / ADS
-- ============================================================

function WeaponController.reload()
	local def = WeaponState.getWeaponDef()
	if not def or state.reloading then
		return
	end
	local magSize = WeaponState.getMagSize()
	if WeaponState.getAmmo() >= magSize then
		return
	end
	state.reloading = true
	state.reloadStartedAt = os.clock()
	state.reloadDuration = def.ReloadTime
	state.reloadEndsAt = os.clock() + def.ReloadTime
	Net.event("ReloadWeapon"):FireServer()
	Audio.reloadStart()
	task.delay(def.ReloadTime, function()
		Audio.reloadEnd()
		if os.clock() >= state.reloadEndsAt then
			state.reloading = false
		end
	end)
end

local function setAiming(value: boolean)
	state.aiming = value
end

function WeaponController.isAiming(): boolean
	return state.aiming
end

-- HUD/menu UI memblokir input tembak saat menu terbuka (mis. Armory).
function WeaponController.setInputBlocked(blocked: boolean)
	state.inputBlocked = blocked
	if blocked then
		state.holdingFire = false
	end
end

function WeaponController.isInputBlocked(): boolean
	return state.inputBlocked
end

function WeaponController.getAimAlpha(): number
	return state.aimAlpha
end

-- ============================================================
-- INPUT
-- ============================================================

local function onInputBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	local humanoid = getHumanoid()
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if WeaponController.isInputBlocked() then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		if input.KeyCode == Enum.KeyCode.R then
			WeaponController.reload()
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			if not userInputSprint then
				userInputSprint = true
				Net.event("SetSprinting"):FireServer(true)
			end
		elseif input.KeyCode == Enum.KeyCode.Q then
			setAiming(true)
		end
		return
	end
	state.holdingFire = true
	performShot()
end

local function onInputEnded(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		state.holdingFire = false
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		if userInputSprint then
			userInputSprint = false
			Net.event("SetSprinting"):FireServer(false)
		end
	elseif input.KeyCode == Enum.KeyCode.Q then
		setAiming(false)
	end
end

local function tryAutoFire()
	if not state.holdingFire then
		return
	end
	local def = WeaponState.getWeaponDef()
	if def and def.Automatic then
		performShot()
	end
end

-- ============================================================
-- UPDATE LOOP
-- ============================================================

local function update(dt: number)
	local def = WeaponState.getWeaponDef()
	local humanoid = getHumanoid()
	if not def or not humanoid or humanoid.Health <= 0 then
		return
	end
	if not viewmodel then
		ensureViewmodel()
		if not viewmodel then
			return
		end
	end

	-- ADS blend
	local aimSpeed = 1 / math.max(0.05, def.AimTime)
	local target = state.aiming and 1 or 0
	state.aimAlpha += (target - state.aimAlpha) * math.min(1, dt * aimSpeed * 4)
	local fovTarget = 70 + (def.AimZoom - 70) * state.aimAlpha
	camera.FieldOfView += (fovTarget - camera.FieldOfView) * math.min(1, dt * 14)

	-- Sway dari gerakan mouse
	local delta = UserInputService:GetMouseDelta()
	if state.aimAlpha > 0.3 then
		delta *= 0.35
	end
	local swayTarget = Vector2.new(
		math.clamp(delta.X / 40, -1, 1),
		math.clamp(delta.Y / 40, -1, 1)
	)
	state.sway = state.sway:Lerp(swayTarget, math.min(1, dt * 10))

	-- Bob saat berjalan
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	if moving then
		state.bobTime += dt * (userInputSprint and 12 or Config.VIEWMODEL.BobSpeed)
	else
		state.bobTime += dt * 2
	end
	local bob = if moving
		then Vector3.new(
			math.cos(state.bobTime) * Config.VIEWMODEL.BobAmount,
			math.abs(math.sin(state.bobTime)) * Config.VIEWMODEL.BobAmount,
			0
		)
		else Vector3.zero

	-- Recoil pemulihan
	state.kick = state.kick:Lerp(Vector3.zero, math.min(1, dt * Config.VIEWMODEL.RecoverSpeed))
	state.kickRotation = state.kickRotation:Lerp(Vector3.zero, math.min(1, dt * Config.VIEWMODEL.RecoverSpeed))
	CameraController.updateRecoil(dt)

	-- Hitung CFrame viewmodel
	local hip = CFrame.new(Config.VIEWMODEL.HipPosition + bob) * CFrame.Angles(
		math.rad(Config.VIEWMODEL.HipRotation.X),
		math.rad(Config.VIEWMODEL.HipRotation.Y),
		math.rad(Config.VIEWMODEL.HipRotation.Z)
	)
	local aim = CFrame.new(Config.VIEWMODEL.AimPosition + bob * 0.4) * CFrame.Angles(
		math.rad(Config.VIEWMODEL.AimRotation.X),
		math.rad(Config.VIEWMODEL.AimRotation.Y),
		math.rad(Config.VIEWMODEL.AimRotation.Z)
	)
	local sprint = CFrame.new(Config.VIEWMODEL.SprintPosition + bob * 1.2) * CFrame.Angles(
		math.rad(Config.VIEWMODEL.SprintRotation.X),
		math.rad(Config.VIEWMODEL.SprintRotation.Y),
		math.rad(Config.VIEWMODEL.SprintRotation.Z)
	)

	local blend = hip:Lerp(aim, state.aimAlpha)
	if userInputSprint and moving then
		blend = blend:Lerp(sprint, 0.35)
	end

	-- Animasi reload: senjata turun & miring, lalu kembali.
	if state.reloading then
		local progress = math.clamp((os.clock() - state.reloadStartedAt) / math.max(0.1, state.reloadDuration), 0, 1)
		local dip = math.sin(progress * math.pi)
		blend = blend * CFrame.new(0, -0.22 * dip, 0.05 * dip) * CFrame.Angles(math.rad(-38 * dip), math.rad(-14 * dip), math.rad(18 * dip))
	end
	local swayCFrame = CFrame.Angles(0, 0, math.rad(state.sway.X * Config.VIEWMODEL.SwayMax))
		* CFrame.Angles(math.rad(state.sway.Y * Config.VIEWMODEL.SwayMax), 0, 0)
	local kickCFrame = CFrame.new(0, 0, state.kick.Z) * CFrame.Angles(math.rad(-state.kickRotation.X), math.rad(state.kickRotation.Y), 0)

	local finalCFrame = camera.CFrame * blend * swayCFrame * kickCFrame
	if viewmodel then
		viewmodel.root.CFrame = finalCFrame
	end

	-- Auto reload saat kosong (tidak saat menu terbuka / sedang reload).
	if WeaponState.getAmmo() <= 0 and not state.reloading and not state.inputBlocked then
		WeaponController.reload()
	end
end

-- ============================================================
-- SETUP
-- ============================================================

function WeaponController.setup()
	camera = workspace.CurrentCamera
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.InputChanged:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q and input.UserInputState == Enum.UserInputState.End then
			setAiming(false)
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		if not player.Character then
			return
		end
		local humanoid = getHumanoid()
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		tryAutoFire()
		update(dt)
	end)

	player.CharacterAdded:Connect(function()
		state.reloading = false
		state.aiming = false
		state.aimAlpha = 0
		Viewmodels.destroy(viewmodel)
		viewmodel = nil
		task.wait(0.2)
		ensureViewmodel()
	end)

	player.CharacterRemoving:Connect(function()
		Viewmodels.destroy(viewmodel)
		viewmodel = nil
	end)

	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		camera = workspace.CurrentCamera
	end)
end

return WeaponController

end


-- ============================================================
-- ENTRY POINT
-- ============================================================

local ___bundled = true

--[[
	DuelPoint :: Main (client entry point)
	Urutan startup:
	  1. Tunggu folder shared dari ReplicatedStorage
	  2. Setup modul UI (panel/summary/menu/HUD) — HUD dibuat paling awal
	  3. Setup kamera & senjata
	  4. Hubungkan remote untuk sinkronisasi skor

	Semua UI dibuat lewat Script ini supaya mudah dicabut/dimodifikasi.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

-- Bundler menambahkan `local ___bundled = true` tepat sebelum baris ini.
-- Di mode Rojo penanda itu tidak ada, jadi modul dibaca dari ReplicatedStorage.
local Config
local Net

if ___bundled then
	Config = require_module("Config")
	Net = require_module("Net")
else
	local sharedFolder = ReplicatedStorage:WaitForChild("DuelPoint", 30)
	assert(sharedFolder ~= nil, "[DuelPoint] Folder shared DuelPoint tidak ditemukan di ReplicatedStorage.")
	Config = require(sharedFolder:WaitForChild("Config"))
	Net = require(sharedFolder:WaitForChild("Net"))
end

local Log = require_module("Log")

-- Modul lokal
local WeaponState = require_module("WeaponState")
local Audio = require_module("Audio")
local CameraController = require_module("CameraController")
local WeaponController = require_module("WeaponController")
local HUD = require_module("HUD")
local StoreUI = require_module("StoreUI")
local MainMenu = require_module("MainMenu")
local MatchSummaryUI = require_module("MatchSummaryUI")

local function setCoreGuis()
	local ok, err = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	if not ok then
		Log.warn("Gagal menonaktifkan CoreGui:", err)
	end
end

-- ============================================================
-- SINKRONISASI SKOR & STATE
-- ============================================================

local state = {
	inMatch = false,
	roundState = "Lobby",
}

local function updateHudVisibility()
	HUD.show()
	HUD.setSpectatorMode(not state.inMatch)
end

local function bindRemotes()
	Net.event("StateChanged").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		state.roundState = payload.state or "Lobby"
		if payload.state == "Active" or payload.state == "Starting" then
			state.inMatch = true
		elseif payload.state == "Lobby" then
			state.inMatch = false
		end
		updateHudVisibility()
		-- Toko terbuka otomatis saat jeda beli (Starting / RoundEnd).
		local canShop = payload.state == "Starting" or payload.state == "RoundEnd"
		if canShop and not MainMenu.isOpen() then
			StoreUI.open()
		else
			StoreUI.close()
		end
		WeaponController.setInputBlocked(StoreUI.isOpen() or MainMenu.isOpen())
	end)

	Net.event("DuelLeft").OnClientEvent:Connect(function()
		state.inMatch = false
		StoreUI.close()
		WeaponController.setInputBlocked(false)
		HUD.setSpectatorMode(true)
	end)

	Net.event("DuelStarted").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			state.inMatch = true
			HUD.setSpectatorMode(false)
		end
	end)

	Net.event("LoadoutChanged").OnClientEvent:Connect(function(snapshot)
		if snapshot then
			WeaponState.setLoadout(snapshot)
		end
	end)

	-- Suara tembakan lawan (posisi 3D di karakter mereka).
	Net.event("ShotFired").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local shooter = Players:GetPlayerByUserId(payload.userId)
		local character = shooter and shooter.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Audio.shot(payload.weaponId or "pistol", root and root.Position or nil, false)
	end)
end

-- ============================================================
-- INPUT TAMBAHAN
-- ============================================================

local function bindExtraInput()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			-- Buka/tutup armory manual (hanya saat jeda).
			StoreUI.toggle()
			WeaponController.setInputBlocked(StoreUI.isOpen() or MainMenu.isOpen())
		elseif input.KeyCode == Enum.KeyCode.P then
			-- Paksa reload ke server (untuk keperluan debug).
			Net.event("ReportState"):FireServer()
		end
	end)
end

-- ============================================================
-- STARTUP
-- ============================================================

setCoreGuis()

HUD.setup()
MatchSummaryUI.setup()
StoreUI.setup()
MainMenu.setup()
WeaponController.setup()
Audio.setup()
bindRemotes()
bindExtraInput()

-- Kamera recoil harus diterapkan SETELAH PlayerModule mengatur kamera.
-- BindToRenderStep dengan prioritas Camera+1 (201) menjamin urutan itu.
-- ScreenGui bawaan juga dimatikan agar tidak ada tombol default yang menghalangi.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
end)

game:GetService("RunService"):BindToRenderStep("DuelPointCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	CameraController.update(dt)
end)

-- Ambil loadout resmi (harga senjata, cash, stat) untuk HUD & toko.
task.spawn(function()
	local ok, data = pcall(function()
		return Net.function_("RequestMatchSetup"):InvokeServer()
	end)
	if ok and data and data.loadout then
		WeaponState.setLoadout(data.loadout)
	end
end)

-- Sinkronisasi awal: minta state terbaru dari server.
task.spawn(function()
	task.wait(1)
	Net.event("ReportState"):FireServer()
end)

task.spawn(function()
	while true do
		task.wait(10)
		if state.roundState == "Lobby" then
			MainMenu.show()
		end
	end
end)

Log.info(`Client siap · {Config.GAME_NAME} v1.0`)

