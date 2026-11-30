--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)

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
