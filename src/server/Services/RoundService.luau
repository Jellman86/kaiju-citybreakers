--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerReadiness = require(script.Parent.PlayerReadiness)
local Types = require(ReplicatedStorage.Shared.Types)

type RoundPhase = Types.RoundPhase
type RoundStage = Types.RoundStage
type RoundSnapshot = Types.RoundSnapshot
type WinnerTeam = Types.WinnerTeam

export type RoundHooks = {
	onPrepareRound: (
		roundNumber: number
	) -> (Player?, { Player }, { string }, { [string]: string }, boolean),
	onActiveStart: (isSoloAiCity: boolean) -> (),
	-- The round has a winner, before anybody is told.
	onDecided: ((winner: WinnerTeam) -> ())?,
	onActiveEnd: () -> (),
	getCoreSnapshots: () -> { Types.CoreSnapshot },
	areAllCoresDestroyed: () -> boolean,
	-- Whether anybody is still playing, as opposed to watching.
	hasParticipants: () -> boolean,
	getKaijuHealth: () -> (number?, number?),
	getKaijuKind: (() -> string)?,
	getNotice: (() -> string?)?,
	onSnapshotPublished: ((snapshot: RoundSnapshot) -> ())?,
}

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
	self._redraws = 0
	self._winnerTeam = "None" :: WinnerTeam
	self._winReason = nil :: string?
	self._earlyEndReason = nil :: string?
	self._earlyEndWinner = nil :: WinnerTeam?
	self._kaijuUserId = nil :: number?
	self._kaijuName = nil :: string?
	self._isSoloAiCity = false
	self._diceCandidates = {} :: { string }
	self._assignedCities = {} :: { [string]: string }
	self._collapsesByUserId = {} :: { [number]: number }
	self._damageByUserId = {} :: { [number]: number }
	self._coresDestroyedByUserId = {} :: { [number]: number }
	self._playerNames = {} :: { [number]: string }
	self._running = false
	self._abandoned = false
	self._starting = false
	self._reader = nil :: Player?
	self._playerAddedConnection = nil :: RBXScriptConnection?

	return self
end

function RoundService:SetHooks(hooks: RoundHooks)
	self._hooks = hooks
end

function RoundService:_buildMvpCallouts(): { [string]: string }
	local callouts = {} :: { [string]: string }

	local topWreckerId: number? = nil
	local topWreckerCount = 0
	for userId, count in self._collapsesByUserId do
		if count > topWreckerCount then
			topWreckerCount = count
			topWreckerId = userId
		end
	end
	if topWreckerId then
		local unit = if topWreckerCount == 1 then "building" else "buildings"
		callouts.TopWrecker =
			`{self._playerNames[topWreckerId] or "Kaiju"} ({topWreckerCount} {unit})`
	end

	local topDamagerId: number? = nil
	local topDamage = 0
	for userId, amount in self._damageByUserId do
		if amount > topDamage then
			topDamage = amount
			topDamagerId = userId
		end
	end
	if topDamagerId then
		callouts.TopDefender =
			`{self._playerNames[topDamagerId] or "Commander"} ({math.round(topDamage)} dmg)`
	end

	local topBreakerId: number? = nil
	local topCores = 0
	for userId, count in self._coresDestroyedByUserId do
		if count > topCores then
			topCores = count
			topBreakerId = userId
		end
	end
	if topBreakerId then
		local coreWord = if topCores == 1 then "core" else "cores"
		callouts.CoreBreaker =
			`{self._playerNames[topBreakerId] or "Kaiju"} ({topCores} {coreWord})`
	end

	return callouts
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
		kaijuUserId = self._kaijuUserId,
		kaijuName = self._kaijuName,
		kaijuKind = if self._hooks and self._hooks.getKaijuKind
			then self._hooks.getKaijuKind()
			else nil,
		kaijuHealth = kaijuHealth,
		kaijuMaxHealth = kaijuMaxHealth,
		isSoloAiCity = self._isSoloAiCity,
		diceCandidates = self._diceCandidates,
		assignedCities = self._assignedCities,
		coreSnapshots = coreSnapshots,
		notice = if self._phase == "Results"
				and self._hooks
				and self._hooks.getNotice
			then self._hooks.getNotice()
			else nil,
		mvpCallouts = if self._phase == "Results" then self:_buildMvpCallouts() else nil,
	}
end

function RoundService:_publish()
	self._sequence += 1
	local snapshot = self:_snapshot()
	self._roundStateRemote:FireAllClients(snapshot)
	if self._hooks and self._hooks.onSnapshotPublished then
		self._hooks.onSnapshotPublished(snapshot)
	end
end

function RoundService:PublishState()
	if not self._running then
		return
	end
	self:_publish()
end

function RoundService:_sendToPlayer(player: Player)
	self._roundStateRemote:FireClient(player, self:_snapshot())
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

function RoundService:_clearStats()
	table.clear(self._collapsesByUserId)
	table.clear(self._damageByUserId)
	table.clear(self._coresDestroyedByUserId)
	table.clear(self._playerNames)
	for _, player in Players:GetPlayers() do
		self._playerNames[player.UserId] = player.DisplayName
	end
end

function RoundService:RecordStructureCollapsed(player: Player?)
	if not player or self._phase ~= "Active" then
		return
	end
	self._playerNames[player.UserId] = player.DisplayName
	self._collapsesByUserId[player.UserId] = (self._collapsesByUserId[player.UserId] or 0) + 1
end

function RoundService:RecordKaijuDamage(player: Player?, amount: number)
	if not player or self._phase ~= "Active" or amount <= 0 then
		return
	end
	self._playerNames[player.UserId] = player.DisplayName
	self._damageByUserId[player.UserId] = (self._damageByUserId[player.UserId] or 0) + amount
end

function RoundService:RecordCoreDestroyed(killer: Player?)
	if self._phase ~= "Active" then
		return
	end
	if killer then
		self._playerNames[killer.UserId] = killer.DisplayName
		self._coresDestroyedByUserId[killer.UserId] = (
			self._coresDestroyedByUserId[killer.UserId] or 0
		) + 1
	end
	if self._hooks and self._hooks.areAllCoresDestroyed() then
		self:EndRoundEarly("Kaiju", "Every core is down!")
	else
		self:PublishState()
	end
end

function RoundService:EndRoundEarly(winnerTeam: WinnerTeam, reason: string)
	-- Characters load before the phase changes, and the kaiju can leave in between.
	if (self._phase ~= "Active" and not self._starting) or self._earlyEndWinner ~= nil then
		return
	end
	self._earlyEndWinner = winnerTeam
	self._earlyEndReason = reason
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
	self._isSoloAiCity = isSoloAiCity
end

-- Whether the draw goes against what somebody has since asked for: the one drawn
-- as the kaiju would rather defend, or nobody was drawn and now somebody is willing.
function RoundService:_isDrawUnwanted(): boolean
	local kaiju = if self._kaijuUserId then Players:GetPlayerByUserId(self._kaijuUserId) else nil
	if kaiju then
		return kaiju:GetAttribute("KaijuOptOut") == true
	end
	for _, player in PlayerReadiness.GetReady() do
		if player:GetAttribute("KaijuOptOut") ~= true then
			return true
		end
	end
	return false
end

-- Someone playing alone can change sides during the countdown. With others in
-- the server a draw that suits everybody in it stands, so nobody can reroll it.
function RoundService:RedrawRoles()
	if self._phase ~= "Countdown" then
		return
	end
	local alone = #Players:GetPlayers() == 1
	if not alone and not self:_isDrawUnwanted() then
		return
	end
	self:_prepareRoles()
	-- The time already waited is not started again, only topped up, and not for
	-- ever: hopping between the pads must not keep the others waiting.
	local left = (self._endsAt or 0) - workspace:GetServerTimeNow()
	local least = if alone then Config.Round.SoloRedrawSeconds else Config.Round.CountdownSeconds
	self._redraws += 1
	if not alone and self._redraws > Config.Round.SharedRedraws then
		least = 1
	end
	self:_setPhase("Countdown", math.max(left, least))
end

-- Somebody who arrived after the start has been given a city.
function RoundService:RecordLateDefender(player: Player, cityId: string)
	if self._phase ~= "Active" then
		return
	end
	self._assignedCities[tostring(player.UserId)] = cityId
	self._playerNames[player.UserId] = player.DisplayName
	self._isSoloAiCity = false
	self:_publish()
end

-- How long the round has been going, and how long it has left.
function RoundService:GetActiveSeconds(): (number, number)
	local now = workspace:GetServerTimeNow()
	return math.max(0, now - self._activeStartedAt), math.max(0, (self._endsAt or now) - now)
end

-- Nobody else is waiting for someone who plays alone, so the round waits while
-- they read how to play.
function RoundService:SetReading(player: Player, reading: boolean)
	self._reader = if reading then player elseif self._reader == player then nil else self._reader
end

function RoundService:_waitForReader()
	local reader = self._reader
	if not reader or reader.Parent ~= Players or #Players:GetPlayers() ~= 1 then
		return
	end
	local left = (self._endsAt or 0) - workspace:GetServerTimeNow()
	if left < Config.Round.ReadingSeconds / 2 then
		self:_setPhase("Countdown", Config.Round.ReadingSeconds)
	end
end

-- Someone playing alone can skip the rest of the countdown.
function RoundService:StartNow()
	if self._phase ~= "Countdown" or #Players:GetPlayers() ~= 1 then
		return
	end
	local soon = workspace:GetServerTimeNow() + 0.6
	if self._endsAt and self._endsAt > soon then
		self._endsAt = soon
		self:_publish()
	end
end

-- Whether people have come or gone in a way that spoils the draw: the kaiju left,
-- a commander left their city empty, or somebody arrived in time to take part.
function RoundService:_isDrawStale(): boolean
	local defenders, newcomers, present = 0, 0, 0
	local kaijuPresent = false
	for _, player in PlayerReadiness.GetReady() do
		present += 1
		if player.UserId == self._kaijuUserId then
			kaijuPresent = true
		elseif self._assignedCities[tostring(player.UserId)] then
			defenders += 1
		else
			newcomers += 1
		end
	end
	if present == 0 then
		return false
	end
	local expected = 0
	for _ in self._assignedCities do
		expected += 1
	end
	return (self._kaijuUserId ~= nil and not kaijuPresent)
		or defenders < expected
		or (newcomers > 0 and defenders < Config.Round.MaxDefenders)
end

function RoundService:_runCountdown(): boolean
	self._roundNumber += 1
	self._redraws = 0
	self._winnerTeam = "None"
	self._winReason = nil
	self._earlyEndWinner = nil
	self._earlyEndReason = nil
	self._stage = "Mobilization"
	self:_clearStats()

	self:_prepareRoles()
	self:_setPhase(
		"Countdown",
		if #Players:GetPlayers() == 1
			then Config.Round.SoloCountdownSeconds
			elseif self._roundNumber == 1 then Config.Round.FirstCountdownSeconds
			else Config.Round.CountdownSeconds
	)

	-- Read the deadline each time: a solo player switching sides restarts it.
	while self._running and workspace:GetServerTimeNow() < (self._endsAt or 0) do
		if #PlayerReadiness.GetReady() < Config.Round.MinimumPlayers then
			-- Everyone who was going to play has gone. Wait for somebody.
			self._abandoned = true
			return self._running
		end
		self:_waitForReader()
		if self:_isDrawStale() then
			self:_prepareRoles()
			self:_setPhase("Countdown", Config.Round.CountdownSeconds)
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
		self._winReason = "Every core is down!"
		return true
	end
	return false
end

function RoundService:_runActive(): boolean
	self._activeStartedAt = workspace:GetServerTimeNow()
	self._stage = "Mobilization"
	self._starting = true
	if self._hooks then
		self._hooks.onActiveStart(self._isSoloAiCity)
	end
	self:_setPhase("Active", Config.Round.ActiveSeconds)
	self._starting = false

	local endsAt = self._endsAt
	assert(endsAt ~= nil, "Active phase must have an end timestamp")

	local lastHudPush = os.clock()
	while self._running and workspace:GetServerTimeNow() < endsAt do
		-- Before the result: the last one leaving also decides the round.
		if self._hooks and not self._hooks.hasParticipants() then
			-- Nobody is playing any more. Do not make the next person watch.
			self._abandoned = true
			self._hooks.onActiveEnd()
			return self._running
		end
		if self:_readDecision() then
			break
		end
		local elapsed = workspace:GetServerTimeNow() - self._activeStartedAt
		if self._stage == "Mobilization" and elapsed >= Config.Round.Stage1MobilizationSeconds then
			self._stage = "Siege"
			self:_publish()
			lastHudPush = os.clock()
		elseif os.clock() - lastHudPush >= 1 then
			self:_publish()
			lastHudPush = os.clock()
		end
		task.wait(0.25)
	end

	-- A core that fell in the last quarter second still counts.
	if self._winnerTeam == "None" and not self:_readDecision() then
		self._winnerTeam = "Defenders"
		self._winReason = "Time ran out! A core survived!"
	end
	if self._hooks and self._hooks.onDecided then
		self._hooks.onDecided(self._winnerTeam)
	end

	return self._running
end

function RoundService:_runResults(): boolean
	self:_setPhase("Results", Config.Round.ResultsSeconds)
	local endsAt = self._endsAt
	assert(endsAt ~= nil, "Results phase must have an end timestamp")
	-- Nothing can be damaged now, but everyone gets to see how it ended before
	-- they are returned to the command deck.
	task.wait(Config.Round.FinaleSeconds)
	if self._hooks then
		self._hooks.onActiveEnd()
	end

	while self._running and workspace:GetServerTimeNow() < endsAt do
		task.wait(0.25)
	end

	return self._running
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
	self._playerAddedConnection = Players.PlayerAdded:Connect(function(player)
		self._playerNames[player.UserId] = player.DisplayName
		self:_sendToPlayer(player)
	end)

	for _, player in Players:GetPlayers() do
		self._playerNames[player.UserId] = player.DisplayName
		self:_sendToPlayer(player)
	end

	task.spawn(function()
		self:_runLoop()
	end)
end

function RoundService:Stop()
	self._running = false

	if self._playerAddedConnection then
		self._playerAddedConnection:Disconnect()
		self._playerAddedConnection = nil
	end
end

return RoundService
