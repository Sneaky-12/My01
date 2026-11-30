--!strict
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

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local Theme = require(script.Parent.Theme)
local WeaponState = require(script.Parent.Parent.WeaponState)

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
