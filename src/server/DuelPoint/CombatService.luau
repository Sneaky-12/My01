--!strict
--[[
	DuelPoint :: CombatService (server)
	Server otoritatif untuk semua damage.

	Alur:
	1. Client menembak -> mengirim FireShot (untuk audio/efek ke lawan)
	2. Client melakukan raycast lokal untuk umpan balik instan
	3. Client mengirim ReportHit berisi part target + posisi hit
	4. Server memvalidasi jarak, arah pandangan, amunisi, dan rate of fire
	   sebelum mengurangi HP lawan.

	Tidak ada damage yang diterapkan tanpa validasi.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)
local Net = require(ReplicatedStorage.DuelPoint.Net)
local WeaponPhysics = require(ReplicatedStorage.DuelPoint.WeaponPhysics)
local Log = require(ReplicatedStorage.DuelPoint.Log)

local Loadout = require(script.Parent.Loadout)
local ProfileStore = require(script.Parent.ProfileStore)

local CombatService = {}

local activeDuel: any = nil -- set oleh DuelService melalui bind()

-- state per player
type ShooterState = {
	lastShotAt: number,
	lastShotId: number,
	ammo: number,
	reloading: boolean,
	reloadToken: number,
	lastHitAt: { [string]: number },

	-- Amunisi dihitung saat pemain MENEMBAK (FireShot) lalu hit divalidasi
	-- terhadap "tembakan sah" terakhir. Ini membuat client dan server
	-- tidak bisa berbeda hitungan hanya karena urutan remote.
}

local state: { [Player]: ShooterState } = {}

local function now(): number
	return os.clock()
end

local function getState(player: Player): ShooterState
	local s = state[player]
	if not s then
		s = {
			lastShotAt = 0,
			lastShotId = 0,
			ammo = 0,
			reloading = false,
			reloadToken = 0,
			lastHitAt = {},
		}
		state[player] = s
	end
	return s
end

-- ============================================================
-- SETUP
-- ============================================================

function CombatService.bind(duelService: any)
	activeDuel = duelService
end

function CombatService.setupPlayer(player: Player)
	local s = getState(player)
	s.ammo = CombatService.getMagSize(player)
	s.reloading = false
	s.lastShotAt = 0
	s.lastHitAt = {}
end

function CombatService.removePlayer(player: Player)
	state[player] = nil
end

function CombatService.resetState()
	table.clear(state)
end

function CombatService.getMagSize(player: Player): number
	local loadout = Loadout.get(player)
	if not loadout then
		return 12
	end
	local def = Loadout.getWeaponDef(loadout)
	return math.floor(def.MagSize * Loadout.getMagMultiplier(loadout) + 0.5)
end

function CombatService.getAmmo(player: Player): number
	return getState(player).ammo
end

function CombatService.refillAmmo(player: Player)
	local s = getState(player)
	s.ammo = CombatService.getMagSize(player)
	s.reloading = false
	s.reloadToken += 1
end

-- ============================================================
-- RELOAD
-- ============================================================

function CombatService.reload(player: Player)
	local loadout = Loadout.get(player)
	if not loadout then
		return
	end
	local s = getState(player)
	if s.reloading or not activeDuel or not activeDuel.isCombatActive() then
		return
	end
	local magSize = CombatService.getMagSize(player)
	if s.ammo >= magSize then
		return
	end
	local def = Loadout.getWeaponDef(loadout)
	s.reloading = true
	s.reloadToken += 1
	local token = s.reloadToken
	task.delay(def.ReloadTime, function()
		if not player.Parent then
			return
		end
		local current = getState(player)
		if current.reloadToken ~= token or not current.reloading then
			return
		end
		current.reloading = false
		current.ammo = CombatService.getMagSize(player)
		Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
			type = "reload",
			ammo = current.ammo,
			magSize = CombatService.getMagSize(player),
		})
	end)
end

-- ============================================================
-- FIRE (untuk efek, bukan damage)
-- ============================================================

function CombatService.fire(player: Player, aimDirection: unknown)
	local loadout = Loadout.get(player)
	if not loadout or not activeDuel or not activeDuel.isCombatActive() then
		return
	end
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt < 1 / 40 then
		return -- proteksi spam
	end
	s.lastShotAt = t
	if s.reloading then
		return
	end
	if s.ammo <= 0 then
		CombatService.reload(player)
		return
	end
	s.ammo -= 1
	s.lastShotId += 1

	local def = Loadout.getWeaponDef(loadout)
	local opponent = activeDuel.getOpponent(player)
	local pellets = def.Pellets or 1

	-- Broadcast tembakan ke lawan: mereka melihat & mendengar tembakan.
	if opponent then
		Net.event("ShotFired"):FireClient(opponent, {
			userId = player.UserId,
			weaponId = def.Id,
			ammo = s.ammo,
			pellets = pellets,
		})
	end

	-- Konfirmasi ke penembak (HUD amunisi resmi).
	Net.event("LoadoutChanged"):FireClient(player, Loadout.toClient(loadout), {
		type = "ammo",
		ammo = s.ammo,
		magSize = CombatService.getMagSize(player),
		automatic = def.Automatic,
	})

	if s.ammo == 0 then
		CombatService.reload(player)
	end
end

-- ============================================================
-- HIT REPORT + DAMAGE
-- ============================================================

function CombatService.reportHit(player: Player, targetPart: Instance?, hitPosition: Vector3?, normal: Vector3?)
	if not activeDuel or not activeDuel.isCombatActive() then
		return
	end

	-- Mode latihan: target adalah model bot.
	local botModel = activeDuel.getBotModel and activeDuel.getBotModel()
	if botModel and targetPart and targetPart:IsDescendantOf(botModel) then
		CombatService.reportBotHit(player, targetPart, hitPosition)
		return
	end

	local target = activeDuel.getOpponent(player)
	if not target or not targetPart then
		return
	end
	local targetCharacter = target.Character
	if not targetCharacter then
		return
	end
	local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if not targetPart:IsDescendantOf(targetCharacter) or not targetPart:IsA("BasePart") then
		return
	end

	local loadout = Loadout.get(player)
	if not loadout then
		return
	end
	local myCharacter = player.Character
	local myHumanoid = myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not myRoot or not myHumanoid or myHumanoid.Health <= 0 then
		return
	end

	local def = Loadout.getWeaponDef(loadout)
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt > 1 / math.max(1, def.FireRate) + 0.35 then
		-- Hit datang tanpa tembakan yang sah baru-baru ini.
		return
	end

	local origin = myRoot.Position
	local look = (myCharacter :: Model):GetPivot().LookVector
	local hitPos = hitPosition or (targetPart :: BasePart).Position

	local valid, reason = WeaponPhysics.validateHit(def, origin, look, hitPos)
	if not valid then
		if Config.HUD.ShowDebug then
			Log.warn(`Hit ditolak dari {player.Name}: {reason}`)
		end
		return
	end

	-- Anti double-hit: peluru yang sama boleh mengenai part yang sama
	-- maksimal sekali. Pellet shotgun yang mengenai part berbeda tetap sah.
	local partKey = targetPart.Name
	local lastHit = s.lastHitAt[partKey] or 0
	local window = if (def.Pellets or 1) > 1 then 0.02 else 0.06
	if t - lastHit < window then
		return
	end
	s.lastHitAt[partKey] = t

	local distance = (hitPos - origin).Magnitude
	local damage, headshot = WeaponPhysics.computeHitDamage(def, distance, targetPart.Name)

	humanoid:TakeDamage(damage)
	local killed = humanoid.Health <= 0

	Net.event("DamageFeedback"):FireClient(target, {
		amount = damage,
		distance = distance,
		weaponId = def.Id,
		bodyPart = targetPart.Name,
		killed = killed,
		headshot = headshot,
		shooterName = player.DisplayName,
		fromPosition = origin,
	})
	Net.event("HitConfirm"):FireClient(player, {
		kind = killed and "kill" or (headshot and "headshot" or "normal"),
		damage = damage,
		position = hitPos,
	})

	if killed then
		activeDuel.handleKill(player, target, def.Id)
	end
end

-- Validasi hit terhadap bot (tetap server-authoritative).
function CombatService.reportBotHit(player: Player, targetPart: Instance, hitPosition: Vector3?)
	local loadout = Loadout.get(player)
	local myCharacter = player.Character
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not loadout or not myRoot then
		return
	end
	local def = Loadout.getWeaponDef(loadout)
	local s = getState(player)
	local t = now()
	if t - s.lastShotAt > 1 / math.max(1, def.FireRate) + 0.35 then
		return
	end
	local botPosition = (targetPart :: BasePart).Position
	local hitPos = hitPosition or botPosition
	local origin = myRoot.Position
	local look = (myCharacter :: Model):GetPivot().LookVector

	local valid = WeaponPhysics.validateHit(def, origin, look, hitPos)
	if not valid then
		return
	end

	local partKey = targetPart.Name
	local lastHit = s.lastHitAt[partKey] or 0
	local window = if (def.Pellets or 1) > 1 then 0.02 else 0.06
	if t - lastHit < window then
		return
	end
	s.lastHitAt[partKey] = t

	local distance = (hitPos - origin).Magnitude
	local damage = WeaponPhysics.computeHitDamage(def, distance, targetPart.Name)
	if activeDuel and activeDuel.onBotDamaged then
		activeDuel.onBotDamaged(damage, targetPart.Name)
	end
end

return CombatService
