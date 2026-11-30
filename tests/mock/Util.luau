--!nocheck
--[[
	DuelPoint :: Util
	Kumpulan helper kecil. Dijaga tetap murni (tanpa state) supaya mudah dites.
]]

local Util = {}

-- ============================================================
-- STRING / ANGKA
-- ============================================================

function Util.formatNumber(value: number): string
	local n = math.floor(value + 0.5)
	local str = tostring(n)
	local formatted = str:reverse():gsub("(%d%d%d)", "%1."):reverse()
	-- Rapikan titik di awal (mis. ".1.200")
	formatted = formatted:gsub("^%.", "")
	return formatted
end

function Util.formatCash(value: number): string
	return "$" .. Util.formatNumber(value)
end

function Util.formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- 12345 -> "12.3k" (untuk leaderboard sempit)
function Util.abbreviate(value: number): string
	if value >= 1_000_000 then
		return string.format("%.1fM", value / 1_000_000)
	elseif value >= 1_000 then
		return string.format("%.1fk", value / 1_000)
	end
	return tostring(math.floor(value))
end

function Util.clamp01(value: number): number
	return math.clamp(value, 0, 1)
end

-- Lerp yang aman untuk Vector3, CFrame, number.
function Util.lerp(a: any, b: any, alpha: number): any
	local t = Util.clamp01(alpha)
	if typeof(a) == "number" then
		return a + (b - a) * t
	elseif typeof(a) == "Vector3" then
		return a:Lerp(b, t)
	elseif typeof(a) == "CFrame" then
		return a:Lerp(b, t)
	elseif typeof(a) == "Color3" then
		return a:Lerp(b, t)
	end
	error("Util.lerp: tipe tidak didukung: " .. typeof(a))
end

-- Ease out cubic, dipakai untuk animasi UI & kamera.
function Util.easeOutCubic(t: number): number
	local x = Util.clamp01(t)
	return 1 - (1 - x) ^ 3
end

function Util.easeInOutQuad(t: number): number
	local x = Util.clamp01(t)
	if x < 0.5 then
		return 2 * x * x
	end
	return 1 - (-2 * x + 2) ^ 2 / 2
end

-- ============================================================
-- TABEL
-- ============================================================

function Util.shallowCopy<T>(source: { [any]: T }): { [any]: T }
	local out = {}
	for key, value in source do
		out[key] = value
	end
	return out
end

function Util.count<T>(list: { T }, predicate: ((T) -> boolean)?): number
	if not predicate then
		return #list
	end
	local total = 0
	for _, item in list do
		if predicate(item) then
			total += 1
		end
	end
	return total
end

function Util.sum<T>(list: { T }, mapper: (T) -> number): number
	local total = 0
	for _, item in list do
		total += mapper(item)
	end
	return total
end

function Util.weightedPick<T>(entries: { { value: T, weight: number } }, random: Random?): T?
	if #entries == 0 then
		return nil
	end
	local rng = random or Random.new()
	local total = Util.sum(entries, function(entry)
		return math.max(0, entry.weight)
	end)
	if total <= 0 then
		return entries[1].value
	end
	local roll = rng:NextNumber(0, total)
	for _, entry in entries do
		roll -= math.max(0, entry.weight)
		if roll <= 0 then
			return entry.value
		end
	end
	return entries[#entries].value
end

function Util.shuffle<T>(list: { T }, random: Random?): { T }
	local rng = random or Random.new()
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- ============================================================
-- GEOMETRI
-- ============================================================

-- Hitung kerucut penyebaran (spread) dalam derajat pada arah `direction`.
function Util.spreadDirection(direction: Vector3, spreadDegrees: number, random: Random?): Vector3
	if spreadDegrees <= 0 then
		return direction
	end
	local rng = random or Random.new()
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = math.tan(math.rad(spreadDegrees * math.sqrt(rng:NextNumber())))
	local right = direction:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-3 then
		right = direction:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local up = right:Cross(direction).Unit
	return (direction + right * math.cos(angle) * radius + up * math.sin(angle) * radius).Unit
end

-- Cek apakah dua titik benar-benar berhadapan secara kasar.
function Util.isInFront(origin: Vector3, lookVector: Vector3, target: Vector3, maxDot: number?): boolean
	local toTarget = (target - origin)
	if toTarget.Magnitude < 1e-3 then
		return true
	end
	return lookVector:Dot(toTarget.Unit) >= (maxDot or 0)
end

function Util.distance(a: Vector3, b: Vector3): number
	return (a - b).Magnitude
end

function Util.clampMagnitude(v: Vector3, maxLength: number): Vector3
	local length = v.Magnitude
	if length <= maxLength then
		return v
	end
	return v * (maxLength / length)
end

-- ============================================================
-- INSTANCE
-- ============================================================

function Util.destroyChildren(parent: Instance)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
end

-- Buat part sederhana tanpa boilerplate.
function Util.part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	for key, value in props do
		if key == "Parent" then
			continue
		end
		(p :: any)[key] = value
	end
	p.Parent = props.Parent
	return p
end

-- Cari BasePart bernama tertentu di dalam model (rekursif).
function Util.findBasePart(root: Instance, name: string): BasePart?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

-- ============================================================
-- PLAYER
-- ============================================================

function Util.getCharacterParts(player: Player): (Model?, Humanoid?, HumanoidRootPart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, humanoid, root
end

function Util.isAlive(player: Player): boolean
	local _, humanoid = Util.getCharacterParts(player)
	return humanoid ~= nil and humanoid.Health > 0
end

function Util.getDisplayName(player: Player): string
	return player.DisplayName ~= "" and player.DisplayName or player.Name
end

-- ============================================================
-- RNG
-- ============================================================

local sharedRng = Random.new(math.floor(os.clock() * 100000) % 2147483647)

function Util.random(): Random
	return sharedRng
end

function Util.randomInt(min: number, max: number): number
	return sharedRng:NextInteger(min, max)
end

return Util
