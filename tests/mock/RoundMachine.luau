--!nocheck
--[[
	DuelPoint :: RoundMachine (server)
	State machine murni untuk alur ronde:
		Lobby -> Starting -> Active -> RoundEnd -> (Starting | MatchEnd)

	Tidak menyentuh Player/Instance sama sekali supaya bisa dites tanpa
	Roblox engine (lihat tests/round_machine_test.luau).
]]

local RoundMachine = {}
RoundMachine.__index = RoundMachine

-- Catatan Luau: field instance dideklarasikan lewat anotasi di konstruktor.
-- (Lihat RoundMachine.new di bawah.)

export type State = "Lobby" | "Starting" | "Active" | "RoundEnd" | "MatchEnd"

export type Config = {
	startingDuration: number, -- freeze / "BERSIAP"
	activeDuration: number, -- durasi ronde
	roundEndDuration: number, -- jeda hasil ronde
	maxRounds: number,
}

export type Events = {
	onStateChanged: ((from: State, to: State) -> ())?,
	onRoundStart: ((round: number) -> ())?,
	onRoundEnd: ((round: number, winner: string?, reason: string) -> ())?,
	onMatchEnd: ((winner: string?) -> ())?,
}

function RoundMachine.new(config: Config, events: Events?)
	local self = setmetatable({}, RoundMachine) :: any
	self.config = config
	self.events = events or {}
	self.state = "Lobby" :: State
	self.round = 0
	self.timeLeft = 0
	self.timer = 0
	self.roundWinner = nil :: string?
	self.roundReason = ""
	self.matchWinner = nil :: string?
	self:_setState("Lobby")
	return self
end

function RoundMachine:_setState(nextState: State)
	local previous = self.state
	self.state = nextState
	local callback = self.events.onStateChanged
	if callback then
		callback(previous, nextState)
	end
end

-- PENTING: state diubah ke RoundEnd SEBELUM callback dipanggil, agar
-- handler (mis. pemberian hadiah) melihat state yang konsisten.
function RoundMachine:_fireRoundEnd(winner: string?, reason: string)
	self.roundWinner = winner
	self.roundReason = reason
	self.timer = self.config.roundEndDuration
	self:_setState("RoundEnd")
	local callback = self.events.onRoundEnd
	if callback then
		callback(self.round, winner, reason)
	end
end

function RoundMachine:isCombatActive(): boolean
	return self.state == "Active"
end

function RoundMachine:isBusy(): boolean
	return self.state == "Starting" or self.state == "Active" or self.state == "RoundEnd"
end

function RoundMachine:startMatch()
	if self:isBusy() then
		return false
	end
	self.round = 0
	self.matchWinner = nil
	self:_beginNextRound()
	return true
end

function RoundMachine:_beginNextRound()
	if self.round >= self.config.maxRounds then
		self:_endMatch("Maksimum ronde tercapai")
		return
	end
	self.round += 1
	self.timeLeft = self.config.activeDuration
	self.timer = self.config.startingDuration
	self.roundWinner = nil
	self.roundReason = ""
	self:_setState("Starting")
	local callback = self.events.onRoundStart
	if callback then
		callback(self.round)
	end
end

-- Dipanggil tiap frame (Heartbeat) dengan delta detik.
function RoundMachine:update(dt: number)
	if self.state == "Starting" then
		self.timer -= dt
		if self.timer <= 0 then
			self.timer = 0
			self:_setState("Active")
		end
	elseif self.state == "Active" then
		self.timeLeft -= dt
		if self.timeLeft <= 0 then
			self.timeLeft = 0
			self:_fireRoundEnd(nil, "Waktu habis")
		end
	elseif self.state == "RoundEnd" then
		self.timer -= dt
		if self.timer <= 0 then
			self.timer = 0
			if self.round >= self.config.maxRounds then
				self:_endMatch("Semua ronde selesai")
			else
				self:_beginNextRound()
			end
		end
	end
end

-- Selesaikan ronde lebih awal (mis. kill atau disconnect).
function RoundMachine:finishRound(winner: string?, reason: string)
	if self.state ~= "Active" and self.state ~= "Starting" then
		return
	end
	self:_fireRoundEnd(winner, reason)
end

function RoundMachine:_endMatch(reason: string)
	self:_setState("MatchEnd")
	local callback = self.events.onMatchEnd
	if callback then
		callback(self.matchWinner)
	end
	self.matchWinner = nil
end

function RoundMachine:finishMatch(winner: string?)
	self.matchWinner = winner
	self.roundReason = self.roundReason ~= "" and self.roundReason or "Match selesai"
	if self.state == "Active" or self.state == "Starting" then
		self:_fireRoundEnd(winner, "Match dihentikan")
	end
	self:_endMatch("Match selesai")
end

function RoundMachine:resetToLobby()
	self.round = 0
	self.timeLeft = 0
	self.timer = 0
	self.roundWinner = nil
	self.roundReason = ""
	self.matchWinner = nil
	self:_setState("Lobby")
end

-- Snapshot untuk client.
function RoundMachine:snapshot()
	return {
		state = self.state,
		round = self.round,
		maxRounds = self.config.maxRounds,
		timeLeft = self.timeLeft,
		freezeTime = self.timer,
		roundWinner = self.roundWinner,
		roundReason = self.roundReason,
	}
end

return RoundMachine
