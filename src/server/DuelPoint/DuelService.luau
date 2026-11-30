--!strict
--[[
	DuelPoint :: DuelService (server) — otak permainan
	Menggabungkan RoundMachine, loadout, spawn, dan combat menjadi satu
	alur match 1v1.

	Alur match:
	  Lobby -> 2 pemain -> Starting (freeze) -> Active
	  -> kill / waktu habis -> RoundEnd -> ronde berikutnya (sampai MAX_ROUNDS)
	  -> MatchEnd -> ringkasan -> kembali ke Lobby

	Desain penting:
	- Hanya dua pemain yang bertanding; pemain lain jadi penonton.
	- Semua perubahan state dikirim ke client lewat remote StateChanged.
	- RoundMachine tidak menyentuh Player; DuelService yang menjembatani.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local Util = require(ReplicatedStorage.DuelPoint.Util)
local Log = require(ReplicatedStorage.DuelPoint.Log)

local Loadout = require(script.Parent.Loadout)
local ProfileStore = require(script.Parent.ProfileStore)
local CombatService = require(script.Parent.CombatService)
local MapBuilder = require(script.Parent.MapBuilder)
local RoundMachine = require(script.Parent.Game.RoundMachine)
local SpawnManager = require(script.Parent.Game.SpawnManager)
local Effects = require(script.Parent.Game.Effects)
local RateLimiter = require(script.Parent.RateLimiter)
local BotService = require(script.Parent.Game.BotService)

export type DuelRecord = {
	player: Player,
	index: number,
	kills: number,
	deaths: number,
	damageDealt: number,
	streak: number,
}

local DuelService = {}

local matchPlayers: { Player } = {}
local records: { [Player]: DuelRecord } = {}
local score: { [Player]: number } = {}
local machine: any = nil
local isRunning = false
local isFinalizing = false
local spectators: { [Player]: boolean } = {}
local botMatch = false
local botScore = 0
local rng = Random.new()
local sendingSnapshot = false

-- ============================================================
-- HELPERS
-- ============================================================

local function broadcastState()
	if not machine then
		return
	end
	local payload: any = machine:snapshot()
	payload.players = {}
	payload.scores = {}
	payload.spectatorCount = Util.count(Players:GetPlayers(), function(player)
		return spectators[player] == true and records[player] == nil
	end)
	payload.loadouts = {}
	for _, player in matchPlayers do
		local record = records[player]
		if record then
			table.insert(payload.players, {
				userId = player.UserId,
				name = player.DisplayName,
				index = record.index,
				kills = record.kills,
				deaths = record.deaths,
				streak = record.streak,
				alive = Util.isAlive(player),
			})
			payload.scores[tostring(player.UserId)] = score[player] or 0
		end
	end
	for _, player in matchPlayers do
		local loadout = Loadout.get(player)
		if loadout then
			payload.loadouts[tostring(player.UserId)] = Loadout.toClient(loadout)
		end
	end
	if botMatch then
		table.insert(payload.players, {
			userId = 0,
			name = Config.BOT.Name,
			index = 2,
			kills = 0,
			deaths = 0,
			streak = 0,
			alive = BotService.isAlive(),
			isBot = true,
		})
		payload.scores["0"] = botScore
		payload.botMatch = true
	end
	Net.event("StateChanged"):FireAllClients(payload)
end

local function broadcastLeaderboard()
	local list = {}
	for _, player in Players:GetPlayers() do
		local profile = ProfileStore.get(player)
		if profile then
			local tier = Config.getTier(profile.rating)
			table.insert(list, {
				userId = player.UserId,
				name = player.DisplayName,
				rating = profile.rating,
				wins = profile.wins,
				tier = tier.Name,
				tierColor = tier.Color,
			})
		end
	end
	table.sort(list, function(a, b)
		return a.rating > b.rating
	end)
	Net.event("LeaderboardChanged"):FireAllClients(list)
end

local function notify(player: Player, kind: string, message: string)
	Net.event("Notify"):FireClient(player, { kind = kind, message = message })
end

local function bannerAll(text: string, subtext: string?, duration: number?, color: Color3?)
	Net.event("RoundBanner"):FireAllClients({
		text = text,
		subtext = subtext,
		duration = duration or Config.ROUND_END_BANNER,
		color = color,
	})
end

-- Kecepatan jalan yang sah untuk pemain ini (dipakai juga oleh monitor
-- anti-speedhack).
local function computeWalkSpeed(player: Player): number
	local loadout = Loadout.get(player)
	if not loadout then
		return Config.MOVEMENT.BaseWalkSpeed
	end
	local def = Loadout.getWeaponDef(loadout)
	local perRound = Loadout.getSpeedMultiplier(loadout)
	return Config.MOVEMENT.BaseWalkSpeed * def.Speed * perRound
end

local function applyMovement(player: Player)
	local loadout = Loadout.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not loadout or not humanoid then
		return
	end
	humanoid.UseJumpPower = Config.MOVEMENT.UseJumpPower
	humanoid.WalkSpeed = computeWalkSpeed(player)
	humanoid.JumpPower = Config.MOVEMENT.DefaultJumpPower * Loadout.getJumpMultiplier(loadout)
	humanoid.JumpHeight = humanoid.JumpPower
	humanoid.MaxHealth = Loadout.getMaxHealth(loadout)
	humanoid.Health = math.min(humanoid.Health, humanoid.MaxHealth)
end

local function isSpectator(player: Player): boolean
	return spectators[player] == true and records[player] == nil
end

local function getPlayerByUserIdString(id: string?): Player?
	if not id or id == "0" then
		return nil -- "0" = bot
	end
	for _, player in matchPlayers do
		if tostring(player.UserId) == id then
			return player
		end
	end
	return nil
end

local function waitForCharacter(player: Player, timeout: number?): boolean
	if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
		return true
	end
	local deadline = os.clock() + (timeout or 5)
	while os.clock() < deadline do
		if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
			return true
		end
		task.wait(0.05)
	end
	return false
end

local function spawnDuelCharacter(player: Player, force: boolean?): boolean
	local existing = player.Character
	local humanoid = existing and existing:FindFirstChildOfClass("Humanoid")
	if existing and existing:FindFirstChild("HumanoidRootPart") and humanoid and humanoid.Health > 0 and not force then
		return true
	end
	player:LoadCharacter()
	return waitForCharacter(player, 6)
end

-- Dipasang sekali per pemain saat match dimulai. Menentukan ke mana
-- karakter baru harus muncul (arena ronde aktif atau lobby).
local function attachCharacterSpawnControl(player: Player)
	if player:GetAttribute("DuelPointSpawnBound") then
		return
	end
	player:SetAttribute("DuelPointSpawnBound", true)
	player.CharacterAdded:Connect(function(character)
		task.wait(0.05)
		SpawnManager.onCharacterReady(player, character)
		local record = records[player]
		if record and machine and (machine.state == "Starting" or machine.state == "Active") then
			local spawn = SpawnManager.getDuelSpawn(record.index)
			SpawnManager.spawnAt(player, spawn, machine.state == "Starting")
		elseif not record then
			SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
		end
	end)
end

-- ============================================================
-- RONDE
-- ============================================================

local function beginRound(round: number)
	if not machine then
		return
	end
	machine.timeLeft = Config.ROUND_TIME
	for index, player in matchPlayers do
		if player.Parent then
			spawnDuelCharacter(player)
			waitForCharacter(player, 3)
			local loadout = Loadout.get(player)
			if loadout then
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.MaxHealth = Loadout.getMaxHealth(loadout)
					humanoid.Health = humanoid.MaxHealth
				end
			end
			local spawn = SpawnManager.getDuelSpawn(index)
			SpawnManager.spawnAt(player, spawn, false)
			applyMovement(player)
			if Config.MOVEMENT.FreezeOnRoundPrepare then
				SpawnManager.freezeCharacter(player.Character :: Model, true)
			end
			SpawnManager.spawnEffect(spawn, index == 1 and Config.COLORS.Success or Config.COLORS.Danger)
			CombatService.refillAmmo(player)
			local roundLoadout = Loadout.get(player)
			if roundLoadout then
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(roundLoadout), { type = "roundStart" })
			end
		end
	end
	if botMatch then
		local botSpawn = SpawnManager.getDuelSpawn(2)
		BotService.spawn(botSpawn)
		BotService.setFrozen(true)
		BotService.setActive(false)
		for _, player in matchPlayers do
			BotService.setTarget(player)
			break
		end
		SpawnManager.spawnEffect(botSpawn, Config.COLORS.Danger)
	end
	bannerAll(`RONDE {round}`, "BERSIAP", Config.FREEZE_TIME, Config.COLORS.Accent)
	broadcastState()
end

local function releasePlayersForCombat()
	for _, player in matchPlayers do
		local character = player.Character
		if character then
			SpawnManager.freezeCharacter(character, false)
			applyMovement(player)
			-- Pastikan senjata di tangan tampil benar sejak awal ronde.
			local loadout = Loadout.get(player)
			if loadout then
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), { type = "roundLive" })
			end
		end
	end
	if botMatch then
		BotService.setFrozen(false)
		BotService.setActive(true)
	end
	bannerAll("MULAI!", nil, 0.8, Config.COLORS.Success)
	broadcastState()
end

local function rewardRoundEnd(winnerPlayer: Player?)
	for _, player in matchPlayers do
		local loadout = Loadout.get(player)
		if not loadout then
			continue
		end
		local rewards = if player == winnerPlayer
			then Config.ECONOMY.RoundWinReward
			else Config.ECONOMY.RoundLoseReward
		Loadout.addCash(loadout, rewards)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reward",
			amount = rewards,
		})
	end
end

local function endRound(winnerPlayer: Player?, reason: string)
	if not machine or machine.state ~= "RoundEnd" then
		return
	end
	if winnerPlayer then
		local record = records[winnerPlayer]
		if record then
			record.streak += 1
			ProfileStore.updateBestStreak(winnerPlayer, record.streak)
		end
		score[winnerPlayer] = (score[winnerPlayer] or 0) + 1
		local loser = DuelService.getOpponent(winnerPlayer)
		if loser and records[loser] then
			records[loser].streak = 0
		end
		local character = winnerPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Effects.celebration(root.Position, Config.COLORS.Accent)
		end
		bannerAll(
			`{Util.getDisplayName(winnerPlayer)} MENANG`,
			`Ronde {machine.round} · {reason}`,
			Config.ROUND_END_BANNER,
			Config.COLORS.Accent
		)
	else
		bannerAll("SERI", `Ronde {machine.round} · {reason}`, Config.ROUND_END_BANNER, Config.COLORS.Muted)
	end
	rewardRoundEnd(winnerPlayer)
	broadcastState()
	broadcastLeaderboard()
end

local function onRoundEnd(round: number, winnerKey: string?, reason: string)
	if winnerKey == "0" and botMatch then
		-- Bot memenangkan ronde.
		botScore += 1
		for _, player in matchPlayers do
			local loadout = Loadout.get(player)
			if loadout then
				Loadout.addCash(loadout, Config.ECONOMY.RoundLoseReward)
				Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
					type = "reward",
					amount = Config.ECONOMY.RoundLoseReward,
				})
			end
		end
		bannerAll(`${Config.BOT.Name} MENANG`, `Ronde {machine.round} · {reason}`, Config.ROUND_END_BANNER, Config.COLORS.Danger)
		broadcastState()
		return
	end
	endRound(getPlayerByUserIdString(winnerKey), reason or "Ronde selesai")
end

-- ============================================================
-- SELESAI MATCH
-- ============================================================

local function finalizeMatch()
	if isFinalizing then
		return
	end
	isFinalizing = true
	isRunning = false

	local winner: Player? = nil
	local best = -1
	local tie = false
	for _, player in matchPlayers do
		local value = score[player] or 0
		if value > best then
			best = value
			winner = player
			tie = false
		elseif value == best then
			tie = true
		end
	end
	if botMatch then
		-- Bandingkan skor pemain vs skor bot.
		local playerScore = 0
		for _, player in matchPlayers do
			playerScore = score[player] or 0
		end
		if botScore > playerScore then
			winner = nil
			tie = false
		elseif botScore == playerScore then
			tie = true
		end
	end

	local summary = {}
	for _, player in matchPlayers do
		local record = records[player]
		local loadout = Loadout.get(player)
		table.insert(summary, {
			userId = player.UserId,
			name = player.DisplayName,
			score = score[player] or 0,
			kills = record and record.kills or 0,
			deaths = record and record.deaths or 0,
			damage = record and math.floor(record.damageDealt) or 0,
			cash = loadout and loadout.cash or 0,
		})
	end
	table.sort(summary, function(a, b)
		return a.score > b.score
	end)

	local winnerName = (winner and not tie) and Util.getDisplayName(winner) or (tie and "Tidak ada" or Config.BOT.Name)
	Net.event("DuelEnded"):FireAllClients({
		winnerUserId = winner and winner.UserId or nil,
		winnerName = winnerName,
		tie = tie,
		players = summary,
	})
	bannerAll(tie and "SERI!" or `{winnerName} MENANG!`, "Match selesai", 4, tie and Config.COLORS.Muted or Config.COLORS.Accent)

	for _, player in matchPlayers do
		local record = records[player]
		local won = (not tie) and player == winner
		if botMatch then
			-- Melawan bot: menang hanya bila skor pemain > skor bot.
			won = (score[player] or 0) > botScore
		end
		local loadout = Loadout.get(player)
		local profile = ProfileStore.addMatch(
			player,
			won,
			record and record.kills or 0,
			record and record.deaths or 0,
			loadout and loadout.cash or 0
		)
		if profile then
			local reward = won and Config.RANK.WinBonus or Config.RANK.BasePoints
			notify(player, won and "success" or "info", `Rating +{reward} · Total {profile.rating}`)
		end
		ProfileStore.save(player)
	end
	broadcastLeaderboard()

	local snapshotPlayers = table.clone(matchPlayers)
	task.delay(7, function()
		for _, player in snapshotPlayers do
			if player.Parent then
				records[player] = nil
				score[player] = nil
				Loadout.remove(player)
				CombatService.removePlayer(player)
				spectators[player] = true
				player:LoadCharacter()
			end
		end
		-- Pemain yang sudah keluar sudah disimpan di handlePlayerRemoving.

		BotService.cleanup()
		botMatch = false
		botScore = 0
		matchPlayers = {}
		isRunning = false
		isFinalizing = false
		if machine then
			machine:resetToLobby()
		end
		Net.event("DuelLeft"):FireAllClients(nil)
		broadcastState()
		checkAutoStart()
	end)
end

-- ============================================================
-- KILL / KELUAR
-- ============================================================

function DuelService.handleKill(killer: Player, victim: Player, weaponId: string)
	if not machine or machine.state ~= "Active" or botMatch then
		return
	end
	local killerRecord = records[killer]
	local victimRecord = records[victim]
	if killerRecord then
		killerRecord.kills += 1
	end
	if victimRecord then
		victimRecord.deaths += 1
		victimRecord.streak = 0
	end
	local loadout = Loadout.get(killer)
	if loadout then
		Loadout.addCash(loadout, Config.ECONOMY.KillReward)
		Net.event("LoadoutChanged"):FireClient(killer, Loadout.toClient(loadout), { type = "reward" })
	end
	local character = victim.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Effects.killBurst(root.Position, Config.COLORS.Danger)
	end
	machine:finishRound(tostring(killer.UserId), `Dikalahkan {Util.getDisplayName(killer)}`)
end

-- Dipanggil BotService saat bot mati.
function DuelService.handleBotDeath()
	if not machine or machine.state ~= "Active" then
		return
	end
	local player = matchPlayers[1]
	if not player then
		return
	end
	local record = records[player]
	if record then
		record.kills += 1
	end
	local loadout = Loadout.get(player)
	if loadout then
		Loadout.addCash(loadout, Config.ECONOMY.KillReward)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reward",
			amount = Config.ECONOMY.KillReward,
		})
	end
	machine:finishRound(tostring(player.UserId), `{Config.BOT.Name} hancur`)
end

-- Dipanggil BotService saat pemain mati oleh bot.
function DuelService.handleBotKillPlayer()
	if not machine or machine.state ~= "Active" then
		return
	end
	machine:finishRound("0", "Kamu dikalahkan SPARBOT")
end

-- Busur kecil: bot menerima damage dari reportHit pemain (lihat CombatService).
function DuelService.onBotDamaged(amount: number, partName: string)
	local player = matchPlayers[1]
	if player then
		local record = records[player]
		if record then
			record.damageDealt += amount
		end
		Net.event("HitConfirm"):FireClient(player, {
			kind = (BotService.isAlive() and "normal") or "kill",
			damage = amount,
			headshot = partName == "Head",
		})
	end
	BotService.applyDamage(amount)
end

function DuelService.recordDamage(player: Player, amount: number)
	local record = records[player]
	if record then
		record.damageDealt += amount
	end
end

-- Panggil sebelum records dihapus (mis. pemain keluar) agar statistik
-- (kill/death) tetap tercatat di profil.
function DuelService.getRecordSnapshot(player: Player)
	local record = records[player]
	if not record then
		return nil
	end
	return {
		kills = record.kills,
		deaths = record.deaths,
		damageDealt = record.damageDealt,
	}
end

local function handlePlayerRemoving(player: Player)
	if botMatch and records[player] and machine then
		records[player] = nil
		spectators[player] = nil
		ProfileStore.release(player)
		BotService.cleanup()
		task.delay(0.2, function()
			if machine then
				machine:finishMatch(nil)
			end
		end)
		return
	end
	local wasDuelist = records[player] ~= nil
	local snapshot = DuelService.getRecordSnapshot(player)
	local loadout = Loadout.get(player)
	local cash = loadout and loadout.cash or 0

	-- Simpan statistik ronde yang sudah berjalan meski match belum selesai.
	if wasDuelist and snapshot then
		ProfileStore.addMatch(player, false, snapshot.kills, snapshot.deaths, cash)
	end
	spectators[player] = nil
	ProfileStore.release(player)
	if not wasDuelist or not machine then
		return
	end
	local opponent = DuelService.getOpponent(player)
	if opponent then
		if Config.DUEL.KillOnDisconnect and (machine.state == "Active" or machine.state == "Starting") then
			machine:finishRound(tostring(opponent.UserId), "Lawan keluar")
		end
		task.delay(0.2, function()
			if isRunning and #matchPlayers <= 1 then
				machine:finishMatch(tostring(opponent.UserId))
				finalizeMatch()
			end
		end)
	else
		task.delay(0.2, function()
			if isRunning then
				machine:finishMatch(nil)
			end
		end)
	end
end

-- ============================================================
-- REMOTE HANDLERS
-- ============================================================

local function bindRemoteHandlers()
	-- Token bucket per pemain per remote (proteksi spam).
	local limiters = {
		selectWeapon = RateLimiter.new(0.15, 6),
		buyUtility = RateLimiter.new(0.15, 6),
		reload = RateLimiter.new(0.08, 6),
		fire = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst),
		hit = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst),
		pass = RateLimiter.new(0.5, 2),
		ready = RateLimiter.new(0.5, 2),
	}

	local function guard(player: Player): boolean
		if not isRunning or not records[player] then
			return false
		end
		return true
	end

	Net.function_("RequestMatchSetup").OnServerInvoke = function(player)
		local profile = ProfileStore.get(player)
		if not profile then
			return nil
		end
		local loadout = Loadout.get(player)
		return {
			profile = ProfileStore.publicView(profile),
			weapons = (function()
				local list = {}
				for _, def in Config.WEAPONS do
					table.insert(list, {
						Id = def.Id,
						Name = def.Name,
						Category = def.Category,
						Price = def.Price,
						Description = def.Description,
						Stats = def.Stats,
						Colors = { Main = def.Colors.Main, Accent = def.Colors.Accent },
						MagSize = def.MagSize,
						ReloadTime = def.ReloadTime,
					})
				end
				return list
			end)(),
			utilities = Config.UTILITIES,
			loadout = loadout and Loadout.toClient(loadout) or nil,
			matchActive = isRunning,
			isDuelist = records[player] ~= nil,
		}
	end

	Net.event("SelectWeapon").OnServerEvent:Connect(function(player, weaponId)
		if not guard(player) or typeof(weaponId) ~= "string" then
			return
		end
		if not limiters.selectWeapon:consume(player) then
			return
		end
		if machine and machine.state ~= "Starting" and machine.state ~= "RoundEnd" and machine.state ~= "Lobby" then
			-- Boleh ganti senjata kapan saja, tetapi efeknya baru saat ronde berikutnya.
			notify(player, "info", "Senjata baru dipakai ronde berikutnya.")
		end
		local ok, message = Loadout.trySelectWeapon(player, weaponId)
		local loadout = Loadout.get(player)
		if not loadout then
			return
		end
		if not ok then
			notify(player, "danger", message)
			return
		end
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), { type = "select", weaponId = weaponId })
		if message ~= "already" then
			notify(player, "success", `{Config.getWeapon(weaponId) and (Config.getWeapon(weaponId) :: any).Name or weaponId} siap dipakai.`)
		end
	end)

	Net.event("BuyUtility").OnServerEvent:Connect(function(player, utilityId)
		if not guard(player) or typeof(utilityId) ~= "string" then
			return
		end
		if not limiters.buyUtility:consume(player) then
			return
		end
		local ok, message, level = Loadout.tryBuyUtility(player, utilityId)
		local loadout = Loadout.get(player)
		if not loadout then
			return
		end
		if not ok then
			notify(player, "danger", message)
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local newMax = Loadout.getMaxHealth(loadout)
			local delta = newMax - humanoid.MaxHealth
			humanoid.MaxHealth = newMax
			humanoid.Health = math.min(humanoid.Health + math.max(0, delta), newMax)
		end
		applyMovement(player)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "utility",
			utilityId = utilityId,
			level = level,
		})
		notify(player, "success", "Upgrade terpasang. Ronde ini berlaku.")
	end)

	Net.event("ReloadWeapon").OnServerEvent:Connect(function(player)
		if not guard(player) or not limiters.reload:consume(player) then
			return
		end
		CombatService.reload(player)
	end)

	Net.event("FireShot").OnServerEvent:Connect(function(player, aim)
		if not guard(player) or not limiters.fire:consume(player) then
			return
		end
		CombatService.fire(player, aim)
	end)

	Net.event("ReportHit").OnServerEvent:Connect(function(player, targetPart, hitPos, normal)
		if not guard(player) or not limiters.hit:consume(player) then
			return
		end
		CombatService.reportHit(player, targetPart, hitPos, normal)
	end)

	Net.event("PassRound").OnServerEvent:Connect(function(player)
		if not guard(player) or not machine or machine.state ~= "Active" then
			return
		end
		if not limiters.pass:consume(player) then
			return
		end
		local opponent = DuelService.getOpponent(player)
		if not opponent then
			return
		end
		local record = records[player]
		if record then
			record.streak = 0
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0
		end
		notify(opponent, "success", "Lawan menyerah. Ronde jadi milikmu!")
		machine:finishRound(tostring(opponent.UserId), "Lawan menyerah")
	end)

	Net.event("RequestReady").OnServerEvent:Connect(function(player)
		if not limiters.ready:consume(player) then
			return
		end
		if not player:GetAttribute("DuelOptOut") and machine and machine.state == "Lobby" then
			notify(player, "info", "Kamu siap. Menunggu lawan...")
			checkAutoStart()
		end
	end)
	Net.event("ReportState").OnServerEvent:Connect(function(player)
		DuelService.requestState(player)
	end)

	-- Sprint: server memperbesar WalkSpeed (client hanya mengabarkan niat).
	Net.event("SetSprinting").OnServerEvent:Connect(function(player, sprinting)
		if not records[player] or typeof(sprinting) ~= "boolean" then
			return
		end
		if not machine or machine.state ~= "Active" then
			return -- jangan ubah kecepatan saat beku / jeda
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local base = computeWalkSpeed(player)
		humanoid.WalkSpeed = sprinting and base * Config.MOVEMENT.SprintMultiplier or base
	end)
end

-- ============================================================
-- API PUBLIK
-- ============================================================

function DuelService.isCombatActive(): boolean
	return machine ~= nil and machine:isCombatActive()
end

function DuelService.getBotModel(): Model?
	return BotService.getModel()
end

function DuelService.getOpponent(player: Player): Player?
	for _, other in matchPlayers do
		if other ~= player then
			return other
		end
	end
	return nil
end

function DuelService.getMatchPlayers(): { Player }
	return table.clone(matchPlayers)
end

function DuelService.isDuelist(player: Player): boolean
	return records[player] ~= nil
end

function DuelService.requestState(player: Player)
	if machine then
		local payload: any = machine:snapshot()
		Net.event("StateChanged"):FireClient(player, payload)
	end
end

function checkAutoStart()
	if isRunning or isFinalizing or not machine then
		return
	end
	if machine:isBusy() or machine.state == "MatchEnd" then
		return
	end
	local candidates: { Player } = {}
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("DuelOptOut") and ProfileStore.get(player) then
			table.insert(candidates, player)
		end
	end
	if #candidates == 1 and Config.BOT.Enabled then
		DuelService.startSoloMatch(candidates[1])
		return
	end
	if #candidates < 2 then
		return
	end
	table.sort(candidates, function(a, b)
		return a.UserId < b.UserId
	end)
	DuelService.startMatch(candidates[1], candidates[2])
end

-- Mulai match latihan melawan SPARBOT (1 pemain).
function DuelService.startSoloMatch(player: Player): boolean
	if isRunning or not machine then
		return false
	end
	isRunning = true
	botMatch = true
	botScore = 0
	matchPlayers = { player }
	score = { [player] = 0 }
	records = {}

	records[player] = {
		player = player,
		index = 1,
		kills = 0,
		deaths = 0,
		damageDealt = 0,
		streak = 0,
	}
	spectators[player] = nil
	local profile = ProfileStore.get(player)
	Loadout.create(player, Loadout.computeStartCash(profile and profile.rating or 0))
	CombatService.setupPlayer(player)
	attachCharacterSpawnControl(player)
	spawnDuelCharacter(player)
	BotService.setTarget(player)

	Net.event("DuelStarted"):FireClient(player, {
		opponentUserId = 0,
		opponentName = Config.BOT.Name,
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
		youAreFirst = true,
		botMatch = true,
	})
	Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(Loadout.get(player) :: any), { type = "matchStart" })
	Net.event("DuelStarted"):FireAllClients({
		players = {
			{ userId = player.UserId, name = player.DisplayName },
			{ userId = 0, name = Config.BOT.Name, isBot = true },
		},
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
		botMatch = true,
	})
	broadcastLeaderboard()
	Log.info(`Mode latihan: {Util.getDisplayName(player)} vs {Config.BOT.Name}`)
	machine:startMatch()
	return true
end

function DuelService.startMatch(a: Player, b: Player): boolean
	if isRunning or not machine then
		return false
	end
	isRunning = true
	botMatch = false
	botScore = 0
	matchPlayers = { a, b }
	score = { [a] = 0, [b] = 0 }
	records = {}
	for index, player in matchPlayers do
		records[player] = {
			player = player,
			index = index,
			kills = 0,
			deaths = 0,
			damageDealt = 0,
			streak = 0,
		}
		spectators[player] = nil
		local profile = ProfileStore.get(player)
		Loadout.create(player, Loadout.computeStartCash(profile and profile.rating or 0))
		CombatService.setupPlayer(player)
		attachCharacterSpawnControl(player)
		spawnDuelCharacter(player)
	end

	-- Setelah spawn: pastikan posisi ronde benar untuk ronde pertama.
	for index, player in matchPlayers do
		if player.Character then
			SpawnManager.spawnAt(player, SpawnManager.getDuelSpawn(index), true)
		end
	end

	for _, player in matchPlayers do
		local opponent = DuelService.getOpponent(player) or player
		Net.event("DuelStarted"):FireClient(player, {
			opponentUserId = opponent.UserId,
			opponentName = Util.getDisplayName(opponent),
			maxRounds = Config.MAX_ROUNDS,
			roundTime = Config.ROUND_TIME,
			youAreFirst = player == a,
		})
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(Loadout.get(player) :: any), { type = "matchStart" })
	end
	broadcastLeaderboard()

	-- Penonton (pemain lain) diberi tahu agar HUD berubah ke mode tonton.
	Net.event("DuelStarted"):FireAllClients({
		players = {
			{ userId = a.UserId, name = a.DisplayName },
			{ userId = b.UserId, name = b.DisplayName },
		},
		maxRounds = Config.MAX_ROUNDS,
		roundTime = Config.ROUND_TIME,
	})

	machine:startMatch()
	return true
end

-- ============================================================
-- SETUP
-- ============================================================

function DuelService.setup()
	Net.resetServer()
	CombatService.resetState()
	machine = RoundMachine.new({
		startingDuration = Config.FREEZE_TIME,
		activeDuration = Config.ROUND_TIME,
		roundEndDuration = Config.END_DELAY,
		maxRounds = Config.MAX_ROUNDS,
	}, {
		onRoundStart = function(round: number)
			task.spawn(beginRound, round)
		end,
		onRoundEnd = function(round: number, winner: string?, reason: string)
			task.spawn(onRoundEnd, round, winner, reason)
		end,
		onMatchEnd = function()
			task.spawn(finalizeMatch)
		end,
	})

	ProfileStore.init()
	ProfileStore.startAutoSave()
	MapBuilder.build()
	SpawnManager.setLobbySpawn(MapBuilder.getLobbySpawn())
	SpawnManager.setupGlobalSpawn()
	CombatService.bind(DuelService)
	BotService.bind(DuelService)
	if Config.BOT.Enabled then
		BotService.setup()
	end
	bindRemoteHandlers()

	-- Timer ronde + deteksi transisi state untuk unlock pemain.
	RunService.Heartbeat:Connect(function(dt: number)
		local previousState = machine.state
		machine:update(dt)
		if previousState ~= machine.state then
			if machine.state == "Active" then
				releasePlayersForCombat()
			end
			broadcastState()
		end
	end)

	-- Timer ringan yang juga aman dari spam: hanya update bila nilai berubah.
	task.spawn(function()
		while true do
			task.wait(1)
			if machine.state ~= "Lobby" and not sendingSnapshot then
				sendingSnapshot = true
				broadcastState()
				sendingSnapshot = false
			end
		end
	end)

	-- Koreksi kecepatan (anti-speedhack ringan) khusus pemain yang bertanding.
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in matchPlayers do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and records[player] and machine.state == "Active" then
					local limit = computeWalkSpeed(player) * Config.MOVEMENT.SprintMultiplier * Config.MOVEMENT.MaxSpeedSlack
					if humanoid.WalkSpeed > limit then
						humanoid.WalkSpeed = computeWalkSpeed(player)
					end
				end
			end
		end
	end)

	-- Watchdog: pemain yang jatuh ke void dikembalikan ke tempat semestinya.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y < -50 then
					SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
					notify(player, "info", "Kamu terjatuh — dikembalikan ke lobby.")
				end
			end
		end
	end)

	-- Regen HP opsional (Config.DUEL.HealthRegen per detik).
	if Config.DUEL.HealthRegen > 0 then
		task.spawn(function()
			while true do
				task.wait(1)
				if machine.state == "Active" then
					for _, player in matchPlayers do
						local character = player.Character
						local humanoid = character and character:FindFirstChildOfClass("Humanoid")
						if humanoid and humanoid.Health > 0 then
							humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + Config.DUEL.HealthRegen)
						end
					end
				end
			end
		end)
	end

	-- Sinkronisasi periodik ringan (untuk timer & late joiners).
	task.spawn(function()
		while true do
			task.wait(2)
			if machine.state ~= "Lobby" then
				broadcastState()
			end
		end
	end)

	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	Players.PlayerAdded:Connect(function(player)
		spectators[player] = true
		ProfileStore.load(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.1)
			-- Duelist ditangani attachCharacterSpawnControl, jangan diganggu.
			if records[player] or player:GetAttribute("DuelPointSpawnBound") then
				return
			end
			SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
		end)
		task.spawn(function()
			waitForCharacter(player, 8)
			task.wait(0.6)
			if not records[player] and player.Character then
				SpawnManager.spawnAt(player, SpawnManager.getLobbySpawn(), false)
			end
			broadcastLeaderboard()
			broadcastState()
			notify(player, "info", `Selamat datang di {Config.GAME_NAME}! Menunggu lawan...`)
			checkAutoStart()
		end)
	end)

	-- Pemain yang sudah ada sebelum skrip jalan (mis. Studio play test).
	for _, player in Players:GetPlayers() do
		spectators[player] = true
		ProfileStore.load(player)
	end

	task.spawn(function()
		while true do
			task.wait(1.5)
			checkAutoStart()
		end
	end)

	Log.info(`Sistem siap. {Config.GAME_NAME} v1.0 · {#Config.WEAPONS} senjata`)
end

return DuelService
