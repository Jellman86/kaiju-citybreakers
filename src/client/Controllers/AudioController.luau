--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local DeepWater = require(script.Parent.Parent.World.DeepWater)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SoundBeds = require(script.Parent.Parent.Effects.SoundBeds)
local SoundRules = require(ReplicatedStorage.Shared.SoundRules)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- Owns the master output, the music that follows the fight, what the place round the camera
-- sounds like, and the short pieces that mark a moment. What is on when is decided by
-- SoundRules, and which recordings those are is in SoundBeds.
--
--   listener > muffler > master > limiter > output
--   music, places, short pieces and sounds without a place > master
local AudioController = {}
AudioController.__index = AudioController

local LOOK_SECONDS = 0.3
-- How fast music goes down for something else and comes back, in shares a second.
local DOWN, UP = 4, 0.7
local CUE_FADE = 0.35
local MUFFLE_SECONDS = 0.5
local CALL_NEAREST, CALL_FURTHEST = 90, 260
local CUES_AFTER = 5

local player = Players.LocalPlayer
local random = Random.new()

-- Two recordings at most: one coming up while the last goes down.
type Channel = {
	pieces: { [string]: SoundBeds.Piece },
	bus: AudioFader,
	seconds: number,
	fade: SoundRules.Fade,
	players: { [string]: AudioPlayer },
	-- Where each was when it was last put away.
	places: { [string]: number },
	duck: number,
}

local function newFader(name: string, into: Instance): AudioFader
	local fader = Instance.new("AudioFader")
	fader.Name = name
	fader.Parent = SoundService
	local wire = Instance.new("Wire")
	wire.SourceInstance = fader
	wire.TargetInstance = into
	wire.Parent = into
	return fader
end

local function newChannel(
	pieces: { [string]: SoundBeds.Piece },
	bus: AudioFader,
	seconds: number
): Channel
	return {
		pieces = pieces,
		bus = bus,
		seconds = seconds,
		fade = SoundRules.NewFade(),
		players = {},
		places = {},
		duck = 1,
	}
end

local function sound(channel: Channel, name: string?, level: number)
	local piece = if name then channel.pieces[name] else nil
	if not name or not piece then
		return
	end
	local source = channel.players[name]
	if not source then
		source = Sfx.Bed(piece.asset, channel.bus, piece.speed)
		source.Name = name
		channel.players[name] = source
	end
	source.Volume = SoundRules.VolumeFor(piece.measured, piece.wanted) * level
	if not source.IsPlaying and source.IsReady then
		source.TimePosition = channel.places[name] or 0
		source:Play()
	end
end

local function put(channel: Channel, name: string)
	local source = channel.players[name]
	channel.players[name] = nil
	channel.places[name] = if channel.pieces[name].restarts then 0 else source.TimePosition
	source:Destroy()
end

-- True while something about it is changing.
local function stepChannel(channel: Channel, wanted: string?, duck: number, dt: number): boolean
	local fade = SoundRules.Fade(channel.fade, wanted, dt, channel.seconds)
	channel.fade = fade
	local up, down = SoundRules.Levels(fade)
	sound(channel, fade.on, up)
	sound(channel, fade.off, down)
	for name in channel.players do
		if name ~= fade.on and name ~= fade.off then
			put(channel, name)
		end
	end
	if channel.duck ~= duck then
		channel.duck =
			SoundRules.Toward(channel.duck, duck, (if duck < channel.duck then DOWN else UP) * dt)
		channel.bus.Volume = channel.duck
	end
	return fade.share < 1 or channel.duck ~= duck
end

function AudioController.new(roundController: any, destructionStateRemote: RemoteEvent)
	local self = setmetatable({}, AudioController)
	local now = os.clock()
	self._roundController = roundController
	self._destructionStateRemote = destructionStateRemote
	self._output = nil :: AudioDeviceOutput?
	self._fader = nil :: AudioFader?
	self._listener = nil :: AudioListener?
	self._muffler = nil :: AudioFilter?
	self._made = {} :: { Instance }
	self._music = nil :: Channel?
	self._places = nil :: Channel?
	self._cues = {} :: { [string]: AudioPlayer }
	self._cue = nil :: SoundRules.Playing?
	self._hasBegun = false
	self._track = SoundRules.NewFollow("Lobby", now)
	self._bed = nil :: SoundRules.Follow?
	self._region = ""
	self._wild = nil :: string?
	self._callAt = 0
	self._muffled = 0
	self._muffleTo = 0
	self._moment = { phase = "", fallen = 0 } :: SoundRules.Moment
	self._fallen = {} :: { [string]: boolean }
	-- The buildings the cores are in.
	self._cores = {} :: { [string]: boolean }
	for _, definition in CityCoreContract.CityOrder do
		self._cores[definition.fallbackStructureId] = true
	end
	self._row = { step = 0, at = -math.huge } :: SoundRules.Row
	self._lookedAt = 0
	self._steppedAt = 0
	self._isChanging = false
	-- Put on by hand in Studio.
	self._held = {} :: { [string]: string }
	self._unsubscribe = nil :: (() -> ())?
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function AudioController:_syncVolume()
	local raw = player:GetAttribute("SfxVolume")
	local volume = if type(raw) == "number" then math.clamp(raw, 0, 1) else 1
	if self._fader then
		self._fader.Volume = volume
	end
end

local function standing(position: Vector3): Vector3
	local character = player.Character
	local root = character and character.PrimaryPart
	return if root then root.Position else position
end

-- What the music goes by. Whoever is not the kaiju hears no more of where it is than the
-- commanders have been told.
function AudioController:_fight(snapshot: Types.RoundSnapshot, eye: Vector3): SoundRules.Fight
	local isKaiju = PlayerRole.IsKaiju(player)
	local isInLobby = LobbyContract.IsInLobby(player)
	local kaijuAt: Vector3? = nil
	if isKaiju then
		kaijuAt = standing(eye)
	else
		local report = KaijuIntel.Read()
		if
			report
			and (
				report.spotted
				or workspace:GetServerTimeNow() - report.seenAt < KaijuIntel.LingerSeconds
			)
		then
			kaijuAt = report.position
		end
	end
	local cities = {} :: { SoundRules.Standing }
	for _, core in snapshot.coreSnapshots or {} do
		local city = WorldPlan.CityById(core.cityId)
		if city and core.state ~= "Destroyed" and core.maxHealth > 0 then
			table.insert(cities, {
				center = city.center,
				radius = city.radius,
				share = core.health / core.maxHealth,
			})
		end
	end
	local health, most = snapshot.kaijuHealth, snapshot.kaijuMaxHealth
	return {
		phase = snapshot.phase,
		isInLobby = isInLobby,
		kaijuAt = kaijuAt,
		kaijuShare = if health and most and most > 0 then health / most else nil,
		commanderAt = if isKaiju or PlayerRole.IsSpectator(player) then nil else standing(eye),
		secondsLeft = if snapshot.endsAt
			then self._roundController:GetRemainingSeconds()
			else math.huge,
		isLastStand = LastStandRules.IsOn(),
		cities = cities,
	}
end

function AudioController:_whereabouts(eye: Vector3): (SoundRules.Whereabouts, boolean)
	local region = WorldPlan.RegionAt(eye.X).id
	local isInCity, hasFallen, hasAir = false, false, true
	if region == WorldPlan.Moon.id then
		local cityId = MoonRules.DomeAt(eye)
		if cityId then
			isInCity = true
			hasFallen = self._fallen[cityId] == true
			hasAir = DeepWater.FloodedFor(cityId) == nil
		end
	else
		local isUnderGlass = region == WorldPlan.Deep.id
		for _, city in WorldPlan.CitiesOf(region) do
			local reach = if isUnderGlass then WorldPlan.DomeRadius else city.radius * 1.08
			if ((eye - city.center) * Vector3.new(1, 0, 1)).Magnitude < reach then
				isInCity = true
				hasFallen = self._fallen[city.cityId] == true
				hasAir = not isUnderGlass or DeepWater.IsDry(eye)
				break
			end
		end
	end
	self._wild = SoundRules.PlaceAt(WorldPlan.WildPlaces :: any, eye, self._wild)
	local land = WorldPlan.BaseHeight(eye.X, eye.Z)
	return {
		region = region,
		isInCity = isInCity,
		hasFallen = hasFallen,
		hasAir = hasAir,
		place = self._wild,
		inland = WorldPlan.CoastDistance(eye.X, eye.Z),
		land = land,
		above = eye.Y - math.max(land, 0),
		woods = WorldPlan.Woods(eye.X, eye.Z),
		isNight = RoundTwist.Is(RoundTwist.Night),
	},
		hasAir
end

-- Now and then something calls, somewhere round about.
function AudioController:_call(bed: string, eye: Vector3, now: number)
	local piece = SoundBeds.Places[bed]
	local calls, every = piece.calls, piece.every
	if not calls or not every then
		return
	end
	if now >= self._callAt then
		self._callAt = now + random:NextNumber(every.Min, every.Max)
		local heading = random:NextNumber(0, math.pi * 2)
		local away = random:NextNumber(CALL_NEAREST, CALL_FURTHEST)
		Sfx.Play(
			calls[random:NextInteger(1, #calls)],
			eye
				+ Vector3.new(
					math.cos(heading) * away,
					random:NextNumber(-20, 50),
					math.sin(heading) * away
				)
		)
	end
end

function AudioController:_look(now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local snapshot = self._roundController:GetSnapshot()
	if snapshot then
		local wish = SoundRules.TrackFor(self:_fight(snapshot, eye), self._track.at)
		local settle, least = SoundRules.Patience(self._track.at, wish)
		self._track = SoundRules.Follow(self._track, wish, now, settle, least)
	end

	local at, hasAir = self:_whereabouts(eye)
	local wish = SoundRules.BedFor(at)
	local bed = self._bed
	if not bed or at.region ~= self._region then
		-- Another map altogether: nothing to wait for.
		bed = SoundRules.NewFollow(wish, now)
		self._region = at.region
	else
		bed = SoundRules.Follow(bed, wish, now, SoundRules.BedSettle, SoundRules.BedLeast)
	end
	if not self._bed or bed.at ~= self._bed.at then
		local every = SoundBeds.Places[bed.at].every
		self._callAt = if every then now + random:NextNumber(3, every.Max) else math.huge
	end
	self._bed = bed
	self:_call(self._held.Place or bed.at, eye, now)
	self._muffleTo = SoundRules.Muffled(at.region, at.isInCity, hasAir)
	if RunService:IsStudio() then
		SoundService:SetAttribute("SoundsPlaying", self:_count())
		SoundService:SetAttribute("Hearing", `{self._track.at} / {bed.at}`)
	end
end

function AudioController:_count(): number
	local count = Sfx.Count()
	for _, channel in { self._music, self._places } :: { Channel } do
		for _ in channel.players do
			count += 1
		end
	end
	for _, source in self._cues do
		count += if source.IsPlaying then 1 else 0
	end
	return count
end

-- True while one of them can be heard.
function AudioController:_stepCues(now: number, dt: number): boolean
	local cue = self._cue
	if cue and now >= cue.endsAt then
		cue = nil
		self._cue = nil
	end
	local isBusy = cue ~= nil
	for name, source in self._cues do
		if cue and cue.cue == name and now >= cue.startsAt then
			local piece = SoundBeds.Cues[name]
			if not self._hasBegun and source.IsReady then
				self._hasBegun = true
				source.Volume = SoundRules.VolumeFor(piece.measured, piece.wanted)
				source.TimePosition = 0
				source:Play()
			end
		elseif source.IsPlaying then
			isBusy = true
			local piece = SoundBeds.Cues[name]
			local loud = SoundRules.VolumeFor(piece.measured, piece.wanted)
			source.Volume = math.max(0, source.Volume - loud * dt / CUE_FADE)
			if source.Volume <= 0 then
				source:Stop()
			end
		end
	end
	return isBusy
end

function AudioController:_step()
	local now = os.clock()
	local music, places = self._music, self._places
	if not music or not places then
		return
	end
	if now - self._lookedAt >= LOOK_SECONDS then
		self._lookedAt = now
		self:_look(now)
	elseif not self._isChanging then
		-- Everything is as it was.
		return
	end
	-- After a rest it goes on from now, not from when it stopped.
	local dt = math.min(now - self._steppedAt, 0.1)
	self._steppedAt = now
	local isCue = self:_stepCues(now, dt)
	local forMusic, forPlaces = SoundRules.Duck(self._cue, Sfx.HushedUntil(), now)
	local isMusic = stepChannel(music, self._held.Music or self._track.at, forMusic, dt)
	local bed = self._bed
	local isPlace =
		stepChannel(places, self._held.Place or (if bed then bed.at else nil), forPlaces, dt)
	local muffler = self._muffler
	local isMuffling = self._muffled ~= self._muffleTo
	if muffler and isMuffling then
		self._muffled = SoundRules.Toward(self._muffled, self._muffleTo, dt / MUFFLE_SECONDS)
		muffler.Frequency = SoundRules.Cutoff(self._muffled)
		muffler.Bypass = self._muffled <= 0
	end
	self._isChanging = isCue or isMusic or isPlace or isMuffling
end

function AudioController:_takeCue(cue: SoundRules.Cue)
	local before = self._cue
	local taken = SoundRules.TakeCue(before, cue, os.clock())
	if taken ~= before then
		self._cue = taken
		self._hasBegun = false
		self._isChanging = true
	end
end

function AudioController:_applyRound(snapshot: Types.RoundSnapshot)
	local fallen = 0
	local lastPosition: Vector3? = nil
	local cities = {} :: { [string]: boolean }
	for _, core in snapshot.coreSnapshots or {} do
		if core.state == "Destroyed" then
			fallen += 1
			cities[core.cityId] = true
			if not self._fallen[core.cityId] then
				lastPosition = core.position
			end
		end
	end
	local before = self._moment
	local card = snapshot.card
	local moment: SoundRules.Moment = {
		phase = snapshot.phase,
		fallen = fallen,
		winner = snapshot.winnerTeam,
		side = if card then card.side else nil,
	}
	self._moment = moment
	self._fallen = cities
	if before.phase ~= "" and fallen > before.fallen then
		Sfx.Play("CoreDestroyed", lastPosition)
	end
	local cue = SoundRules.CueFor(before, moment)
	-- Whoever has a card has played, even if they are back in the lobby already.
	if cue and (moment.side or not LobbyContract.IsInLobby(player)) then
		self:_takeCue(cue)
	end
end

-- Every blow on the core of a city, for whoever is near enough to hear it.
function AudioController:_applyDestruction(event: Types.DestructionEvent)
	if
		event.attackType == "Beam"
		or event.state == "Destroyed"
		or not self._cores[event.structureId]
		or GameMode.IsRuin()
	then
		return
	end
	self._row = SoundRules.NextInRow(self._row, os.clock())
	local loud, size = SoundRules.RowWeight(self._row)
	Sfx.Play("CoreHit", event.position, loud, size)
end

-- In Studio only: SoundService's attribute Listen plays anything by its name, as in
-- "Slam", "Music:Final", "Cue:Won" or "Place:Reef". Empty lets go of it again.
function AudioController:_listen()
	local wanted = SoundService:GetAttribute("Listen")
	self._held = {}
	if type(wanted) ~= "string" or wanted == "" then
		return
	end
	local parts = string.split(wanted, ":")
	local kind, name = parts[1], parts[2]
	if kind == "Music" and SoundBeds.Music[name] or kind == "Place" and SoundBeds.Places[name] then
		self._held[kind] = name
		self._callAt = 0
	elseif kind == "Cue" and SoundBeds.Cues[name] then
		self:_takeCue(name :: SoundRules.Cue)
	elseif Sfx.Definitions[kind] then
		local camera = workspace.CurrentCamera
		Sfx.Play(kind, (camera.CFrame * CFrame.new(0, 0, -60)).Position)
	end
	SoundService:SetAttribute("Listen", if next(self._held) then wanted else "")
end

function AudioController:Start()
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "CitybreakersAudioOutput"
	output.Parent = SoundService

	-- Stops several explosions at once from clipping. It keeps a little below full, because
	-- what comes out in between two samples can be higher than either.
	local limiter = Instance.new("AudioLimiter")
	limiter.MaxLevel = -1
	limiter.Parent = SoundService

	local fader = newFader("CitybreakersMasterFader", limiter)

	local listener = Instance.new("AudioListener")
	listener.Name = "CitybreakersListener"
	listener.Parent = workspace.CurrentCamera or SoundService

	-- Where there is no air to carry it, everything in the world goes through this.
	local muffler = Instance.new("AudioFilter")
	muffler.Name = "CitybreakersMuffler"
	muffler.FilterType = Enum.AudioFilterType.Lowpass12dB
	muffler.Q = 0.707
	muffler.Frequency = SoundRules.Cutoff(0)
	muffler.Bypass = true
	muffler.Parent = SoundService

	for _, link in { { listener, muffler }, { muffler, fader }, { limiter, output } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance = link[1]
		wire.TargetInstance = link[2]
		wire.Parent = link[2]
	end
	self._output = output
	self._fader = fader
	self._listener = listener
	self._muffler = muffler
	local music = newFader("CitybreakersMusicFader", fader)
	local places = newFader("CitybreakersPlacesFader", fader)
	local cues = newFader("CitybreakersCueFader", fader)
	self._made = { cues, places, music, listener, muffler, fader, limiter, output }
	self._music = newChannel(SoundBeds.Music, music, SoundRules.TrackSeconds)
	self._places = newChannel(SoundBeds.Places, places, SoundRules.BedSeconds)

	-- SoundService.DefaultListenerLocation is None in default.project.json: scripts
	-- may not write it, and a second listener would double every 3D sound.
	table.insert(
		self._connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if self._listener and workspace.CurrentCamera then
				self._listener.Parent = workspace.CurrentCamera
			end
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("SfxVolume"):Connect(function()
			self:_syncVolume()
		end)
	)
	self:_syncVolume()

	Sfx.SetMaster(fader)
	Sfx.SetMoments(function(cue)
		if not LobbyContract.IsInLobby(player) then
			self:_takeCue(cue)
		end
	end)
	-- Long ones last, and only those every round needs. Places are fetched on the way in.
	Sfx.Preload({
		SoundBeds.Music.Calm.asset,
		SoundBeds.Music.Tense.asset,
		SoundBeds.Music.Final.asset,
	})
	task.delay(CUES_AFTER, function()
		if not self._fader then
			return
		end
		for name, piece in SoundBeds.Cues do
			local source = Sfx.Bed(piece.asset, cues, piece.speed, true)
			source.Name = name
			self._cues[name] = source
		end
	end)

	self._unsubscribe = self._roundController:OnChanged(function(snapshot)
		self:_applyRound(snapshot)
	end)
	table.insert(
		self._connections,
		self._destructionStateRemote.OnClientEvent:Connect(function(event)
			self:_applyDestruction(event)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function()
			self:_step()
		end)
	)
	if RunService:IsStudio() then
		table.insert(
			self._connections,
			SoundService:GetAttributeChangedSignal("Listen"):Connect(function()
				self:_listen()
			end)
		)
	end
end

function AudioController:Destroy()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	if self._unsubscribe then
		self._unsubscribe()
		self._unsubscribe = nil
	end
	Sfx.SetMaster(nil)
	Sfx.SetMoments(nil)
	for _, instance in self._made do
		instance:Destroy()
	end
	table.clear(self._made)
	table.clear(self._cues)
	self._music = nil
	self._places = nil
	self._listener = nil
	self._muffler = nil
	self._fader = nil
	self._output = nil
end

return AudioController
