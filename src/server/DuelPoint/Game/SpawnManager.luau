--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)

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
