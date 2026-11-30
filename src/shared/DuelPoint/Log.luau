--!strict
--[[
	DuelPoint :: Log
	Pembungkus tunggal untuk output. Set Config.DEBUG.Silent = true untuk
	mematikan seluruh log DuelPoint (print & warn).

	Semua modul memakai modul ini, bukan print()/warn() langsung, sehingga
	"satu saklar" benar-benar mematikan semuanya.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DuelPoint.Config)

local Log = {}

local function silenced(): boolean
	return Config.DEBUG ~= nil and Config.DEBUG.Silent == true
end

function Log.info(...: any)
	if silenced() then
		return
	end
	print("[DuelPoint]", ...)
end

function Log.warn(...: any)
	if silenced() then
		return
	end
	warn("[DuelPoint]", ...)
end

-- Error kritis tetap ditampilkan kecuali mode senyap aktif.
function Log.error(...: any)
	if silenced() then
		return
	end
	warn("[DuelPoint][ERROR]", ...)
end

return Log
