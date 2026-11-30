--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Log = require(ReplicatedStorage.DuelPoint.Log)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local Effects = require(script.Parent.Effects)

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
