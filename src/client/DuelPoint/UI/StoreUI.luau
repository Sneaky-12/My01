--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local WeaponState = require(script.Parent.Parent.WeaponState)
local Audio = require(script.Parent.Parent.Audio)
local Theme = require(script.Parent.Theme)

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
