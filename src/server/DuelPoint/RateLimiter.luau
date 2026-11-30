--!strict
--[[
	DuelPoint :: RateLimiter (server)
	Token bucket sederhana per pemain per remote.

	Kenapa? RemoteEvent bisa dipanggil ratusan kali per detik oleh client
	nakal. CombatService sudah punya limit sendiri untuk tembakan, tetapi
	remote lain (SelectWeapon, BuyUtility, dll.) juga perlu perlindungan.

	Pemakaian:
		local limiter = RateLimiter.new(Config.NET.RequestRateLimit, Config.NET.MaxRequestBurst)
		if not limiter:consume(player) then return end
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type Bucket = {
	tokens: number,
	lastRefill: number,
}

function RateLimiter.new(ratePerSecond: number, burst: number)
	local self = setmetatable({}, RateLimiter) :: any
	self.rate = math.max(0.001, ratePerSecond)
	self.burst = math.max(1, burst)
	self.buckets = {} :: { [Player]: Bucket }
	return self
end

function RateLimiter:consume(player: Player): boolean
	local now = os.clock()
	local bucket = self.buckets[player]
	if not bucket then
		bucket = { tokens = self.burst, lastRefill = now }
		self.buckets[player] = bucket
	end
	local elapsed = now - bucket.lastRefill
	bucket.tokens = math.min(self.burst, bucket.tokens + elapsed / self.rate)
	bucket.lastRefill = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RateLimiter:forget(player: Player)
	self.buckets[player] = nil
end

function RateLimiter:clear()
	table.clear(self.buckets)
end

return RateLimiter
