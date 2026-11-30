--!strict
--[[
	DuelPoint :: MatchSummaryUI (client)
	Overlay hasil akhir match: pemenang, skor, statistik per pemain, dan
	perubahan rating. Muncul saat remote DuelEnded diterima.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)

local Theme = require(script.Parent.UI.Theme)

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
