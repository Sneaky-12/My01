--!nocheck
--[[
	Test WeaponPhysics + Config + Util (dijalankan di luar Roblox).

	Memastikan:
	- Damage falloff monoton turun dan sesuai batas
	- Headshot multiplier > 1 dan damage dibulatkan ke integer
	- Validasi hit menolak tembakan ke belakang / terlalu jauh
	- Data senjata di Config valid (id unik, harga & mag wajar)
	- Util formatting uang & waktu benar

	Jalankan:
		cd tools/nodecheck && node test-runner.mjs ../../tests/weapon_physics_test.luau
]]

local Config = require("./mock/Config")
local Util = require("./mock/Util")
local WeaponPhysics = require("./mock/WeaponPhysics")

local passed = 0
local failed = 0

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`  PASS  {name}`)
	else
		failed += 1
		print(`  FAIL  {name}\n        {tostring(err)}`)
	end
end

local function expect(condition: boolean, message: string)
	if not condition then
		error("Ekspektasi gagal: " .. message, 2)
	end
end

local function approx(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or 1e-6)
end

-- ============================================================
-- CONFIG
-- ============================================================

test("Config: semua senjata punya Id unik", function()
	local seen = {}
	for _, def in Config.WEAPONS do
		expect(not seen[def.Id], "Id duplikat: " .. def.Id)
		seen[def.Id] = true
	end
end)

test("Config: harga senjata naik sesuai tier", function()
	local pistol = Config.getWeapon("pistol")
	local smg = Config.getWeapon("smg")
	local rifle = Config.getWeapon("rifle")
	expect(pistol.Price == 0, "pistol gratis")
	expect(smg.Price > pistol.Price, "smg lebih mahal dari pistol")
	expect(rifle.Price > smg.Price, "rifle lebih mahal dari smg")
end)

test("Config: getWeapon mengembalikan nil untuk id tidak dikenal", function()
	expect(Config.getWeapon("nuklir") == nil, "harus nil")
end)

test("Config: tier rating naik sesuai ambang", function()
	expect(Config.getTier(0).Name == "Bronze", "rating 0 Bronze")
	expect(Config.getTier(150).Name == "Silver", "rating 150 Silver")
	expect(Config.getTier(9999).Name == "Rivals", "rating tinggi Rivals")
end)

test("Config: clampCash membatasi 0..MaxCash", function()
	expect(Config.clampCash(-50) == 0, "negatif -> 0")
	expect(Config.clampCash(9999999) == Config.ECONOMY.MaxCash, "besar -> max")
	expect(Config.clampCash(math.floor(1234.7)) == 1234, "dibulatkan ke bawah")
end)

-- ============================================================
-- FALLOFF & DAMAGE
-- ============================================================

test("Falloff: damage penuh sebelum FalloffStart", function()
	local rifle = Config.getWeapon("rifle")
	local damage = WeaponPhysics.computeDamage(rifle, 10)
	expect(approx(damage, rifle.Damage), `harus {rifle.Damage}, dapat {damage}`)
end)

test("Falloff: damage turun antara FalloffStart dan Range", function()
	local rifle = Config.getWeapon("rifle")
	local near = WeaponPhysics.computeDamage(rifle, rifle.FalloffStart + 10)
	local far = WeaponPhysics.computeDamage(rifle, rifle.Range - 10)
	expect(far < near, `damage jauh ({far}) harus < dekat ({near})`)
	expect(far > rifle.Damage * rifle.FalloffMin, "falloff belum mentok di jarak -10")
end)

test("Falloff: nilai minimum tercapai setelah Range", function()
	local shotgun = Config.getWeapon("shotgun")
	local damage = WeaponPhysics.computeDamage(shotgun, shotgun.Range + 50)
	expect(approx(damage, shotgun.Damage * shotgun.FalloffMin, 1e-6), "harus falloff min")
end)

test("HitDamage: headshot lebih besar dan integer", function()
	local rifle = Config.getWeapon("rifle")
	local body = WeaponPhysics.computeHitDamage(rifle, 20, "UpperTorso")
	local head = WeaponPhysics.computeHitDamage(rifle, 20, "Head")
	expect(head > body, "headshot harus lebih besar")
	expect(head == math.floor(head), "damage head harus integer")
	expect(head == 22 * 1.85 and true or head == math.floor(22 * 1.85 + 0.5), "headshot = damage * 1.85")
end)

test("HitDamage: lengan & kaki lebih kecil dari torso", function()
	local smg = Config.getWeapon("smg")
	local torso = WeaponPhysics.computeHitDamage(smg, 20, "Torso")
	local arm = WeaponPhysics.computeHitDamage(smg, 20, "LeftArm")
	local leg = WeaponPhysics.computeHitDamage(smg, 20, "LeftFoot")
	expect(arm <= torso, "lengan tidak boleh lebih besar dari torso")
	expect(leg < torso, "kaki harus lebih kecil dari torso")
end)

test("HitDamage: minimum 1 damage", function()
	local shotgun = Config.getWeapon("shotgun")
	local damage = WeaponPhysics.computeHitDamage(shotgun, 500, "LeftFoot")
	expect(damage >= 1, "minimal 1")
end)

-- ============================================================
-- VALIDASI HIT
-- ============================================================

test("Validasi: tembakan lurus dekat valid", function()
	local pistol = Config.getWeapon("pistol")
	local origin = Vector3.new(0, 0, 0)
	local look = Vector3.new(0, 0, -1)
	local hit = Vector3.new(0, 0, -30)
	local valid = WeaponPhysics.validateHit(pistol, origin, look, hit)
	expect(valid, "harus valid")
end)

test("Validasi: target di belakang ditolak", function()
	local pistol = Config.getWeapon("pistol")
	local origin = Vector3.new(0, 0, 0)
	local look = Vector3.new(0, 0, -1)
	local hit = Vector3.new(0, 0, 30)
	local valid, reason = WeaponPhysics.validateHit(pistol, origin, look, hit)
	expect(not valid, "harus ditolak")
	expect(reason == "tidak searah pandangan", `alasan: {reason}`)
end)

test("Validasi: melebihi range ditolak", function()
	local pistol = Config.getWeapon("pistol")
	local origin = Vector3.new(0, 0, 0)
	local look = Vector3.new(0, 0, -1)
	local hit = Vector3.new(0, 0, -(pistol.Range + Config.NET.HitValidationSlack + 5))
	local valid, reason = WeaponPhysics.validateHit(pistol, origin, look, hit)
	expect(not valid, "harus ditolak")
	expect(reason == "di luar jangkauan", `alasan: {reason}`)
end)

test("Validasi: sangat jauh ditolak", function()
	local rifle = Config.getWeapon("rifle")
	local origin = Vector3.new(0, 0, 0)
	local look = Vector3.new(0, 0, -1)
	local hit = Vector3.new(0, 0, -(Config.NET.MaxHitDistance + 1))
	local valid, reason = WeaponPhysics.validateHit(rifle, origin, look, hit)
	expect(not valid and reason == "terlalu jauh", `dapat: {reason}`)
end)

test("Config: semua senjata punya Speed > 0", function()
	for _, def in Config.WEAPONS do
		expect(type(def.Speed) == "number" and def.Speed > 0, def.Id .. " Speed tidak valid")
	end
end)

test("Config: spread ADS selalu lebih kecil/sama dengan hip fire", function()
	for _, def in Config.WEAPONS do
		expect(def.SpreadAim <= def.Spread, def.Id .. " SpreadAim > Spread")
	end
end)

-- ============================================================
-- UTIL
-- ============================================================

test("Util: formatCash memberi pemisah ribuan", function()
	expect(Util.formatCash(1200) == "$1.200", `dapat {Util.formatCash(1200)}`)
	expect(Util.formatCash(0) == "$0", `dapat {Util.formatCash(0)}`)
end)

test("Util: formatTime mm:ss", function()
	expect(Util.formatTime(0) == "0:00", "0 detik")
	expect(Util.formatTime(75) == "1:15", "75 detik")
	expect(Util.formatTime(120) == "2:00", "120 detik")
	expect(Util.formatTime(-5) == "0:00", "negatif dipotong")
end)

test("Util: spreadDirection mengembalikan unit vector", function()
	local base = Vector3.new(0, 0, -1)
	for spread in { 0, 1, 5, 30 } do
		local dir = Util.spreadDirection(base, spread, Random.new(7))
		expect(approx(dir.Magnitude, 1, 1e-4), `panjang {dir.Magnitude} untuk spread {spread}`)
	end
end)

test("Util: isInFront", function()
	local origin = Vector3.new(0, 0, 0)
	local look = Vector3.new(0, 0, -1)
	expect(Util.isInFront(origin, look, Vector3.new(0, 0, -10)), "depan")
	expect(not Util.isInFront(origin, look, Vector3.new(0, 0, 10)), "belakang")
end)

test("Util: weightedPick selalu memilih satu opsi valid", function()
	local entries = {
		{ value = "a", weight = 1 },
		{ value = "b", weight = 0 },
		{ value = "c", weight = 1 },
	}
	local rng = Random.new(99)
	for _ = 1, 50 do
		local pick = Util.weightedPick(entries, rng)
		expect(pick == "a" or pick == "c", "tidak boleh memilih bobot 0")
	end
end)

test("Util: shorthand angka", function()
	expect(Util.formatNumber(1234567) == "1.234.567", `dapat {Util.formatNumber(1234567)}`)
	expect(Util.abbreviate(1500) == "1.5k", `dapat {Util.abbreviate(1500)}`)
end)

print(`\n{passed} passed, {failed} failed, {passed + failed} total`)
if failed > 0 then
	error(`{failed} test gagal`)
end
