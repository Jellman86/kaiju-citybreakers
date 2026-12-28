--!strict

-- Keeps the run (RunRules) and who has won what on this visit. RoundService tells it how
-- each round ended. It only knows players by their number, so it can be tried without any.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunRules = require(ReplicatedStorage.Shared.RunRules)

type Side = RunRules.Side

export type Ending = {
	-- Whoever played to the end.
	sides: { [number]: Side },
	names: { [number]: string },
	winner: Side,
	-- The kaiju who walked out of it, if they are still here.
	quitter: number?,
	-- They did so at once: it is nobody's win, and nobody has played it.
	isVoid: boolean?,
	-- Whether it was the next round of the run and was played out.
	counts: boolean,
	-- Somebody walked out of it, or was gone at the end. Nobody becomes champion by that.
	isBroken: boolean?,
	-- It began with players on both sides, wherever they are now.
	isVersus: boolean?,
}
type Win = { by: number, on: Side }
type Fought = { name: string, wins: number }

-- As many wins as there is room for a picture of.
local MOST_PICTURES = 5
local MARK = RunRules.Mark

local RunBook = {}
RunBook.__index = RunBook

function RunBook.new()
	return setmetatable({
		_done = 0,
		-- Of everybody who is here.
		_marks = {} :: { [number]: string },
		_wins = {} :: { [number]: number },
		_veterans = {} :: { [number]: boolean },
		-- How many rounds in a row they have lost to other players, on whichever side.
		_lost = {} :: { [number]: number },
		-- By the two of them, the lower number first.
		_duels = {} :: { [string]: { Win } },
		_rivals = {} :: { [number]: number },
		_views = {} :: { [number]: RunRules.View },
		-- Who has met other players in the run that is going on, and has not left since.
		_fought = {} :: { [number]: Fought },
		-- It was not the same two all along, so there is no score between them.
		_isMixed = false,
		_champion = nil :: number?,
	}, RunBook)
end

local function pair(a: number, b: number): string
	return `{math.min(a, b)}:{math.max(a, b)}`
end

function RunBook:Join(id: number)
	if not self._marks[id] then
		self._marks[id] = string.rep(MARK.Missed, self._done)
		self._wins[id] = 0
	end
end

function RunBook:_restart()
	self._done = 0
	table.clear(self._fought)
	self._isMixed = false
	for id in self._marks do
		self._marks[id] = ""
	end
end

function RunBook:Leave(id: number)
	self._marks[id], self._wins[id], self._veterans[id] = nil, nil, nil
	self._lost[id] = nil
	self._views[id], self._rivals[id] = nil, nil
	if self._fought[id] then
		self._fought[id] = nil
		self._isMixed = true
	end
	if self._champion == id then
		self._champion = nil
	end
	for other, rival in self._rivals do
		if rival == id then
			self._duels[pair(other, id)] = nil
			self._rivals[other] = nil
		end
	end
	for key in self._duels do
		local a, b = string.match(key, "^(%-?%d+):(%-?%d+)$")
		if tonumber(a) == id or tonumber(b) == id then
			self._duels[key] = nil
		end
	end
	-- Nobody is left who had a part in this run, so the next one here starts their own.
	for _, marks in self._marks do
		if select(2, RunRules.Tally(marks)) > 0 then
			return
		end
	end
	self:_restart()
end

-- How many rounds of the run have been played.
function RunBook:GetDone(): number
	return self._done
end

function RunBook:MarksOf(id: number): string
	return self._marks[id] or ""
end

function RunBook:IsVeteran(id: number): boolean
	return self._veterans[id] == true
end

-- They know how it goes, and are spared the lessons.
function RunBook:Know(id: number)
	self:Join(id)
	self._veterans[id] = true
end

-- Somebody has been here before, by their badge (BadgeKeeper) or because they say so. If
-- nothing of the run has been played yet it goes straight to the second round, which is the
-- first with a surprise.
function RunBook:Claim(id: number)
	self:Know(id)
	if self._done == 0 then
		self._done = 1
		for other in self._marks do
			self._marks[other] = MARK.Missed
		end
	end
end

function RunBook:LostInARow(id: number): number
	return self._lost[id] or 0
end

-- Only against each other: the computer has its own way of keeping it close.
function RunBook:_countLosses(ending: Ending)
	if ending.isVoid or not ending.isVersus then
		return
	end
	for id, side in ending.sides do
		self._lost[id] = if side == ending.winner then 0 else (self._lost[id] or 0) + 1
	end
end

-- Whoever won the last run there was, while they are here.
function RunBook:IsChampion(id: number): boolean
	return self._champion == id
end

local function record(wins: { Win }, id: number, name: string?): RunRules.Record
	local on = {} :: { Side }
	for _, win in wins do
		if win.by == id then
			table.insert(on, win.on)
		end
	end
	local all = #on
	while #on > MOST_PICTURES do
		table.remove(on, 1)
	end
	return { name = name or "", wins = all, on = on }
end

-- Whom they last played alone against, and how often each of the two has won.
function RunBook:RivalOf(id: number): (number?, number, number)
	local rival = self._rivals[id]
	if not rival then
		return nil, 0, 0
	end
	local wins = self._duels[pair(id, rival)] or {}
	return rival, record(wins, id).wins, record(wins, rival).wins
end

function RunBook:_duel(ending: Ending): any
	local sides, names, winner = ending.sides, ending.names, ending.winner
	local kaiju, commander = nil :: number?, nil :: number?
	kaiju = ending.quitter
	local players = if kaiju then 1 else 0
	for id, side in sides do
		players += 1
		if side == "Kaiju" then
			kaiju = id
		else
			commander = id
		end
	end
	if players ~= 2 or not kaiju or not commander then
		return nil
	end
	local key = pair(kaiju, commander)
	local wins = self._duels[key] or {}
	self._duels[key] = wins
	table.insert(wins, { by = if winner == "Kaiju" then kaiju else commander, on = winner })
	self._rivals[kaiju], self._rivals[commander] = commander, kaiju
	local both = {
		kaiju = record(wins, kaiju, names[kaiju]),
		commander = record(wins, commander, names[commander]),
	}
	both.kaiju.isChampion = self:IsChampion(kaiju)
	both.commander.isChampion = self:IsChampion(commander)
	return both
end

-- Only what players do to each other: together against the computer they all win the same.
function RunBook:_fight(ending: Ending)
	local players, commanders = 0, 0
	for _, side in ending.sides do
		players += 1
		commanders += if side == "Commander" then 1 else 0
	end
	if not ending.counts or ending.isBroken or commanders == 0 or commanders == players then
		return
	end
	for id, side in ending.sides do
		local own = self._fought[id] or { name = "", wins = 0 }
		self._fought[id] = own
		own.name = ending.names[id] or ""
		own.wins += if side == ending.winner then 1 else 0
	end
	local fought = 0
	for _ in self._fought do
		fought += 1
	end
	if fought > 2 then
		self._isMixed = true
	end
end

-- The run is over. Nil if nobody who is still here had anybody to beat.
function RunBook:_crown(): RunRules.Champion?
	self._champion = nil
	local first, second = nil :: Fought?, nil :: Fought?
	local id = nil :: number?
	for who, own in self._fought do
		if not first or own.wins > first.wins then
			first, second, id = own, first, who
		elseif not second or own.wins > second.wins then
			second = own
		end
	end
	if not first or not second then
		return nil
	elseif first.wins == second.wins then
		return {}
	end
	self._champion = id
	return {
		name = first.name,
		own = if self._isMixed then nil else first.wins,
		theirs = if self._isMixed then nil else second.wins,
	}
end

function RunBook:Finish(ending: Ending)
	local players = 0
	for id, side in ending.sides do
		players += 1
		self:Join(id)
		if not ending.isVoid then
			self._veterans[id] = true
			if side == ending.winner then
				self._wins[id] += 1
			end
		end
	end
	if ending.counts and players > 0 then
		self._done += 1
		for id, marks in self._marks do
			local side = ending.sides[id]
			self._marks[id] = marks
				.. (
					if not side
						then MARK.Missed
						elseif side == ending.winner then MARK.Won
						else MARK.Lost
				)
		end
	end
	self:_countLosses(ending)
	self:_fight(ending)
	local isDone = self._done >= RunRules.Length
	-- Before the names are written, for the star to be at the new one's.
	local champion = if isDone then self:_crown() else nil
	local duel = if ending.isVoid then nil else self:_duel(ending)
	local wins: { { name: string, wins: number, isChampion: boolean? } }? = nil
	if players > 1 and not duel and not ending.isVoid then
		local list = {}
		for id in ending.sides do
			table.insert(list, {
				name = ending.names[id] or "",
				wins = self._wins[id],
				isChampion = self:IsChampion(id),
			})
		end
		table.sort(list, function(a, b)
			if a.wins ~= b.wins then
				return a.wins > b.wins
			end
			return a.name < b.name
		end)
		wins = list
	end
	table.clear(self._views)
	for id, marks in self._marks do
		self._views[id] = {
			marks = marks,
			isCounted = ending.counts,
			isDone = isDone,
			duel = duel,
			wins = wins,
			champion = champion,
		}
	end
	if isDone then
		self:_restart()
	end
end

-- Nil for somebody who arrived after it ended.
function RunBook:ViewFor(id: number): RunRules.View?
	return self._views[id]
end

-- For trying a late round without playing the ones before it (RunTest). Never in a
-- published game.
function RunBook:Pretend(done: number)
	self:_restart()
	self._done = math.clamp(math.floor(done), 0, RunRules.Length - 1)
	for id in self._marks do
		self._marks[id] = string.rep(MARK.Won, self._done)
		self._veterans[id] = true
	end
	-- With two of them here, one is a win ahead or they are level.
	local ids = {} :: { number }
	for id in self._marks do
		table.insert(ids, id)
	end
	table.sort(ids)
	for index, id in ids do
		if index <= 2 and #ids > 1 and self._done > 0 then
			local more = if index == 1 then self._done + 1 else self._done
			self._fought[id] = { name = "", wins = more // 2 }
		end
	end
end

return RunBook
