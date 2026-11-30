--!strict
--[[
	DuelPoint :: Types
	Tipe data bersama untuk payload remote. Berguna untuk autocomplete
	di Luau dan mencegah salah nama field.
]]

export type WeaponId = string

export type PlayerLoadout = {
	cash: number,
	weaponId: WeaponId,
	owned: { [string]: boolean },
	utilityLevels: { [string]: number },
}

export type RoundState = "Lobby" | "Starting" | "Active" | "Ending" | "Finished"

export type DuelState = {
	state: RoundState,
	round: number,
	maxRounds: number,
	timeLeft: number,
	freezeTime: number,
	players: { Player },
	scores: { [number]: number },
	lastWinnerUserId: number?,
	lastReason: string?,
}

export type DamageEvent = {
	amount: number,
	distance: number,
	weaponId: string,
	bodyPart: string,
	killed: boolean,
}

export type HitmarkerKind = "normal" | "headshot" | "kill"

export type NotifyKind = "info" | "success" | "danger" | "cash"

return {}
