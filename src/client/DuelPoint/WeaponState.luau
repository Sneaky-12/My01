--!strict
--[[
	DuelPoint :: WeaponState (client)
	Sumber kebenaran untuk senjata yang sedang dipegang di sisi client.
	Server tetap otoritatif untuk amunisi & damage; modul ini hanya
	menyimpan salinan agar HUD & viewmodel tidak perlu menanyakan
	server setiap frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)

local WeaponState = {}

export type LoadoutSnapshot = {
	cash: number,
	weaponId: string,
	weaponName: string,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
	stats: { [string]: number },
}

local current: { [string]: any } = {
	loadout = nil :: LoadoutSnapshot?,
	ammo = 0,
	magSize = 0,
	automatic = false,
	weaponDef = nil,
}

local listeners: { (() -> ()) } = {}

local function fireChanged()
	for _, listener in listeners do
		task.spawn(listener)
	end
end

function WeaponState.onChanged(callback: () -> ())
	table.insert(listeners, callback)
end

function WeaponState.setLoadout(snapshot: LoadoutSnapshot)
	current.loadout = snapshot
	local def = Config.getWeapon(snapshot.weaponId)
	current.weaponDef = def
	if not def then
		return
	end
	current.automatic = def.Automatic
	local magSize = snapshot.stats and snapshot.stats.magSize or def.MagSize
	current.magSize = math.floor(magSize + 0.5)
	if current.ammo > current.magSize or current.ammo <= 0 then
		current.ammo = current.magSize
	end
	fireChanged()
end

function WeaponState.setAmmo(ammo: number, magSize: number?)
	current.ammo = math.max(0, math.floor(ammo))
	if magSize then
		current.magSize = math.floor(magSize)
	end
	fireChanged()
end

function WeaponState.consumeAmmo(): boolean
	if current.ammo <= 0 then
		return false
	end
	current.ammo -= 1
	fireChanged()
	return true
end

function WeaponState.getAmmo(): number
	return current.ammo
end

function WeaponState.getMagSize(): number
	return current.magSize
end

function WeaponState.getLoadout(): LoadoutSnapshot?
	return current.loadout
end

function WeaponState.getWeaponDef(): Config.WeaponDef?
	return current.weaponDef
end

function WeaponState.isAutomatic(): boolean
	return current.automatic == true
end

function WeaponState.getCash(): number
	local loadout = current.loadout
	return loadout and loadout.cash or 0
end

function WeaponState.getOwned(): { [string]: boolean }
	local loadout = current.loadout
	return loadout and loadout.owned or { pistol = true }
end

function WeaponState.getUtilityLevels(): { [string]: number }
	local loadout = current.loadout
	return loadout and loadout.utilityLevels or {}
end

function WeaponState.reset()
	current.loadout = nil
	current.weaponDef = nil
	current.ammo = 0
	current.magSize = 0
	fireChanged()
end

return WeaponState
