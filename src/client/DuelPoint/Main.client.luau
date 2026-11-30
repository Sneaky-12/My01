--!strict
--[[
	DuelPoint :: Main (client entry point)
	Urutan startup:
	  1. Tunggu folder shared dari ReplicatedStorage
	  2. Setup modul UI (panel/summary/menu/HUD) — HUD dibuat paling awal
	  3. Setup kamera & senjata
	  4. Hubungkan remote untuk sinkronisasi skor

	Semua UI dibuat lewat Script ini supaya mudah dicabut/dimodifikasi.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

-- Bundler menambahkan `local ___bundled = true` tepat sebelum baris ini.
-- Di mode Rojo penanda itu tidak ada, jadi modul dibaca dari ReplicatedStorage.
local Config
local Net

if ___bundled then
	Config = require_module("Config")
	Net = require_module("Net")
else
	local sharedFolder = ReplicatedStorage:WaitForChild("DuelPoint", 30)
	assert(sharedFolder ~= nil, "[DuelPoint] Folder shared DuelPoint tidak ditemukan di ReplicatedStorage.")
	Config = require(sharedFolder:WaitForChild("Config"))
	Net = require(sharedFolder:WaitForChild("Net"))
end

local Log = require(ReplicatedStorage.DuelPoint.Log)

-- Modul lokal
local WeaponState = require(script.Parent.WeaponState)
local Audio = require(script.Parent.Audio)
local CameraController = require(script.Parent.CameraController)
local WeaponController = require(script.Parent.WeaponController)
local HUD = require(script.Parent.UI.HUD)
local StoreUI = require(script.Parent.UI.StoreUI)
local MainMenu = require(script.Parent.UI.MainMenu)
local MatchSummaryUI = require(script.Parent.MatchSummaryUI)

local function setCoreGuis()
	local ok, err = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	if not ok then
		Log.warn("Gagal menonaktifkan CoreGui:", err)
	end
end

-- ============================================================
-- SINKRONISASI SKOR & STATE
-- ============================================================

local state = {
	inMatch = false,
	roundState = "Lobby",
}

local function updateHudVisibility()
	HUD.show()
	HUD.setSpectatorMode(not state.inMatch)
end

local function bindRemotes()
	Net.event("StateChanged").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		state.roundState = payload.state or "Lobby"
		if payload.state == "Active" or payload.state == "Starting" then
			state.inMatch = true
		elseif payload.state == "Lobby" then
			state.inMatch = false
		end
		updateHudVisibility()
		-- Toko terbuka otomatis saat jeda beli (Starting / RoundEnd).
		local canShop = payload.state == "Starting" or payload.state == "RoundEnd"
		if canShop and not MainMenu.isOpen() then
			StoreUI.open()
		else
			StoreUI.close()
		end
		WeaponController.setInputBlocked(StoreUI.isOpen() or MainMenu.isOpen())
	end)

	Net.event("DuelLeft").OnClientEvent:Connect(function()
		state.inMatch = false
		StoreUI.close()
		WeaponController.setInputBlocked(false)
		HUD.setSpectatorMode(true)
	end)

	Net.event("DuelStarted").OnClientEvent:Connect(function(payload)
		if typeof(payload) == "table" then
			state.inMatch = true
			HUD.setSpectatorMode(false)
		end
	end)

	Net.event("LoadoutChanged").OnClientEvent:Connect(function(snapshot)
		if snapshot then
			WeaponState.setLoadout(snapshot)
		end
	end)

	-- Suara tembakan lawan (posisi 3D di karakter mereka).
	Net.event("ShotFired").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		local shooter = Players:GetPlayerByUserId(payload.userId)
		local character = shooter and shooter.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Audio.shot(payload.weaponId or "pistol", root and root.Position or nil, false)
	end)
end

-- ============================================================
-- INPUT TAMBAHAN
-- ============================================================

local function bindExtraInput()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			-- Buka/tutup armory manual (hanya saat jeda).
			StoreUI.toggle()
			WeaponController.setInputBlocked(StoreUI.isOpen() or MainMenu.isOpen())
		elseif input.KeyCode == Enum.KeyCode.P then
			-- Paksa reload ke server (untuk keperluan debug).
			Net.event("ReportState"):FireServer()
		end
	end)
end

-- ============================================================
-- STARTUP
-- ============================================================

setCoreGuis()

HUD.setup()
MatchSummaryUI.setup()
StoreUI.setup()
MainMenu.setup()
WeaponController.setup()
Audio.setup()
bindRemotes()
bindExtraInput()

-- Kamera recoil harus diterapkan SETELAH PlayerModule mengatur kamera.
-- BindToRenderStep dengan prioritas Camera+1 (201) menjamin urutan itu.
-- ScreenGui bawaan juga dimatikan agar tidak ada tombol default yang menghalangi.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
end)

game:GetService("RunService"):BindToRenderStep("DuelPointCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	CameraController.update(dt)
end)

-- Ambil loadout resmi (harga senjata, cash, stat) untuk HUD & toko.
task.spawn(function()
	local ok, data = pcall(function()
		return Net.function_("RequestMatchSetup"):InvokeServer()
	end)
	if ok and data and data.loadout then
		WeaponState.setLoadout(data.loadout)
	end
end)

-- Sinkronisasi awal: minta state terbaru dari server.
task.spawn(function()
	task.wait(1)
	Net.event("ReportState"):FireServer()
end)

task.spawn(function()
	while true do
		task.wait(10)
		if state.roundState == "Lobby" then
			MainMenu.show()
		end
	end
end)

Log.info(`Client siap · {Config.GAME_NAME} v1.0`)
