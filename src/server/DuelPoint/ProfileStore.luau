--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Log = require(ReplicatedStorage.DuelPoint.Log)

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
