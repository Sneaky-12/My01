--!strict
--[[
	DuelPoint :: Main (server entry point)

	Ada dua cara memakai proyek ini:
	  A. BUNDLE SINGLE-FILE (paling mudah)
	     Salin dist/DuelPoint_Server.server.luau ke Script di
	     ServerScriptService. Semua modul sudah tertanam di dalamnya.

	  B. ROJO (untuk pengembangan)
	     Modul di src/shared disinkronkan ke ReplicatedStorage/DuelPoint
	     dan skrip ini berada di ServerScriptService/DuelPoint.
	     require() akan mengambil modul asli dari folder.

	Kode di bawah mendeteksi mode secara otomatis.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config: any = nil
pcall(function()
	Config = require(ReplicatedStorage.DuelPoint.Config)
end)

-- Bundler menambahkan `local ___bundled = true` tepat sebelum baris ini.
-- Di mode Rojo penanda itu tidak ada, jadi modul dibaca dari folder asli.
local DuelService
if ___bundled then
	DuelService = require_module("DuelService")
else
	DuelService = require(script.Parent.DuelService)
end

-- ============================================================
-- JALANKAN
-- ============================================================

local ok, err = pcall(function()
	DuelService.setup()
end)

if not ok then
	warn("[DuelPoint] Gagal menjalankan DuelService:", err)

	-- Tampilkan pesan singkat ke pemain supaya tidak bingung melihat dunia kosong.
	local Players = game:GetService("Players")
	local function showError(player: Player)
		local gui = player:FindFirstChild("PlayerGui")
		if not gui then
			return
		end
		local screen = Instance.new("ScreenGui")
		screen.Name = "DuelPointError"
		screen.ResetOnSpawn = false
		screen.IgnoreGuiInset = true
		screen.Parent = gui

		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0, 520, 0, 110)
		frame.Position = UDim2.new(0.5, 0, 0.42, 0)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = Color3.fromRGB(120, 20, 30)
		frame.BorderSizePixel = 0
		frame.Parent = screen

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = frame

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -32, 1, -32)
		label.Position = UDim2.new(0, 16, 0, 16)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 16
		label.TextWrapped = true
		label.Text = "DuelPoint gagal start.\nCek Window > Output di Studio untuk detail error."
		label.Parent = frame
	end

	for _, player in Players:GetPlayers() do
		showError(player)
	end
	Players.PlayerAdded:Connect(showError)
end

-- Log startup memakai Config.DEBUG.Silent agar mode senyap juga berlaku di sini.
local silent = false
if Config and Config.DEBUG then
	silent = Config.DEBUG.Silent == true
end
if RunService:IsStudio() and not silent then
	print("[DuelPoint] Server berjalan di Studio. Gunakan Test > Clients and Servers (2 pemain) untuk mencoba duel.")
end
