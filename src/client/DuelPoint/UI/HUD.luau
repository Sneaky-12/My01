--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local WeaponState = require(script.Parent.Parent.WeaponState)
local CameraController = require(script.Parent.Parent.CameraController)
local Audio = require(script.Parent.Parent.Audio)
local Theme = require(script.Parent.Theme)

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
