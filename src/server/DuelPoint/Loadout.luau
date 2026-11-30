--!strict
--[[
	DuelPoint :: Loadout (server)
	Mengelola uang, senjata aktif, senjata yang dimiliki, dan upgrade
	utilitas untuk setiap pemain dalam satu match.

	Semua perubahan loadout dilakukan di server lewat sini; client hanya
	mengirim niat ("pilih smg", "beli armor") melalui remote.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)
local ProfileStore = require(script.Parent.ProfileStore)

export type Loadout = {
	cash: number,
	weaponId: string,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
}

local Loadout = {}

local byPlayer: { [Player]: Loadout } = {}

-- Cash awal: gabungan uang dasar + bonus dari rating (maks 2x).
function Loadout.computeStartCash(rating: number): number
	local bonus = math.min(Config.ECONOMY.StartCash, rating * 2)
	return Config.ECONOMY.StartCash + bonus
end

local function freshLoadout(startCash: number?): Loadout
	local loadout: Loadout = {
		cash = startCash or Config.ECONOMY.StartCash,
		weaponId = "pistol",
		owned = { pistol = true },
		utilityLevels = { armor = 0, ammo = 0, stim = 0, boots = 0 },
	}
	return loadout
end

function Loadout.get(player: Player): Loadout?
	return byPlayer[player]
end

function Loadout.create(player: Player, startCash: number?): Loadout
	local loadout = freshLoadout(startCash)
	byPlayer[player] = loadout
	return loadout
end

function Loadout.remove(player: Player)
	byPlayer[player] = nil
end

function Loadout.reset(loadout: Loadout, startCash: number?)
	loadout.cash = startCash or Config.ECONOMY.StartCash
	loadout.weaponId = "pistol"
	loadout.owned = { pistol = true }
	loadout.utilityLevels = { armor = 0, ammo = 0, stim = 0, boots = 0 }
end

-- ============================================================
-- KEUANGAN
-- ============================================================

function Loadout.addCash(loadout: Loadout, amount: number): number
	loadout.cash = Config.clampCash(loadout.cash + amount)
	Loadout.syncProfile(loadout)
	return loadout.cash
end

function Loadout.canAfford(loadout: Loadout, price: number): boolean
	return loadout.cash >= price
end

-- ============================================================
-- SENJATA
-- ============================================================

function Loadout.trySelectWeapon(player: Player, weaponId: string): (boolean, string)
	local loadout = byPlayer[player]
	if not loadout then
		return false, "Belum ada match."
	end
	local def = Config.getWeapon(weaponId)
	if not def then
		return false, "Senjata tidak dikenal."
	end
	if not loadout.owned[weaponId] then
		-- Beli sekaligus bila uangnya cukup.
		if not Loadout.canAfford(loadout, def.Price) then
			return false, "Uang tidak cukup."
		end
		loadout.cash -= def.Price
		loadout.owned[weaponId] = true
	end
	if loadout.weaponId == weaponId then
		return true, "already"
	end
	loadout.weaponId = weaponId
	Loadout.syncProfile(loadout)
	return true, "ok"
end

function Loadout.getWeaponDef(loadout: Loadout): Config.WeaponDef
	return Config.getWeapon(loadout.weaponId) or Config.getWeapon("pistol") :: Config.WeaponDef
end

-- ============================================================
-- UTILITAS
-- ============================================================

function Loadout.tryBuyUtility(player: Player, utilityId: string): (boolean, string, number)
	local loadout = byPlayer[player]
	if not loadout then
		return false, "Belum ada match.", 0
	end
	local price = Config.UTIL_PRICES[utilityId]
	local maxLevel = Config.UTIL_MAX_LEVEL[utilityId]
	if not price or not maxLevel then
		return false, "Upgrade tidak dikenal.", 0
	end
	local level = loadout.utilityLevels[utilityId] or 0
	if level >= maxLevel then
		return false, "Sudah level maksimum.", level
	end
	local cost = math.floor(price * (1 + level * 0.75))
	if not Loadout.canAfford(loadout, cost) then
		return false, "Uang tidak cukup.", level
	end
	loadout.cash -= cost
	loadout.utilityLevels[utilityId] = level + 1
	Loadout.syncProfile(loadout)
	return true, "ok", level + 1
end

-- ============================================================
-- EFEK UTILITAS
-- ============================================================

function Loadout.getMaxHealth(loadout: Loadout): number
	local level = loadout.utilityLevels.armor or 0
	return Config.DUEL.MaxHealth + level * 35
end

function Loadout.getMagMultiplier(loadout: Loadout): number
	local level = loadout.utilityLevels.ammo or 0
	return 1 + level * 0.5
end

function Loadout.getSpeedMultiplier(loadout: Loadout): number
	local stim = loadout.utilityLevels.stim or 0
	local boots = loadout.utilityLevels.boots or 0
	return 1 + stim * 0.12 + boots * 0.05
end

function Loadout.getJumpMultiplier(loadout: Loadout): number
	local boots = loadout.utilityLevels.boots or 0
	return 1 + boots * 0.12
end

-- ============================================================
-- PROFIL & SINKRONISASI
-- ============================================================

function Loadout.syncProfile(loadout: Loadout)
	-- bestCash disimpan di profil; kita temukan pemilik loadout ini.
	for player, entry in byPlayer do
		if entry == loadout then
			local profile = ProfileStore.get(player)
			if profile and loadout.cash > profile.bestCash then
				profile.bestCash = loadout.cash
				ProfileStore.markDirty(player)
			end
			break
		end
	end
end

function Loadout.getOwner(loadout: Loadout): Player?
	for player, entry in byPlayer do
		if entry == loadout then
			return player
		end
	end
	return nil
end

function Loadout.toClient(loadout: Loadout)
	local def = Loadout.getWeaponDef(loadout)
	return {
		cash = loadout.cash,
		weaponId = loadout.weaponId,
		weaponName = def.Name,
		owned = table.clone(loadout.owned),
		utilityLevels = table.clone(loadout.utilityLevels),
		stats = {
			maxHealth = Loadout.getMaxHealth(loadout),
			magMultiplier = Loadout.getMagMultiplier(loadout),
			speedMultiplier = Loadout.getSpeedMultiplier(loadout),
			jumpMultiplier = Loadout.getJumpMultiplier(loadout),
			magSize = math.floor(def.MagSize * Loadout.getMagMultiplier(loadout) + 0.5),
		},
	}
end

return Loadout
