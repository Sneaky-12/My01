--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local WeaponState = require(script.Parent.WeaponState)
local Viewmodels = require(script.Parent.Viewmodels)
local CameraController = require(script.Parent.CameraController)
local Audio = require(script.Parent.Audio)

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
