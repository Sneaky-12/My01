--!nocheck
-- Mock Log untuk unit test: membaca Config lokal (silent flag).
local Config = require("./Config")

local Log = {}
local totals = { info = 0, warn = 0 }

local function silenced(): boolean
	return Config.DEBUG ~= nil and Config.DEBUG.Silent == true
end

function Log.info(...: any)
	if silenced() then return end
	totals.info += 1
end

function Log.warn(...: any)
	if silenced() then return end
	totals.warn += 1
end

function Log.error(...: any)
	if silenced() then return end
	totals.warn += 1
end

-- Salinan (bukan reference) supaya test bisa membandingkan snapshot.
function Log.captured(): { info: number, warn: number }
	return { info = totals.info, warn = totals.warn }
end

Log.config = Config

return Log
