--!strict
--[[
	DuelPoint :: WeaponPhysics
	Perhitungan statistik senjata yang dipakai bersama oleh server & client:
	damage falloff, hit-group, dan validasi tembakan. Dengan begini angka
	damage di HUD dan damage sungguhan tidak mungkin berbeda.
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)

local WeaponPhysics = {}

-- Kelipatan damage per bagian tubuh.
WeaponPhysics.HIT_GROUPS = {
	Head = 1.85, -- headshot
	Torso = 1.0,
	UpperTorso = 1.0,
	LowerTorso = 1.0,
	HumanoidRootPart = 1.0,
	LeftArm = 0.85,
	RightArm = 0.85,
	LeftLeg = 0.8,
	RightLeg = 0.8,
	LeftUpperArm = 0.85,
	RightUpperArm = 0.85,
	LeftLowerArm = 0.85,
	RightLowerArm = 0.85,
	LeftHand = 0.85,
	RightHand = 0.85,
	LeftFoot = 0.8,
	RightFoot = 0.8,
	LeftUpperLeg = 0.8,
	RightUpperLeg = 0.8,
	LeftLowerLeg = 0.8,
	RightLowerLeg = 0.8,
}

function WeaponPhysics.getHitMultiplier(partName: string): number
	return WeaponPhysics.HIT_GROUPS[partName] or 1.0
end

function WeaponPhysics.isHeadshot(partName: string): boolean
	return partName == "Head"
end

-- Damage setelah falloff jarak.
-- `distance` dalam stud, `range` jarak maksimum senjata.
function WeaponPhysics.computeDamage(def: Config.WeaponDef, distance: number): number
	local falloffStart = def.FalloffStart
	if distance <= falloffStart then
		return def.Damage
	end
	if distance >= def.Range then
		return def.Damage * def.FalloffMin
	end
	local alpha = (distance - falloffStart) / math.max(1e-3, def.Range - falloffStart)
	local factor = 1 + (def.FalloffMin - 1) * alpha
	return def.Damage * factor
end

-- Damage akhir untuk satu hit, dibulatkan ke integer agar HUD stabil.
function WeaponPhysics.computeHitDamage(def: Config.WeaponDef, distance: number, partName: string): (number, boolean)
	local base = WeaponPhysics.computeDamage(def, distance)
	local multiplier = WeaponPhysics.getHitMultiplier(partName)
	local damage = math.max(1, math.floor(base * multiplier + 0.5))
	return damage, WeaponPhysics.isHeadshot(partName)
end

-- Validasi hit dari client. Server tetap otoritatif: klien hanya boleh
-- melaporkan "aku mengenai part X pada waktu Y", bukan damage.
-- Mengembalikan (valid, alasan).
function WeaponPhysics.validateHit(
	def: Config.WeaponDef,
	shooterPosition: Vector3,
	shooterLook: Vector3,
	hitPosition: Vector3
): (boolean, string)
	local distance = (hitPosition - shooterPosition).Magnitude
	if distance > Config.NET.MaxHitDistance then
		return false, "terlalu jauh"
	end
	if distance > def.Range + Config.NET.HitValidationSlack then
		return false, "di luar jangkauan"
	end
	-- Toleransi sudut: tembakan harus mengarah ke titik hit.
	local toHit = (hitPosition - shooterPosition)
	if toHit.Magnitude > 4 then
		local dot = shooterLook:Dot(toHit.Unit)
		-- Cos dari 55 derajat, toleran terhadap lead/flick cepat.
		if dot < 0.57 then
			return false, "tidak searah pandangan"
		end
	end
	return true, "ok"
end

-- Cari tahu jarak efektif + arah untuk raycast tembakan.
-- Hitung spacing peluru shotgun dalam bentuk titik pada target plane
-- (dipakai untuk efek visual & server spread logika).
function WeaponPhysics.sampleShotgunPattern(def: Config.WeaponDef, random: Random?): { Vector3 }
	local pellets = def.Pellets or 1
	local spread = def.PelletSpread or 0
	local rng = random or Random.new()
	local points = {}
	for i = 1, pellets do
		local angle = rng:NextNumber(0, math.pi * 2)
		-- distribusi cincin supaya konsisten terlihat seperti pattern
		local radius = (i / pellets) * spread
		points[i] = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, 0)
	end
	return points
end

-- Konversi WeaponDef ke format yang aman dikirim ke client (tanpa fungsi).
function WeaponPhysics.toClient(def: Config.WeaponDef)
	return {
		Id = def.Id,
		Name = def.Name,
		Category = def.Category,
		Price = def.Price,
		Damage = def.Damage,
		FireRate = def.FireRate,
		Automatic = def.Automatic,
		Range = def.Range,
		FalloffStart = def.FalloffStart,
		FalloffMin = def.FalloffMin,
		Spread = def.Spread,
		SpreadAim = def.SpreadAim,
		AimTime = def.AimTime,
		AimZoom = def.AimZoom,
		ReloadTime = def.ReloadTime,
		MagSize = def.MagSize,
		Kickback = def.Kickback,
		Pellets = def.Pellets,
		PelletSpread = def.PelletSpread,
		Stats = Util.shallowCopy(def.Stats),
		Colors = { Main = def.Colors.Main, Accent = def.Colors.Accent },
		Description = def.Description,
		Speed = def.Speed,
	}
end

return WeaponPhysics
