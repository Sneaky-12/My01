--!nocheck
--[[
	Prelude mock Roblox minimal untuk test logika murni di luar Studio.
	Hanya mengimplementasikan API yang dipakai modul shared:
	Vector3, Color3, Random, typeof, task, dan beberapa global kecil.
]]

-- ============================================================
-- Vector3
-- ============================================================

local Vector3Meta = {}
Vector3Meta.__index = Vector3Meta

local Vector3 = {}
Vector3.__index = Vector3Meta

function Vector3.new(x: number, y: number, z: number)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3Meta)
end

Vector3.zero = Vector3.new(0, 0, 0)
Vector3.xAxis = Vector3.new(1, 0, 0)
Vector3.yAxis = Vector3.new(0, 1, 0)
Vector3.zAxis = Vector3.new(0, 0, 1)

function Vector3Meta.__add(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end

function Vector3Meta.__sub(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end

function Vector3Meta.__mul(a, b)
	if type(a) == "number" then
		return Vector3.new(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end

function Vector3Meta.__div(a, b)
	if type(b) == "number" then
		return Vector3.new(a.X / b, a.Y / b, a.Z / b)
	end
	return Vector3.new(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end

function Vector3Meta.__unm(a)
	return Vector3.new(-a.X, -a.Y, -a.Z)
end

function Vector3Meta.__eq(a, b)
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end

function Vector3Meta.__tostring(a)
	return string.format("(%.3f, %.3f, %.3f)", a.X, a.Y, a.Z)
end

function Vector3Meta:Dot(other)
	return self.X * other.X + self.Y * other.Y + self.Z * other.Z
end

function Vector3Meta:Cross(other)
	return Vector3.new(
		self.Y * other.Z - self.Z * other.Y,
		self.Z * other.X - self.X * other.Z,
		self.X * other.Y - self.Y * other.X
	)
end

function Vector3Meta:Lerp(other, alpha)
	return Vector3.new(
		self.X + (other.X - self.X) * alpha,
		self.Y + (other.Y - self.Y) * alpha,
		self.Z + (other.Z - self.Z) * alpha
	)
end

Vector3Meta.__index = function(self, key)
	if key == "Magnitude" then
		return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
	elseif key == "Unit" then
		local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		if m == 0 then
			return Vector3.new(0, 0, 0)
		end
		return Vector3.new(self.X / m, self.Y / m, self.Z / m)
	end
	return Vector3Meta[key]
end

_G.Vector3 = Vector3

-- ============================================================
-- Color3
-- ============================================================

local Color3Meta = {}
Color3Meta.__index = Color3Meta

local Color3 = {}
function Color3.new(r: number?, g: number?, b: number?)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3Meta)
end

function Color3.fromRGB(r: number, g: number, b: number)
	return Color3.new(r / 255, g / 255, b / 255)
end

function Color3Meta:Lerp(other, alpha)
	return Color3.new(
		self.R + (other.R - self.R) * alpha,
		self.G + (other.G - self.G) * alpha,
		self.B + (other.B - self.B) * alpha
	)
end

_G.Color3 = Color3

-- ============================================================
-- Random
-- ============================================================

local RandomMeta = {}
RandomMeta.__index = RandomMeta

local Random = {}
function Random.new(seed: number?)
	return setmetatable({ seed = seed or 12345 }, RandomMeta)
end

function RandomMeta:NextNumber(min: number?, max: number?)
	local low = min or 0
	local high = max or 1
	self.seed = (self.seed * 1103515245 + 12345) % 2147483648
	return low + (self.seed / 2147483648) * (high - low)
end

function RandomMeta:NextInteger(min: number, max: number)
	return math.floor(self:NextNumber(min, max + 1))
end

_G.Random = Random

-- ============================================================
-- Global lain
-- ============================================================

if not typeof then
	function typeof(value: any): string
		local t = type(value)
		if t == "table" and getmetatable(value) == Vector3Meta then
			return "Vector3"
		elseif t == "table" and getmetatable(value) == Color3Meta then
			return "Color3"
		end
		return t
	end
end

if not warn then
	function warn(...)
		print("[warn]", ...)
	end
end

if not task then
	task = {
		wait = function() end,
		spawn = function(fn)
			fn()
		end,
		delay = function()
			return nil
		end,
	}
end
