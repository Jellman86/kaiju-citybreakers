--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local FinishRules = require(ReplicatedStorage.Shared.FinishRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local GoOn = require(ReplicatedStorage.Shared.GoOn)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local PlayerReadiness = require(script.Parent.PlayerReadiness)
local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local RoundTally = require(ReplicatedStorage.Shared.RoundTally)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local RunBook = require(script.Parent.RunBook)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local TallyService = require(script.Parent.TallyService)
local Types = require(ReplicatedStorage.Shared.Types)
local VoteRules = require(ReplicatedStorage.Shared.VoteRules)

type RoundPhase = Types.RoundPhase
type RoundStage = Types.RoundStage
type RoundSnapshot = Types.RoundSnapshot
type WinnerTeam = Types.WinnerTeam

export type RoundHooks = {
	onPrepareRound: (
		roundNumber: number
	) -> (Player?, { Player }, { string }, { [string]: string }, boolean),
	-- Everybody left before a round began, whether or not it had been prepared.
	onAbandoned: (() -> ())?,
	onActiveStart: (isSoloAiCity: boolean) -> (),
	-- Somebody did a thing that goes on their card.
	onFeat: ((player: Player) -> ())?,
	-- The round is over, before anybody is told. Its winner is "None" if it does not count.
	onDecided: ((winner: WinnerTeam) -> ())?,
	onActiveEnd: () -> (),
	-- The results are over, and these are in the next round without having asked (GoOn).
	onGoOn: ((sides: { [Player]: GoOn.Side }) -> ())?,
	getCoreSnapshots: () -> { Types.CoreSnapshot },
	areAllCoresDestroyed: () -> boolean,
	-- Whether anybody is still playing, as opposed to watching.
	hasParticipants: () -> boolean,
	getKaijuHealth: () -> (number?, number?),
	getKaijuKind: (() -> string)?,
	getMapId: (() -> string)?,
	getNotice: (() -> string?)?,
	-- Whether every map somebody has voted for is there to be played on.
	areMapsReady: (() -> boolean)?,
	-- How the map and the mode of this round were chosen.
	getVote: (() -> { map: VoteRules.Result, mode: VoteRules.Result }?)?,
}

type Held = { endsAt: number, bringDown: () -> () }

-- Between two looks at who is ready.
local GATHER_STEP = 0.25

local function winWords(): string
	return if GameMode.IsRuin() then "Every city is flat!" else "Every core is down!"
end

local RoundService = {}
RoundService.__index = RoundService

function RoundService.new(roundStateRemote: RemoteEvent)
	local self = setmetatable({}, RoundService)

	self._roundStateRemote = roundStateRemote
	self._hooks = nil :: RoundHooks?
	self._phase = "Waiting" :: RoundPhase
	self._stage = "Mobilization" :: RoundStage
	self._endsAt = nil :: number?
	self._activeStartedAt = 0
	self._sequence = 0
	self._roundNumber = 0
	self._drawn = false
	self._winnerTeam = "None" :: WinnerTeam
	self._winReason = nil :: string?
	self._earlyEndReason = nil :: string?
	self._earlyEndWinner = nil :: WinnerTeam?
	-- Nobody won it before the clock ran out.
	self._isTimeUp = false
	-- The last blow, once it is over and if there was one.
	self._finish = nil :: FinishRules.Finish?
	-- Its kaiju walked out of it, so it was not played to the end.
	self._forfeit = nil :: RunRules.Forfeit?
	-- Whoever walked out of it themselves, and so gets no card.
	self._quitters = {} :: { [number]: boolean }
	-- The heart of the last city is out, and the kaiju has won as soon as it lands.
	self._held = nil :: Held?
	self._kaijuUserId = nil :: number?
	self._kaijuName = nil :: string?
	self._isSoloAiCity = false
	self._diceCandidates = {} :: { string }
	self._assignedCities = {} :: { [string]: string }
	-- Whether this round has had players on both sides, wherever they have gone since.
	self._isVersus = false
	-- Who played the round that has just ended, and as what.
	self._sides = {} :: { [Player]: GoOn.Side }
	self._tally = TallyService.new()
	self._run = RunBook.new()
	self._running = false
	self._abandoned = false
	self._starting = false
	self._playerAddedConnection = nil :: RBXScriptConnection?
	self._playerRemovingConnection = nil :: RBXScriptConnection?

	return self
end

function RoundService:SetHooks(hooks: RoundHooks)
	self._hooks = hooks
end

-- With the name of whoever it was, if they are still here.
function RoundService:_describeFinish(): FinishRules.Finish?
	local finish = self._finish
	if not finish or self._phase ~= "Results" then
		return nil
	end
	local player = if finish.userId then Players:GetPlayerByUserId(finish.userId) else nil
	return {
		side = finish.side,
		kind = finish.kind,
		userId = if player then player.UserId else nil,
		name = if player then player.DisplayName else nil,
	}
end

function RoundService:_snapshot(): RoundSnapshot
	local kaijuHealth: number? = nil
	local kaijuMaxHealth: number? = nil
	local coreSnapshots = {} :: { Types.CoreSnapshot }
	if self._hooks then
		kaijuHealth, kaijuMaxHealth = self._hooks.getKaijuHealth()
		coreSnapshots = self._hooks.getCoreSnapshots()
	end
	return {
		phase = self._phase,
		serverNow = workspace:GetServerTimeNow(),
		endsAt = self._endsAt,
		sequence = self._sequence,
		roundNumber = self._roundNumber,
		stage = if self._phase == "Active" then self._stage else nil,
		winnerTeam = self._winnerTeam,
		winReason = self._winReason,
		isTimeUp = if self._phase == "Results" then self._isTimeUp else nil,
		finish = self:_describeFinish(),
		kaijuUserId = self._kaijuUserId,
		kaijuName = self._kaijuName,
		kaijuKind = if self._hooks and self._hooks.getKaijuKind
			then self._hooks.getKaijuKind()
			else nil,
		kaijuHealth = kaijuHealth,
		kaijuMaxHealth = kaijuMaxHealth,
		isSoloAiCity = self._isSoloAiCity,
		mapId = if self._hooks and self._hooks.getMapId then self._hooks.getMapId() else nil,
		drawn = self._drawn,
		diceCandidates = self._diceCandidates,
		vote = if self._drawn
				and self._phase == "Countdown"
				and self._hooks
				and self._hooks.getVote
			then self._hooks.getVote()
			else nil,
		assignedCities = self._assignedCities,
		coreSnapshots = coreSnapshots,
		notice = if self._phase == "Results"
				and self._hooks
				and self._hooks.getNotice
			then self._hooks.getNotice()
			else nil,
	}
end

-- What everybody is sent, and once it is over what this one did as well.
function RoundService:_send(player: Player, snapshot: RoundSnapshot)
	if self._phase == "Results" then
		snapshot = table.clone(snapshot)
		snapshot.card = self._tally:CardFor(player)
		snapshot.stars = self._tally:StarsFor(player)
		snapshot.run = self._run:ViewFor(player.UserId)
		snapshot.hasQuit = self._quitters[player.UserId]
	end
	self._roundStateRemote:FireClient(player, snapshot)
end

function RoundService:_publish()
	self._sequence += 1
	local snapshot = self:_snapshot()
	if self._phase ~= "Results" then
		self._roundStateRemote:FireAllClients(snapshot)
		return
	end
	for _, player in Players:GetPlayers() do
		self:_send(player, snapshot)
	end
end

function RoundService:PublishState()
	if not self._running then
		return
	end
	self:_publish()
end

function RoundService:_sendToPlayer(player: Player)
	self:_send(player, self:_snapshot())
end

function RoundService:_setPhase(phase: RoundPhase, durationSeconds: number?)
	self._phase = phase
	if durationSeconds then
		self._endsAt = workspace:GetServerTimeNow() + durationSeconds
	else
		self._endsAt = nil
	end

	self:_publish()
	print(("[RoundService] Phase %s (sequence %d)"):format(phase, self._sequence))
end

-- For the card at the end. Whoever sees one of these happen says so here (RoundTally has
-- the list); outside a round nothing is counted.
function RoundService:RecordFeat(player: Player?, stat: string, amount: number?)
	self._tally:Count(player, stat, amount)
	local onFeat = if self._hooks then self._hooks.onFeat else nil
	if onFeat and player and self._phase == "Active" then
		onFeat(player)
	end
end

-- The same for a number that is only as good as its best try.
function RoundService:RecordBest(player: Player?, stat: string, value: number)
	self._tally:Most(player, stat, value)
end

-- Whether they have been to the end of a round here before, on that side if it matters.
function RoundService:HasPlayed(player: Player, side: ("Kaiju" | "Commander")?): boolean
	return if side then self._tally:HasPlayed(player, side) else self._run:IsVeteran(player.UserId)
end

-- How many metres somebody flew, each time they have been sent flying.
function RoundService:SetFlightCallback(onFlight: (player: Player, metres: number) -> ())
	self._tally:SetFlightCallback(onFlight)
end

-- How many rounds of the run have been played (RunRules).
function RoundService:GetRunDone(): number
	return self._run:GetDone()
end

-- How many rounds in a row they have lost to other players (ComebackRules).
function RoundService:LostInARow(player: Player): number
	return self._run:LostInARow(player.UserId)
end

-- The cards in the lobby read it off the players themselves.
function RoundService:_shareRun()
	for _, player in Players:GetPlayers() do
		local id = player.UserId
		local rival, own, theirs = self._run:RivalOf(id)
		player:SetAttribute(RunRules.MarksAttribute, self._run:MarksOf(id))
		player:SetAttribute(RunRules.VeteranAttribute, self._run:IsVeteran(id))
		player:SetAttribute(RunRules.RivalAttribute, rival)
		player:SetAttribute(
			RunRules.ChampionAttribute,
			if self._run:IsChampion(id) then true else nil
		)
		player:SetAttribute(RunRules.RivalWinsAttribute, if rival then `{own}:{theirs}` else nil)
	end
end

-- Somebody who knows the game from another day (RunBook.Claim).
function RoundService:ClaimPlayed(player: Player)
	if not self._run:IsVeteran(player.UserId) then
		self._run:Claim(player.UserId)
		self:_shareRun()
	end
end

-- Only for trying a late round in Studio (RunTest).
function RoundService:PretendRun(done: number)
	self._run:Pretend(done)
	self:_shareRun()
end

-- Only for trying the end of a round in Studio (RunTest): so many seconds are left of it.
function RoundService:PretendClock(seconds: number)
	if self._phase == "Active" then
		self._endsAt = workspace:GetServerTimeNow() + math.max(1, seconds)
		self:_publish()
	end
end

-- Only for trying the end of a round in Studio (RunTest): it is over, and this was the last
-- blow. The kaiju's player did it to the last city, and a commander to the kaiju.
function RoundService:PretendFinish(kind: string): boolean
	local isCity = FinishRules.Looks.City[kind] ~= nil and FinishRules.Looks.Kaiju[kind] == nil
	if self._phase ~= "Active" or not (isCity or FinishRules.Looks.Kaiju[kind]) then
		return false
	end
	if isCity then
		LastBlow.NoteCity(kind)
		self:_noteCityFinish()
		self:EndRoundEarly("Kaiju", winWords())
		return true
	end
	local commander: Player? = nil
	for id in self._assignedCities do
		commander = commander or Players:GetPlayerByUserId(tonumber(id) or 0)
	end
	local kaiju = KaijuLocator.Character()
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		LastBlow.Strike(humanoid, humanoid.MaxHealth * 10, kind, commander)
	end
	return humanoid ~= nil
end

function RoundService:RecordStructureCollapsed(player: Player?)
	self:RecordFeat(player, "Buildings")
end

function RoundService:RecordKaijuDamage(player: Player?, amount: number)
	if amount > 0 then
		self:RecordFeat(player, "Damage", amount)
	end
end

-- Before anything else is hit: the rest of the city comes down as well.
function RoundService:_noteCityFinish()
	local finish = LastBlow.Get("City")
	if finish and not finish.userId and not FinishRules.IsNobodys("City", finish.kind) then
		finish.userId = self._kaijuUserId
	end
	self._finish = finish
end

function RoundService:RecordCoreDestroyed(killer: Player?)
	if self._phase ~= "Active" then
		return
	end
	-- Whoever gave the last push, a city is the kaiju's.
	local kaiju = if self._kaijuUserId then Players:GetPlayerByUserId(self._kaijuUserId) else nil
	self:RecordFeat(killer or kaiju, "Cities")
	if self._hooks and self._hooks.areAllCoresDestroyed() then
		self:_noteCityFinish()
		self:EndRoundEarly("Kaiju", winWords())
	else
		self:PublishState()
	end
end

-- The heart of the last city standing has been torn out. The round is the kaiju's from this
-- moment, whatever becomes of it, of the clock and of its player, but it goes on until the
-- heart has landed: `bringDown` has the city fall then. False if it is not the last city, or
-- there is nothing to win any more.
function RoundService:HoldWin(bringDown: () -> ()): boolean
	if self._phase ~= "Active" or self._earlyEndWinner or self._held or not self._hooks then
		return false
	end
	local standing = 0
	for _, core in self._hooks.getCoreSnapshots() do
		standing += if core.state ~= "Destroyed" then 1 else 0
	end
	if standing ~= 1 then
		return false
	end
	self._held = { endsAt = os.clock() + HeartRules.LastLimitSeconds, bringDown = bringDown }
	LastBlow.Spare()
	ReplicatedStorage:SetAttribute(HeartRules.LastAttribute, true)
	return true
end

function RoundService:IsWinHeld(): boolean
	return self._held ~= nil
end

function RoundService:_letGo(): Held?
	local held = self._held
	self._held = nil
	ReplicatedStorage:SetAttribute(HeartRules.LastAttribute, nil)
	return held
end

-- It has landed, or it never will. Does nothing if it was not the last city's.
function RoundService:LandHeart()
	local held = self:_letGo()
	if not held or self._phase ~= "Active" then
		return
	end
	local ok, problem = pcall(held.bringDown)
	if not ok then
		warn(`[RoundService] {problem}`)
	end
	if not self._earlyEndWinner then
		-- The city would not fall. It is won all the same.
		LastBlow.NoteCity("Heart")
		self:_noteCityFinish()
		self:EndRoundEarly("Kaiju", winWords())
	end
end

-- `isForfeit` if it is because its kaiju has walked out.
function RoundService:EndRoundEarly(winnerTeam: WinnerTeam, reason: string, isForfeit: boolean?)
	-- Characters load before the phase changes, and the kaiju can leave in between.
	if (self._phase ~= "Active" and not self._starting) or self._earlyEndWinner ~= nil then
		return
	elseif self._held and winnerTeam ~= "Kaiju" then
		-- Too late for that.
		self:LandHeart()
		return
	end
	self._earlyEndWinner = winnerTeam
	self._earlyEndReason = reason
	if isForfeit then
		self._forfeit = RunRules.ForfeitAfter(if self._starting then 0 else self:GetActiveSeconds())
		if self._forfeit == "Void" then
			self._earlyEndWinner = "None"
		end
		if self._kaijuUserId then
			self._quitters[self._kaijuUserId] = true
		end
	end
end

function RoundService:_waitForMinimumPlayers(): boolean
	self._winnerTeam = "None"
	self._winReason = nil
	self:_setPhase("Waiting", nil)

	while self._running and #PlayerReadiness.GetReady() < Config.Round.MinimumPlayers do
		task.wait(0.25)
	end

	return self._running
end

function RoundService:_prepareRoles()
	if not self._hooks then
		return
	end
	local kaijuPlayer, _defenders, candidates, assignedCities, isSoloAiCity =
		self._hooks.onPrepareRound(self._roundNumber)
	self._kaijuUserId = if kaijuPlayer then kaijuPlayer.UserId else nil
	self._kaijuName = if kaijuPlayer then kaijuPlayer.DisplayName else nil
	self._diceCandidates = candidates
	self._assignedCities = assignedCities
	self._isVersus = kaijuPlayer ~= nil and next(assignedCities) ~= nil
	self._isSoloAiCity = isSoloAiCity
end

-- Somebody who arrived after the start has been given a city.
function RoundService:RecordLateDefender(player: Player, cityId: string)
	if self._phase ~= "Active" then
		return
	end
	self._assignedCities[tostring(player.UserId)] = cityId
	self._isVersus = self._kaijuUserId ~= nil
	self._quitters[player.UserId] = nil
	self._isSoloAiCity = false
	self:_publish()
end

-- Somebody is out of it and back in the lobby, so how it ends is not their business.
function RoundService:RecordDefenderLeft(player: Player)
	self._assignedCities[tostring(player.UserId)] = nil
	self._quitters[player.UserId] = true
	self:PublishState()
end

-- How long the round has been going, and how long it has left.
function RoundService:GetActiveSeconds(): (number, number)
	local now = workspace:GetServerTimeNow()
	return math.max(0, now - self._activeStartedAt), math.max(0, (self._endsAt or now) - now)
end

-- Whether somebody who was drawn has gone. People who arrive after the draw do not
-- count: it stands, and there is a way into the round for them once it runs.
function RoundService:_isDrawStale(): boolean
	local drawn = 0
	for _, player in PlayerReadiness.GetReady() do
		if player.UserId == self._kaijuUserId or self._assignedCities[tostring(player.UserId)] then
			drawn += 1
		end
	end
	local expected = if self._kaijuUserId then 1 else 0
	for _ in self._assignedCities do
		expected += 1
	end
	return drawn < expected
end

function RoundService:_secondsLeft(): number
	return (self._endsAt or 0) - workspace:GetServerTimeNow()
end

-- Players join in until the time is up, or until everybody here has.
function RoundService:_gather(): boolean
	local openedAt = os.clock()
	-- How long each player has kept those in line waiting.
	local held = {} :: { [Player]: number }
	self:_setPhase("Countdown", Config.Round.GatherSeconds)
	while self._running and self:_secondsLeft() > 0 do
		local ready = PlayerReadiness.GetReady()
		if #ready < Config.Round.MinimumPlayers then
			return false
		end
		local waiting = false
		for _, player in ready do
			waiting = waiting or not PlayerReadiness.IsBusy(player)
		end
		local busy = false
		for _, player in Players:GetPlayers() do
			if PlayerReadiness.IsBusy(player) then
				held[player] = (held[player] or 0) + if waiting then GATHER_STEP else 0
				busy = busy or held[player] < Config.Round.HoldSeconds
			end
		end
		local isBuilding = self._hooks ~= nil
			and self._hooks.areMapsReady ~= nil
			and not self._hooks.areMapsReady()
		local left = self:_secondsLeft()
		if busy or isBuilding then
			if
				left < Config.Round.ChoosingSeconds - 1
				and (
					isBuilding
					or not waiting
					or os.clock() - openedAt < Config.Round.GatherMaxSeconds
				)
			then
				self:_setPhase("Countdown", Config.Round.ChoosingSeconds)
			end
		elseif PlayerReadiness.IsEverybodyReady() then
			-- With more than one of them there is time to see what the others picked, and to
			-- change your own.
			local allIn = if #ready > 1
				then Config.Round.AllInTogetherSeconds
				else Config.Round.AllInSeconds
			if left > allIn then
				self:_setPhase("Countdown", allIn)
			end
		end
		task.wait(GATHER_STEP)
	end
	return #PlayerReadiness.GetReady() >= Config.Round.MinimumPlayers
end

function RoundService:_draw()
	self:_prepareRoles()
	self._drawn = true
	self:_setPhase("Countdown", Config.Round.RevealSeconds)
end

function RoundService:_runCountdown(): boolean
	self._roundNumber += 1
	self._drawn = false
	self._kaijuUserId, self._kaijuName = nil, nil
	table.clear(self._diceCandidates)
	self._assignedCities = {}
	self._winnerTeam = "None"
	self._winReason = nil
	self._earlyEndWinner = nil
	self._earlyEndReason = nil
	self._forfeit = nil
	self._isTimeUp = false
	self._finish = nil
	LastBlow.Clear()
	table.clear(self._quitters)
	self._stage = "Mobilization"
	self._tally:Clear()

	if not self:_gather() then
		-- Everyone who was going to play has gone. Wait for somebody.
		self._abandoned = true
		return self._running
	end
	self:_draw()
	while self._running and self:_secondsLeft() > 0 do
		if #PlayerReadiness.GetReady() < Config.Round.MinimumPlayers then
			self._abandoned = true
			return self._running
		end
		if self:_isDrawStale() then
			self:_draw()
		end
		task.wait(0.25)
	end

	if #PlayerReadiness.GetReady() < Config.Round.MinimumPlayers then
		-- They left in the very last moment of the countdown.
		self._abandoned = true
	end
	return self._running
end

-- Settles the round if something has already decided it.
function RoundService:_readDecision(): boolean
	if self._earlyEndWinner then
		self._winnerTeam = self._earlyEndWinner
		self._winReason = self._earlyEndReason
		return true
	elseif self._hooks and self._hooks.areAllCoresDestroyed() then
		self._winnerTeam = "Kaiju"
		self._winReason = winWords()
		return true
	end
	return false
end

-- Somebody who only ever walks asks the server for nothing, but is there all the same.
local function noteWalkers()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid and humanoid.MoveDirection.Magnitude > 0.1 then
			PlayerReadiness.NoteAwake(player)
		end
	end
end

function RoundService:_runActive(): boolean
	self._activeStartedAt = workspace:GetServerTimeNow()
	self._stage = "Mobilization"
	self._starting = true
	PlayerReadiness.ClearAwake()
	if self._hooks then
		self._hooks.onActiveStart(self._isSoloAiCity)
	end
	local cities = if self._hooks then #self._hooks.getCoreSnapshots() else 0
	self._tally:Begin()
	self:_setPhase("Active", RoundLength.For(cities))
	self._starting = false

	assert(self._endsAt ~= nil, "Active phase must have an end timestamp")

	local lastHudPush = os.clock()
	-- Asked for again each time, as RunTest can bring it nearer.
	while self._running and (self._held or self:_secondsLeft() > 0) do
		-- Before the result: the last one leaving also decides the round.
		if self._hooks and not self._hooks.hasParticipants() then
			-- Nobody is playing any more. Do not make the next person watch.
			self._abandoned = true
			self:_letGo()
			LastMinute.Set(false)
			self._hooks.onActiveEnd()
			return self._running
		end
		local held = self._held
		if held and os.clock() >= held.endsAt then
			self:LandHeart()
		end
		if self:_readDecision() then
			break
		end
		LastMinute.Set(LastMinute.IsDue(self:_secondsLeft()))
		local elapsed = workspace:GetServerTimeNow() - self._activeStartedAt
		if
			self._stage == "Mobilization"
			and (
				elapsed >= Config.Round.Stage1MobilizationSeconds
				or (self._hooks ~= nil and CoreShield.IsUnderAttack(self._hooks.getCoreSnapshots()))
			)
		then
			self._stage = "Siege"
			self:_publish()
			lastHudPush = os.clock()
		elseif os.clock() - lastHudPush >= 1 then
			self:_publish()
			lastHudPush = os.clock()
			noteWalkers()
		end
		task.wait(0.25)
	end

	-- With the round, however that ended: the next one starts without it.
	LastMinute.Set(false)
	self:_letGo()

	-- A core that fell in the last quarter second still counts.
	if not self:_readDecision() then
		self._isTimeUp = true
		self._winnerTeam = "Defenders"
		self._winReason = if GameMode.IsRuin()
			then "Time ran out! A city still stands!"
			else "Time ran out! A core survived!"
	end
	if self._winnerTeam == "Defenders" and not self._forfeit then
		self._finish = LastBlow.Get("Kaiju")
	elseif self._winnerTeam ~= "Kaiju" then
		self._finish = nil
	end
	if self._hooks and self._hooks.onDecided then
		self._hooks.onDecided(self._winnerTeam)
	end

	return self._running
end

-- Everybody's card, before anybody is shown one. It is for whoever played to the end:
-- somebody who went back to the lobby is not told how it went without them.
function RoundService:_settleTally()
	local sides = {} :: { [Player]: RoundTally.Side }
	local quitter = nil :: Player?
	for _, player in Players:GetPlayers() do
		if player.UserId == self._kaijuUserId and self._forfeit then
			quitter = player
		elseif player.UserId == self._kaijuUserId then
			sides[player] = "Kaiju"
		elseif
			self._assignedCities[tostring(player.UserId)] and not self._quitters[player.UserId]
		then
			sides[player] = "Commander"
		end
	end
	local standing = 0
	for _, core in if self._hooks then self._hooks.getCoreSnapshots() else {} do
		if core.state ~= "Destroyed" then
			standing += 1
		end
	end
	local winner: RoundTally.Side = if self._winnerTeam == "Kaiju" then "Kaiju" else "Commander"
	self._tally:Settle(sides, standing, GameMode.IsRuin(), winner, self._forfeit ~= nil)
	local byId, names = {} :: { [number]: RoundTally.Side }, {} :: { [number]: string }
	for player, side in sides do
		byId[player.UserId], names[player.UserId] = side, player.DisplayName
	end
	if quitter then
		names[quitter.UserId] = quitter.DisplayName
	end
	-- One who went back to the lobby is a quitter. One who left the server still has a city.
	local isBroken = next(self._quitters) ~= nil
	for id in self._assignedCities do
		if not Players:GetPlayerByUserId(tonumber(id) or 0) then
			isBroken = true
		end
	end
	self._run:Finish({
		sides = byId,
		names = names,
		winner = winner,
		quitter = if quitter then quitter.UserId else nil,
		isVoid = self._forfeit == "Void",
		-- What it was is still on the board until everybody is back in the lobby.
		counts = not self._forfeit and RunRules.Counts(self._run:GetDone(), RoundTwist.Kind()),
		isBroken = isBroken,
		isVersus = self._isVersus,
	})
	self:_shareRun()
	self._sides = sides
	for player in sides do
		PlayerReadiness.Expect(player)
	end
end

-- Whoever has pressed nothing is in the next round, on the side they had.
function RoundService:_goOn()
	local sides = {} :: { [Player]: GoOn.Side }
	for _, player in PlayerReadiness.TakeExpected() do
		sides[player] = self._sides[player]
	end
	-- They are nobody's business any more, whether they have gone or not.
	self._sides = {}
	if next(sides) and self._hooks and self._hooks.onGoOn then
		self._hooks.onGoOn(sides)
	end
end

function RoundService:_runResults(): boolean
	PlayerReadiness.ClearDone()
	self:_settleTally()
	local finale = RoundLength.Finale(self._winnerTeam)
	self:_setPhase("Results", Config.Round.ResultsSeconds - Config.Round.FinaleSeconds + finale)
	local endsAt = self._endsAt
	assert(endsAt ~= nil, "Results phase must have an end timestamp")
	-- Nothing can be damaged now, but everyone gets to see how it ended before
	-- they are returned to the command deck.
	task.wait(finale)
	if self._hooks then
		self._hooks.onActiveEnd()
	end

	-- Nobody is kept waiting once everybody has seen it.
	while
		self._running
		and workspace:GetServerTimeNow() < endsAt
		and not PlayerReadiness.IsEverybodyDone()
	do
		task.wait(0.25)
	end
	self:_goOn()

	return self._running
end

-- Whether the sides are drawn, so that nobody can drop out quietly any more.
function RoundService:IsDrawn(): boolean
	return self._phase == "Countdown" and self._drawn
end

function RoundService:_runLoop()
	while self._running do
		if not self:_waitForMinimumPlayers() then
			break
		end
		self._abandoned = false
		if not self:_runCountdown() then
			break
		end
		if self._abandoned then
			if self._hooks and self._hooks.onAbandoned then
				self._hooks.onAbandoned()
			end
			continue
		end
		if not self:_runActive() then
			break
		end
		if self._abandoned then
			continue
		end
		if not self:_runResults() then
			break
		end
	end
end

function RoundService:GetPhase(): RoundPhase
	return self._phase
end

function RoundService:GetStage(): string?
	return self._stage
end

function RoundService:Start()
	if self._running then
		return
	end

	self._running = true
	self._tally:Start()
	self._playerAddedConnection = Players.PlayerAdded:Connect(function(player)
		self._run:Join(player.UserId)
		self:_shareRun()
		self:_sendToPlayer(player)
	end)
	self._playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		self._run:Leave(player.UserId)
		self:_shareRun()
		-- They may be back in the lobby before it is over, and then it ends without them. If they
		-- join in again they have a part in it again (RecordLateDefender).
		if
			(self._phase == "Active" or self._starting)
			and self._assignedCities[tostring(player.UserId)]
		then
			self._quitters[player.UserId] = true
		end
	end)

	for _, player in Players:GetPlayers() do
		self._run:Join(player.UserId)
		self:_sendToPlayer(player)
	end
	self:_shareRun()

	task.spawn(function()
		self:_runLoop()
	end)
end

function RoundService:Stop()
	self._running = false
	self._tally:Stop()

	if self._playerAddedConnection then
		self._playerAddedConnection:Disconnect()
		self._playerAddedConnection = nil
	end
	if self._playerRemovingConnection then
		self._playerRemovingConnection:Disconnect()
		self._playerRemovingConnection = nil
	end
end

return RoundService
