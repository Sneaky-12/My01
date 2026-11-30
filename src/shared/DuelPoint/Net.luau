--!strict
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
