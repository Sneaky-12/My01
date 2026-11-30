--!nocheck
--[[
	Test modul Log: Config.DEBUG.Silent harus mematikan semua output.
	Jalankan: cd tools/nodecheck && node test-runner.mjs ../../tests/log_test.luau
]]

local Log = require("./mock/Log")
local Config = Log.config

local passed, failed = 0, 0

local function check(name: string, condition: boolean)
	if condition then
		passed += 1
		print("  PASS  " .. name)
	else
		failed += 1
		print("  FAIL  " .. name)
	end
end

Config.DEBUG.Silent = true
local before = Log.captured()
Log.info("halo")
Log.warn("masalah")
Log.error("kritis")
local after = Log.captured()
check("silent=true: tidak ada output", after.info == before.info and after.warn == before.warn)

Config.DEBUG.Silent = false
Log.info("halo")
Log.warn("masalah")
local enabled = Log.captured()
check("silent=false: info tercatat", enabled.info == before.info + 1)
check("silent=false: warn tercatat", enabled.warn == before.warn + 1)

print(`\n{passed} passed, {failed} failed`)
if failed > 0 then
	error("test Log gagal")
end
