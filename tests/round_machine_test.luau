--!nocheck
--[[
	Test logika murni untuk RoundMachine (tanpa Roblox engine).

	Jalankan dari tools/nodecheck:
		cd tools/nodecheck
		node test-runner.mjs ../../tests/round_machine_test.luau
]]

local RoundMachine = require("./mock/RoundMachine")

local tests = {}
local passed = 0
local failed = 0

local function test(name: string, fn: () -> ())
	table.insert(tests, { name = name, fn = fn })
end

local function expect(condition: boolean, message: string)
	if not condition then
		error("Ekspektasi gagal: " .. message, 2)
	end
end

local function newMachine(events: any?)
	return RoundMachine.new({
		startingDuration = 2,
		activeDuration = 10,
		roundEndDuration = 1,
		maxRounds = 3,
	}, events or {})
end

test("state awal adalah Lobby", function()
	local machine = newMachine()
	expect(machine.state == "Lobby", "state awal harus Lobby")
	expect(machine.round == 0, "ronde awal 0")
end)

test("startMatch masuk ke Starting ronde 1", function()
	local machine = newMachine()
	machine:startMatch()
	expect(machine.state == "Starting", "harus Starting")
	expect(machine.round == 1, "ronde harus 1")
	expect(machine.timeLeft == 10, "timer ronde 10")
end)

test("Starting -> Active setelah freeze habis", function()
	local machine = newMachine()
	machine:startMatch()
	machine:update(1)
	expect(machine.state == "Starting", "masih Starting di detik 1")
	machine:update(1.1)
	expect(machine.state == "Active", "harus Active setelah freeze")
end)

test("waktu habis menghasilkan round end tanpa pemenang", function()
	local lastWinner: any = "belum"
	local lastReason = ""
	local machine = newMachine({
		onRoundEnd = function(_round: number, winner: string?, reason: string)
			lastWinner = winner
			lastReason = reason
		end,
	})
	machine:startMatch()
	machine:update(2.1)
	expect(machine.state == "Active", "harus Active")
	machine:update(10.1)
	expect(machine.state == "RoundEnd", "harus RoundEnd setelah timer habis")
	expect(lastWinner == nil, "pemenang harus nil")
	expect(lastReason == "Waktu habis", "alasan harus 'Waktu habis'")
end)

test("finishRound menetapkan pemenang dan lanjut ke ronde 2", function()
	local winners: { string } = {}
	local machine = newMachine({
		onRoundEnd = function(_round: number, winner: string?)
			table.insert(winners, winner or "tie")
		end,
	})
	machine:startMatch()
	machine:update(2.1)
	machine:finishRound("123", "Dikalahkan pemain A")
	expect(machine.state == "RoundEnd", "harus RoundEnd")
	expect(#winners == 1 and winners[1] == "123", "pemenang ronde harus 123")
	machine:update(1.1)
	expect(machine.state == "Starting", "harus mulai ronde baru")
	expect(machine.round == 2, "ronde harus 2")
end)

test("match berakhir setelah maxRounds", function()
	local matchEnded = false
	local machine = newMachine({
		onMatchEnd = function() matchEnded = true end,
	})
	machine:startMatch()
	for round = 1, 3 do
		machine:update(2.1) -- mulai
		expect(machine.round == round, "ronde harus " .. round)
		machine:finishRound("1", "kill")
		machine:update(1.1) -- jeda
	end
	expect(matchEnded, "onMatchEnd harus dipanggil")
	expect(machine.state == "MatchEnd", "state harus MatchEnd")
end)

test("onRoundEnd dipanggil saat state sudah RoundEnd", function()
	local stateDuringCallback = ""
	local machine
	machine = newMachine({
		onRoundEnd = function()
			stateDuringCallback = machine.state
		end,
	})
	machine:startMatch()
	machine:update(2.1)
	machine:finishRound("1", "kill")
	expect(stateDuringCallback == "RoundEnd", `state saat callback: {stateDuringCallback}`)
end)

test("timer RoundEnd otomatis lanjut ke ronde berikutnya", function()
	local machine = newMachine()
	machine:startMatch()
	machine:update(2.1)
	machine:finishRound("1", "kill")
	expect(machine.state == "RoundEnd", "RoundEnd")
	machine:update(0.6)
	expect(machine.state == "RoundEnd", "masih RoundEnd di 0.6s")
	machine:update(0.5)
	expect(machine.state == "Starting", "harus Starting setelah 1s")
	expect(machine.round == 2, "ronde 2")
end)

test("snapshot memuat data penting", function()
	local machine = newMachine()
	machine:startMatch()
	machine:update(2.1)
	local snapshot = machine:snapshot()
	expect(snapshot.state == "Active", "snapshot state")
	expect(snapshot.round == 1, "snapshot round")
	expect(snapshot.maxRounds == 3, "snapshot maxRounds")
	expect(type(snapshot.timeLeft) == "number", "snapshot timeLeft")
end)

test("finishMatch memaksa selesai", function()
	local winner = "tidak"
	local machine = newMachine({
		onMatchEnd = function(w: string?)
			winner = w or "nil"
		end,
	})
	machine:startMatch()
	machine:update(2.1)
	machine:finishMatch("42")
	expect(winner == "42", "pemenang match harus 42")
	expect(machine.state == "MatchEnd", "state MatchEnd")
end)

test("resetToLobby mengembalikan state", function()
	local machine = newMachine()
	machine:startMatch()
	machine:resetToLobby()
	expect(machine.state == "Lobby", "kembali ke Lobby")
	expect(machine.round == 0, "ronde reset")
end)

-- ============================================================
-- RUNNER
-- ============================================================

for _, case in tests do
	local ok, err = pcall(case.fn)
	if ok then
		passed += 1
		print(`  PASS  {case.name}`)
	else
		failed += 1
		print(`  FAIL  {case.name}\n        {tostring(err)}`)
	end
end

print(`\n{passed} passed, {failed} failed, {#tests} total`)
if failed > 0 then
	error(`{failed} test gagal`)
end
