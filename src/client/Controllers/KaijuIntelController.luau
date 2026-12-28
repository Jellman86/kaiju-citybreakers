--!strict

-- Shows what is known about where the kaiju is: a marker while someone can see
-- it, its last known place when nobody can, and a line of text when that changes. The
-- same line tells everybody what happens to the cities, and that time is running out.
-- It leaves the first goal of a round alone: whatever is not urgent waits (OpeningRules).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local CityHelp = require(ReplicatedStorage.Shared.CityHelp)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local EarlyRaid = require(ReplicatedStorage.Shared.EarlyRaid)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local OpeningRules = require(ReplicatedStorage.Shared.OpeningRules)
local OwnThings = require(script.Parent.Parent.OwnThings)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local RED = Look.Color.Red
local AMBER = Look.Color.Yellow
local BONE = Look.Color.Bone
local BLUE = Look.Color.Blue
local GREEN = Look.Color.Green
local GOLD = Look.Color.Treasure
local HEAD_HEIGHT = 92
-- What each evolution puts on top of that.
local GROWN_HEIGHT = 20
-- Up to here a kaiju in plain view needs no arrow, which would cover its weak spots.
local PLAIN_VIEW = 300
local PLAIN_VIEW_SECONDS = 0.2
-- How often it looks for something to say. Lines stay up for seconds.
local LOOK_SECONDS = 0.1
local NOTICE_SECONDS = 3.5
-- How wide three orders are on a phone (OrderSwitch), and some air.
local ORDERS_ROOM = 154
-- How far the torn end of its paint sticks out past the line itself.
local TORN_END = 34
local SCENE_SECONDS = 2
-- The siren: how near, how fast it has to be coming, and how long before it can
-- sound again for the same city.
local ALARM_DISTANCE = 1250
local ALARM_CLOSING = 12
local ALARM_LOOK_SECONDS = 1.2
local ALARM_REST_SECONDS = 50
-- Between two calls for help from the same city.
local HELP_REST_SECONDS = 40
-- Between two times of telling a kaiju that it has come to a city too soon.
local TOO_SOON_REST_SECONDS = 25
local TOWN_MARGIN = 60
-- Between two lines about whether anybody can see it. The marker and the map show that all the
-- time, and it goes in and out of view behind every other building.
local SIGHTING_REST_SECONDS = 20
local LAST_SECONDS = 60
-- Nearly whole, it is not worth leaving a city for.
local REST_NOTICE_SECONDS = 45
local LOCK_LOOK_SECONDS = 0.15
local CALLED_OUT_RADIUS = 16
-- Between two warnings of a vehicle that means to ram this player's kaiju.
local RAM_REST_SECONDS = 9
-- Between two lines that were kept for later, and how long one has to have been up to
-- count as read.
local HELD_REST_SECONDS = 4
local READ_SECONDS = 2.5
-- A wild place that is about to go back to sleep is no news any more.
local WILD_LEFT_SECONDS = 20
-- What their own city has just done for a commander, by what the unit is called on this map,
-- and how soon that has to be said or not at all.
local SENT: { [string]: string } = table.freeze({
	Tank = "YOUR CITY SENT YOU A TANK!",
	Gunship = "YOUR CITY SENT YOU A GUNSHIP!",
	["Attack sub"] = "YOUR CITY SENT YOU AN ATTACK SUB!",
	["Tether gunship"] = "YOUR CITY SENT YOU A TETHER GUNSHIP!",
	["Siege tank"] = "YOUR CITY SENT YOU A SIEGE TANK!",
})
local CITY_NEWS_SECONDS = 12
-- What a full ring is for after the last evolution is worth saying for this long.
local GROWN_NEWS_SECONDS = 40
-- A line in use is only replaced by one that matters at least as much.
local RANK = table.freeze({ Sighting = 1, Teammate = 2, Urgent = 3 })

-- Something to say when there is a moment for it, whether it is too late for that, and
-- whether it is still too early (FirstRound).
type Held = { say: () -> (), isStale: () -> boolean, isEarly: (() -> boolean)? }

local player = Players.LocalPlayer
local viewParams = RaycastParams.new()
viewParams.FilterType = Enum.RaycastFilterType.Exclude
viewParams.IgnoreWater = true

local KaijuIntelController = {}
KaijuIntelController.__index = KaijuIntelController

function KaijuIntelController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_gui = nil :: ScreenGui?,
		_isLocked = false,
		_toldOfRestUntil = 0,
		-- What the kaiju was up to when last looked at (RetreatRules).
		_retreat = nil :: string?,
		_toldOfFighters = false,
		_lockLookAt = 0,
		_notice = nil :: TextLabel?,
		_noticeSkin = nil :: Look.Skin?,
		_noticeUntil = 0,
		_noticeRank = 0,
		_sequence = -1,
		_coreHealth = {} :: { [string]: number },
		_powerHealth = {} :: { [string]: number },
		_helpAskedAt = {} :: { [string]: number },
		_toldCritical = false,
		_countedAt = math.huge,
		-- Whether the kaiju was too weak for a city when last looked at.
		_wasYoung = false,
		_toldOfHunt = false,
		_fellUntil = 0,
		_hadToLeave = false,
		_toldTooSoonAt = -math.huge,
		_hasBegun = false,
		-- Nothing but the first goal and what is urgent, until that is over.
		_isOpening = false,
		_firstStep = nil :: string?,
		_held = {} :: { Held },
		_heldNow = nil :: Held?,
		_heldAt = 0,
		_hasSaidHeld = false,
		_wasSpotted = false,
		_sightingAt = -math.huge,
		_known = false,
		_viewedAt = 0,
		_isInView = false,
		_alarmedAt = -math.huge,
		_ramToldAt = -math.huge,
		_lookedAt = 0,
		_lookedDistance = nil :: number?,
		_calledOut = nil :: RBXScriptConnection?,
		-- When something of each kind was last said to have come from their own city.
		_cityNewsAt = {} :: { [string]: number },
		_level = 0,
		-- As of the last look (LOOK_SECONDS).
		_lookClock = math.huge,
		_report = nil :: KaijuIntel.Report?,
		_body = nil :: Model?,
		_bodyLevel = 0,
		_windAt = nil :: any,
		_knownPowers = {} :: { [string]: boolean },
		_connection = nil :: RBXScriptConnection?,
	}, KaijuIntelController)
end

-- One line across a torn strip, in the paint of whatever kind of news it is.
local function strip(parent: Instance): (TextLabel, Look.Skin)
	local label = Instance.new("TextLabel")
	label.Name = "Notice"
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, HudPlaces.NoticeHeight)
	label.FontFace = Look.Face.Plate
	label.TextSize = 22
	label.TextColor3 = Look.Color.Ink
	label.Visible = false
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 30)
	padding.PaddingRight = UDim.new(0, 30)
	padding.Parent = label
	label.Parent = parent
	return label, Look.Dress(label, "Paint", RED)
end

function KaijuIntelController:_say(message: string, color: Color3, rank: number)
	if os.clock() < self._noticeUntil and rank < self._noticeRank then
		return
	end
	local cut = self._heldNow
	self._heldNow = nil
	if cut and os.clock() - self._heldAt < READ_SECONDS then
		-- Nobody has read that yet, so it gets another turn.
		table.insert(self._held, 1, cut)
	end
	self._noticeRank = rank
	local notice = self._notice :: TextLabel
	notice.Text = message
	local skin = self._noticeSkin :: Look.Skin
	skin.Tint(color)
	notice.TextColor3 = if color == RED then Look.Color.White else Look.On(color)
	if not notice.Visible then
		Look.Pop(notice, 1.25)
	end
	-- Nobody can read it while the kaiju has the screen to itself, or a trophy is up.
	local isHidden = player:GetAttribute(PanelState.Scene) == true
		or (rank < RANK.Urgent and player:GetAttribute(PanelState.Shout) == "Trophy")
	self._noticeUntil = os.clock() + NOTICE_SECONDS + (if isHidden then SCENE_SECONDS else 0)
end

-- Says it at the first quiet moment after the opening of the round.
function KaijuIntelController:_hold(
	say: () -> (),
	isStale: () -> boolean,
	isEarly: (() -> boolean)?
)
	table.insert(self._held, { say = say, isStale = isStale, isEarly = isEarly })
end

-- The first of them whose time has come.
function KaijuIntelController:_takeHeld(): Held?
	for index, held: Held in self._held do
		if not held.isEarly or not held.isEarly() then
			return table.remove(self._held, index)
		end
	end
	return nil
end

function KaijuIntelController:_watchOpening()
	if not self._hasBegun then
		return
	end
	if self._isOpening then
		local value = player:GetAttribute(GuideRules.StepAttribute)
		local step = if type(value) == "string" then value else nil
		self._firstStep = self._firstStep or step
		self._isOpening = not OpeningRules.IsOver({
			isKaiju = PlayerRole.IsKaiju(player),
			first = self._firstStep,
			step = step,
			guideOff = player:GetAttribute("GuideOff") == true,
			isYoung = self._wasYoung,
			kaijuToCity = self._lookedDistance,
			isQuiet = FirstRoundStage.IsQuiet(),
		})
	end
	local now = os.clock()
	if
		self._isOpening
		or #self._held == 0
		-- They have their hands full.
		or player:GetAttribute(GuideRules.StepAttribute) == "young"
		or now < self._noticeUntil + (if self._hasSaidHeld then HELD_REST_SECONDS else 0)
		or player:GetAttribute(PanelState.Scene) == true
		or player:GetAttribute(PanelState.Stamp) == true
	then
		return
	end
	local held = self:_takeHeld()
	if not held or held.isStale() then
		return
	end
	held.say()
	self._hasSaidHeld = true
	self._heldNow, self._heldAt = held, now
end

-- Close by, on the screen, and nothing in front of it.
function KaijuIntelController:_isPlainToSee(body: Model, root: BasePart, camera: Camera): boolean
	local now = os.clock()
	if now - self._viewedAt < PLAIN_VIEW_SECONDS then
		return self._isInView
	end
	self._viewedAt = now
	local eye = camera.CFrame.Position
	local _, isOnScreen = camera:WorldToViewportPoint(root.Position)
	local clear = OwnThings.List()
	table.insert(clear, body)
	viewParams.FilterDescendantsInstances = clear
	self._isInView = isOnScreen
		and (root.Position - eye).Magnitude < PLAIN_VIEW
		and Workspace:Raycast(eye, root.Position - eye, viewParams) == nil
	return self._isInView
end

function KaijuIntelController:_updateMarker(report: KaijuIntel.Report?)
	local camera = Workspace.CurrentCamera
	if not report or not camera or PlayerRole.IsKaiju(player) then
		MarkerLayer.Hide("Kaiju")
		return
	end
	local place = report.position
	if report.spotted then
		-- Smoother than the server's half-second reports, when it is near enough.
		local body = self._body
		local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			if body and self:_isPlainToSee(body, root, camera) then
				MarkerLayer.Hide("Kaiju")
				return
			end
			place = root.Position
		end
	end
	place += Vector3.new(0, HEAD_HEIGHT + GROWN_HEIGHT * self._bodyLevel, 0)
	MarkerLayer.Show("Kaiju", {
		world = place,
		text = if report.spotted then "KAIJU" else "LAST SEEN",
		color = if report.spotted then Look.Color.Red else Look.Color.Yellow,
		icon = "Kaiju",
		big = report.spotted,
		priority = MarkerLayer.Priority.Kaiju,
		distance = (place - camera.CFrame.Position).Magnitude,
	})
end

function KaijuIntelController:_updateNotices(report: KaijuIntel.Report?)
	local spotted = report ~= nil and report.spotted
	if not report then
		self._known = false
	elseif not self._known then
		-- The start of a round: everyone can see it wake.
		self._known = true
		self._wasSpotted = spotted
	elseif
		spotted ~= self._wasSpotted
		-- The kaiju's own player has one word for this, by its health: HIDDEN, NOTICED or
		-- SPOTTED (AwarenessController). Being on the commanders' map is something else, and
		-- a second line about it only contradicted the first.
		and PlayerRole.IsHuman(player)
		-- Said when there is room for it, if it is still so by then.
		and not self._isOpening
		and os.clock() - self._sightingAt >= SIGHTING_REST_SECONDS
		and (os.clock() >= self._noticeUntil or self._noticeRank <= RANK.Sighting)
	then
		self._wasSpotted = spotted
		self._sightingAt = os.clock()
		if spotted then
			self:_say(`KAIJU SPOTTED BY {string.upper(report.spottedBy)}`, RED, RANK.Sighting)
			Sfx.Play("Click")
		else
			self:_say("WE LOST SIGHT OF THE KAIJU", AMBER, RANK.Sighting)
		end
	end
end

-- Every frame, as a line begins to pop the moment it is said and has to be seen doing it.
function KaijuIntelController:_showNotice(report: KaijuIntel.Report?)
	local notice = self._notice :: TextLabel
	local isStamped = player:GetAttribute(PanelState.Stamp) == true
	if isStamped and self._noticeRank >= RANK.Urgent and os.clock() < self._noticeUntil then
		-- What cannot be left out is read when the stamp has gone.
		self._noticeUntil = math.max(self._noticeUntil, os.clock() + READ_SECONDS)
	end
	local shown = os.clock() < self._noticeUntil
		and not isStamped
		and (self._noticeRank >= RANK.Urgent or player:GetAttribute(PanelState.Shout) ~= "Trophy")
		-- What was last known of the kaiju is no use without a report of it.
		and (report ~= nil or self._noticeRank > RANK.Sighting)
		and not PlayerRole.IsSpectator(player)
	if notice.Visible ~= shown then
		notice.Visible = shown
		player:SetAttribute(PanelState.Notice, shown or nil)
	end
end

-- Tells a commander that it is their own city it is coming for.
function KaijuIntelController:_watchCity(report: KaijuIntel.Report?, snapshot: any)
	local cityId = player:GetAttribute("AssignedCityId")
	if not report or not report.spotted or not PlayerRole.IsHuman(player) then
		self._lookedDistance = nil
		return
	end
	local now = os.clock()
	if now - self._lookedAt < ALARM_LOOK_SECONDS then
		return
	end
	local elapsed = now - self._lookedAt
	self._lookedAt = now
	for _, core in snapshot.coreSnapshots or {} do
		if core.cityId ~= cityId then
			continue
		end
		local distance = ((core.position - report.position) * Vector3.new(1, 0, 1)).Magnitude
		local before = self._lookedDistance
		self._lookedDistance = distance
		local closing = if before then (before - distance) / elapsed else 0
		-- One that is still small is only on its way to a camp out there.
		local reach = if self._wasYoung then OpeningRules.NearCity else ALARM_DISTANCE
		if
			distance < reach
			and distance > 260
			and closing > ALARM_CLOSING
			and now - self._alarmedAt > ALARM_REST_SECONDS
		then
			self._alarmedAt = now
			self:_say(`KAIJU HEADING FOR {string.upper(core.displayName)}!`, RED, RANK.Urgent)
			self._noticeUntil = now + NOTICE_SECONDS * 2
			Sfx.Play("Alarm")
		end
		return
	end
end

-- Whoever is new hears about one thing after another.
local function isStillFirst(): boolean
	local stage = FirstRoundStage.Get()
	return stage ~= nil and stage ~= "Open"
end

-- For commanders: a kaiju in a town that has not evolved yet, one that is on the ground,
-- and what they are given when they move to another city.
function KaijuIntelController:_watchChances(report: KaijuIntel.Report?, snapshot: any)
	if snapshot.phase ~= "Active" or not PlayerRole.IsHuman(player) then
		self._hadToLeave = false
		return
	end
	local mustLeave = player:GetAttribute("NeedsEvacuation") == true
	if self._hadToLeave and not mustLeave then
		self:_say(
			`{EconomyContract.NewCityPoints} POINTS FOR YOU! BUILD NEW GUNS HERE`,
			GREEN,
			RANK.Urgent
		)
		self._noticeUntil = os.clock() + NOTICE_SECONDS * 2
	end
	self._hadToLeave = mustLeave

	local kaiju = self._body
	local downUntil = kaiju and kaiju:GetAttribute(WeakSpotContract.DownUntilAttribute)
	if
		type(downUntil) == "number"
		and downUntil > self._fellUntil
		and downUntil > Workspace:GetServerTimeNow()
	then
		self._fellUntil = downUntil
		self:_say("KAIJU DOWN! HIT IT NOW!", GREEN, RANK.Urgent)
	end

	if report and self._wasYoung and not self._toldOfHunt then
		for _, town in WorldPlan.Get().towns do
			local offset = (town.center - report.position) * Vector3.new(1, 0, 1)
			if offset.Magnitude < town.radius + TOWN_MARGIN then
				self._toldOfHunt = true
				self:_hold(function()
					self:_say("IT IS STILL SMALL! EVERY HIT PAYS DOUBLE", GREEN, RANK.Urgent)
					self._noticeUntil = os.clock() + NOTICE_SECONDS * 2
				end, function()
					return not self._wasYoung
				end, isStillFirst)
				return
			end
		end
	end
end

-- What is happening to a city's power station.
function KaijuIntelController:_watchPower(
	core: any,
	now: number,
	isKaiju: boolean,
	isHuman: boolean,
	home: any
)
	local health = if core.power then core.power.health else 0
	local before = self._powerHealth[core.cityId]
	self._powerHealth[core.cityId] = health
	if
		not before
		or health >= before - 0.01
		or core.state == "Destroyed"
		-- It is not hit, but stops being anything special (CityCoreService).
		or GameMode.IsRuin()
	then
		return
	end
	local isHome = core.cityId == home
	if health <= 0 then
		if isKaiju then
			self:_say("SHIELD DOWN! BREAK THE CORE", BLUE, RANK.Urgent)
		elseif isHuman then
			self:_say(
				if isHome
					then "YOUR SHIELD IS DOWN! DEFEND YOUR CORE"
					else `{string.upper(core.displayName)} HAS LOST ITS SHIELD! GO AND HELP`,
				if isHome then RED else AMBER,
				if isHome then RANK.Urgent else RANK.Teammate
			)
			Sfx.Play("Alarm")
		end
	elseif isHuman and now - (self._helpAskedAt[core.cityId] or -math.huge) > HELP_REST_SECONDS then
		self._helpAskedAt[core.cityId] = now
		self:_say(
			if isHome
				then "YOUR POWER STATION IS UNDER ATTACK!"
				else `{string.upper(core.displayName)} UNDER ATTACK! GO AND HELP`,
			if isHome then RED else AMBER,
			if isHome then RANK.Urgent else RANK.Teammate
		)
		Sfx.Play("Alarm")
	end
end

-- The kaiju has evolved, and that opens the cities up to it.
function KaijuIntelController:_watchGrowth(snapshot: any)
	local isYoung, isOpen = false, false
	for _, core in snapshot.coreSnapshots or {} do
		if core.power then
			isYoung = isYoung or core.power.locked == true
			isOpen = isOpen or core.power.locked ~= true
		else
			isOpen = isOpen or core.state ~= "Destroyed"
		end
	end
	if self._wasYoung and isOpen and not isYoung then
		if PlayerRole.IsKaiju(player) then
			self:_say("YOU EVOLVED! NOW YOU CAN ATTACK A CITY", GREEN, RANK.Urgent)
		elseif PlayerRole.IsHuman(player) then
			local step = player:GetAttribute(GuideRules.StepAttribute)
			self:_say(
				-- There is time to finish that, and the card says so.
				if step == "treasure" or step == "wild"
					then "THE KAIJU EVOLVED! IT WILL COME FOR YOUR CITY"
					elseif GameMode.IsRuin() then "THE KAIJU EVOLVED! GUARD YOUR CITY"
					else "THE KAIJU EVOLVED! GUARD YOUR POWER STATION",
				RED,
				RANK.Urgent
			)
			Sfx.Play("BadNews")
		end
		self._noticeUntil = os.clock() + NOTICE_SECONDS * 1.5
	end
	self._wasYoung = isYoung
end

local function canEvolve(): boolean
	local pending = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionChoicesPending)
	return type(pending) == "string" and pending ~= ""
end

-- Too weak for a city. If it can evolve already, that is all there is to do about it.
function KaijuIntelController:_sayTooWeak(words: string)
	self:_say(
		if canEvolve() then "EVOLVE FIRST! THEN SMASH THIS CITY" else words,
		AMBER,
		RANK.Urgent
	)
end

-- A kaiju that has walked into a city it cannot do much to yet.
function KaijuIntelController:_watchTooSoon()
	local now = os.clock()
	local character = player.Character
	if
		not self._wasYoung
		or not PlayerRole.IsKaiju(player)
		or not character
		or now - self._toldTooSoonAt < TOO_SOON_REST_SECONDS
	then
		return
	end
	local position = character:GetPivot().Position
	for _, city in WorldPlan.Get().cities do
		if ((city.center - position) * Vector3.new(1, 0, 1)).Magnitude < city.radius then
			self._toldTooSoonAt = now
			self:_sayTooWeak("THIS CITY IS TOO TOUGH! SMASH A TOWN AND EVOLVE")
			return
		end
	end
end

-- What is happening to the cities that are not this player's own.
function KaijuIntelController:_watchCores(snapshot: any)
	if snapshot.phase ~= "Active" then
		table.clear(self._coreHealth)
		table.clear(self._powerHealth)
		table.clear(self._helpAskedAt)
		self._toldCritical = false
		self._wasYoung = false
		self._toldOfHunt = false
		self._countedAt = math.huge
		return
	elseif snapshot.sequence == self._sequence then
		return
	end
	self._sequence = snapshot.sequence
	self:_watchGrowth(snapshot)
	local isKaiju, isHuman = PlayerRole.IsKaiju(player), PlayerRole.IsHuman(player)
	local home = player:GetAttribute("AssignedCityId")
	local now = os.clock()
	local standing = 0
	for _, core in snapshot.coreSnapshots or {} do
		standing += if core.state == "Destroyed" then 0 else 1
	end
	for _, core in snapshot.coreSnapshots or {} do
		self:_watchPower(core, now, isKaiju, isHuman, home)
		local health = if core.state == "Destroyed" then 0 else core.health
		local before = self._coreHealth[core.cityId]
		self._coreHealth[core.cityId] = health
		if not before or health >= before - 0.01 then
			continue
		end
		local name = string.upper(core.displayName)
		if health <= 0 then
			if isKaiju and standing > 0 then
				self:_say(
					if GameMode.IsRuin()
						then `CITY FLATTENED! {standing} TO GO`
						else `CORE BROKEN! {standing} TO GO`,
					BONE,
					RANK.Urgent
				)
			elseif isHuman and standing > 0 and core.cityId ~= home then
				self:_say(`{name} HAS FALLEN! {standing} LEFT`, RED, RANK.Urgent)
			end
		elseif
			isHuman
			and core.cityId == home
			and not GameMode.IsRuin()
			and not self._toldCritical
			and HeartRules.IsCritical(
				health / math.max(1, core.maxHealth),
				before / math.max(1, core.maxHealth)
			)
		then
			-- A little further and it can have its heart torn out.
			self._toldCritical = true
			self:_say("YOUR CORE IS CRITICAL! REPAIR IT!", RED, RANK.Urgent)
			Sfx.Play("CoreCritical")
			Rumble.Play("Siren")
		elseif
			isHuman
			and (core.cityId ~= home or GameMode.IsRuin())
			and now - (self._helpAskedAt[core.cityId] or -math.huge) > HELP_REST_SECONDS
		then
			self._helpAskedAt[core.cityId] = now
			if core.cityId == home then
				self:_say("YOUR CITY IS UNDER ATTACK!", RED, RANK.Urgent)
			else
				self:_say(`{name} UNDER ATTACK! GO AND HELP`, AMBER, RANK.Teammate)
			end
			Sfx.Play("Alarm")
		end
	end
end

-- The kaiju has backed off to get its strength back, which is the moment to go after it: any
-- hit stops the worst of it (KaijuRest).
function KaijuIntelController:_watchRest()
	local character = self._body
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		not character
		or not humanoid
		or not KaijuRest.IsWorthChasing(
			character:GetAttribute(KaijuRest.Attribute),
			humanoid.Health,
			humanoid.MaxHealth,
			false
		)
		or os.clock() < self._toldOfRestUntil
		-- Said over another line it would not be seen, and not be said again.
		or os.clock() < self._noticeUntil
		or PlayerRole.IsSpectator(player)
	then
		return
	end
	self._toldOfRestUntil = os.clock() + REST_NOTICE_SECONDS
	if PlayerRole.IsKaiju(player) then
		self:_say("YOU HEAL FAST OUT HERE!", GREEN, RANK.Teammate)
	else
		self:_say("THE KAIJU IS HEALING! GO AFTER IT!", RED, RANK.Teammate)
	end
end

-- The computer's kaiju has had enough and runs, or has got its breath back and is coming. That
-- it is healing in between is for _watchRest to say.
function KaijuIntelController:_watchRetreat()
	local character = self._body
	local value = character and character:GetAttribute(RetreatRules.Attribute)
	local stage = if type(value) == "string" then value else nil
	if stage == self._retreat then
		return
	end
	self._retreat = stage
	if not stage or not PlayerRole.IsHuman(player) then
		return
	elseif stage == RetreatRules.Stage.Running then
		self:_say("IT IS RUNNING AWAY! CHASE IT!", GREEN, RANK.Urgent)
		self._noticeUntil = os.clock() + NOTICE_SECONDS * 1.5
		-- The next time it heals is another time.
		self._toldOfRestUntil = 0
	elseif stage == RetreatRules.Stage.Returning then
		self:_say("IT IS COMING BACK! GET READY!", RED, RANK.Urgent)
		self._noticeUntil = os.clock() + NOTICE_SECONDS * 1.5
		Sfx.Play("BadNews")
	end
end

-- The first time in a round that a city sends its own aircraft up: it is news to both sides
-- that there are any, and where they come from.
function KaijuIntelController:_watchFighters()
	local bases = ReplicatedStorage:FindFirstChild(AirbaseContract.FolderName)
	if not bases or self._toldOfFighters or self._isOpening or PlayerRole.IsSpectator(player) then
		return
	end
	local isKaiju = PlayerRole.IsKaiju(player)
	for _, base in bases:GetChildren() do
		local flying = base:GetAttribute(AirbaseContract.Attribute.Flying)
		if
			type(flying) == "number"
			and flying > 0
			and (isKaiju or base.Name == player:GetAttribute("AssignedCityId"))
		then
			self._toldOfFighters = true
			if isKaiju then
				self:_say("FIGHTERS! SMASH THEIR BASE TO STOP THEM", AMBER, RANK.Teammate)
			else
				self:_say("YOUR BASE SENT FIGHTERS TO HELP!", GREEN, RANK.Teammate)
			end
			return
		end
	end
end

-- What each side is there for. The goal card has the first word in a round, so this waits
-- until that goal is done or the kaiju could do harm.
function KaijuIntelController:_watchStart(snapshot: any)
	local isActive = snapshot.phase == "Active"
	if PlayerRole.IsSpectator(player) or isActive == self._hasBegun then
		self._hasBegun = isActive and self._hasBegun
		return
	end
	self._hasBegun = isActive
	self._isOpening = isActive
	self._firstStep = nil
	self._heldNow = nil
	self._hasSaidHeld = false
	self._toldOfFighters = false
	table.clear(self._held)
	table.clear(self._knownPowers)
	if not isActive then
		-- Nobody needs telling what to do when it is over.
		self._noticeUntil, self._noticeRank = 0, 0
		return
	end
	local isKaiju, isRuin = PlayerRole.IsKaiju(player), GameMode.IsRuin()
	self:_hold(function()
		self:_say(
			if isKaiju
				then (if isRuin
					then "TOTAL DESTRUCTION! EVOLVE, THEN FLATTEN CITIES"
					else "SMASH A TOWN AND EVOLVE! THEN ATTACK A CITY")
				elseif isRuin then "TOTAL DESTRUCTION! KEEP YOUR CITY STANDING"
				else "GET YOUR CITY READY! THE KAIJU IS STILL SMALL",
			BLUE,
			RANK.Urgent
		)
		self._noticeUntil = os.clock() + NOTICE_SECONDS * 2
	end, function()
		if isRuin then
			return false
		elseif isKaiju then
			-- Nor for one that has smashed its town while this was waiting: the card says EVOLVE.
			return not self._wasYoung or canEvolve()
		end
		-- There is another line for a station that has fallen already, and for a kaiju that
		-- has evolved while somebody new was still busy with their first treasure.
		return self._powerHealth[player:GetAttribute("AssignedCityId")] == 0
			or (FirstRoundStage.IsNewcomer() and not self._wasYoung)
	end, function()
		return not isKaiju and isStillFirst()
	end)
end

-- A blow of this player's own that a shield turned away: because it has not evolved, or
-- on a core whose power station still stands.
function KaijuIntelController:ShieldHeld(isTooWeak: boolean)
	if isTooWeak then
		self:_sayTooWeak("TOO STRONG FOR YOU YET! SMASH A TOWN AND EVOLVE")
	else
		self:_say("SHIELDED! BREAK ITS POWER STATION FIRST", BLUE, RANK.Urgent)
	end
end

-- The kaiju has walked through a dome and the sea is following it in.
function KaijuIntelController:SeaBreaksIn(whom: "Kaiju" | "Here" | "Home")
	if whom == "Kaiju" then
		self:_say("YOU LET THE SEA IN!", BLUE, RANK.Teammate)
		return
	end
	self:_say(
		if whom == "Here"
			then "THE SEA IS BREAKING IN! HOLD ON!"
			else "THE SEA IS BREAKING INTO YOUR CITY!",
		RED,
		RANK.Urgent
	)
	Sfx.Play("Alarm")
end

-- The air going out of a city on the moon, which is the sea coming in the other way round.
function KaijuIntelController:AirRushesOut(whom: "Kaiju" | "Here" | "Home")
	if whom == "Kaiju" then
		self:_say("YOU LET THE AIR OUT!", BLUE, RANK.Teammate)
		return
	end
	self:_say(
		if whom == "Here"
			then "THE AIR IS RUSHING OUT! HOLD ON!"
			else "YOUR CITY IS LOSING ITS AIR!",
		RED,
		RANK.Urgent
	)
	Sfx.Play("Alarm")
end

-- For the next few seconds it walks through anything.
function KaijuIntelController:Rampage()
	self:_say("RAMPAGE! GET OUT OF ITS WAY!", RED, RANK.Urgent)
	Sfx.Play("BadNews")
end

-- It has picked up another commander. With no name, somebody got out of its hand.
function KaijuIntelController:Grabbed(name: string?)
	if name then
		self:_say(`{string.upper(name)} IS GRABBED! SHOOT ITS FIST!`, RED, RANK.Teammate)
	else
		self:_say("THEY GOT AWAY!", AMBER, RANK.Teammate)
	end
end

-- Somebody else has got hold of the kaiju's back.
function KaijuIntelController:Climbed(name: string)
	if PlayerRole.IsKaiju(player) then
		self:_say("ON YOUR BACK! JUMP AND SMASH TO THROW THEM OFF", RED, RANK.Urgent)
		Sfx.Play("Danger")
		Rumble.Play("Grab")
	elseif PlayerRole.IsHuman(player) then
		self:_say(`{string.upper(name)} IS ON ITS BACK!`, GREEN, RANK.Teammate)
	end
end

-- Knocked out, and on its back after all (FlightController).
function KaijuIntelController:Saved()
	self:_say("SAVED! YOU GRABBED ITS BACK!", GREEN, RANK.Urgent)
end

-- Its young have come on ahead of it, into this player's own city (EarlyRaid).
function KaijuIntelController:_warnRaid()
	local began = player:GetAttribute(EarlyRaid.Attribute)
	if type(began) ~= "number" or Workspace:GetServerTimeNow() - began > NOTICE_SECONDS then
		return
	end
	self:_say(
		-- Whoever is on the way to a treasure can leave them to the guns.
		if player:GetAttribute(GuideRules.StepAttribute) == "treasure"
			then "ITS YOUNG ARE IN YOUR CITY!"
			else "ITS YOUNG ARE IN YOUR CITY! SHOOT THEM!",
		RED,
		RANK.Urgent
	)
	self._noticeUntil = os.clock() + NOTICE_SECONDS * 1.6
	Sfx.Play("Alarm")
end

-- Their city built them something, or its crews put a gun up again. Not worth cutting
-- anything short for, nor saying every time.
function KaijuIntelController:_tellOfHelp(kind: string, line: string?, at: number)
	local now = os.clock()
	if
		not line
		or Workspace:GetServerTimeNow() - at > CITY_NEWS_SECONDS
		or now - (self._cityNewsAt[kind] or -math.huge) < CityHelp.SameNewsSeconds
	then
		return
	end
	self._cityNewsAt[kind] = now
	self:_hold(function()
		self:_say(line, GREEN, RANK.Teammate)
	end, function()
		return os.clock() - now > CITY_NEWS_SECONDS or not PlayerRole.IsHuman(player)
	end)
end

-- They made fun of the kaiju to its face, and are still there.
function KaijuIntelController:_praiseCheek()
	local at = player:GetAttribute(TauntRules.CheekyAttribute)
	if type(at) ~= "number" or Workspace:GetServerTimeNow() - at > NOTICE_SECONDS then
		return
	end
	self:_say(`CHEEKY! +{TauntRules.Points * RoundTwist.PointTimes()}`, GOLD, RANK.Teammate)
	Sfx.Play("Capture")
end

-- Says that it can be done at all. False if something else is being said.
function KaijuIntelController:ClimbTip(): boolean
	if self._isOpening or os.clock() < self._noticeUntil then
		return false
	end
	self:_say("FLY UP BEHIND IT AND STICK A BOMB ON ITS BACK!", GREEN, RANK.Teammate)
	return true
end

-- That a tall building goes over, and which way. False if something else is being said.
function KaijuIntelController:TimberTip(): boolean
	if self._isOpening or os.clock() < self._noticeUntil then
		return false
	end
	self:_say("TALL BUILDINGS FALL AWAY FROM YOU!", GREEN, RANK.Teammate)
	return true
end

-- A tank with nobody in it, shot out of its hand.
function KaijuIntelController:LostGrip()
	self:_say("SHOT OUT OF YOUR HAND!", AMBER, RANK.Teammate)
end

-- Somebody pulls the trigger in a vehicle that has none.
function KaijuIntelController:Unarmed()
	self:_say("THIS ONE HAS NO GUNS. BUY ONE AT YOUR FACTORY", AMBER, RANK.Sighting)
end

-- A cable has the kaiju by the leg.
function KaijuIntelController:Cable()
	if PlayerRole.IsKaiju(player) then
		self:_say("A CABLE HAS YOUR LEG! CHARGE TO BREAK IT", RED, RANK.Urgent)
		Sfx.Play("Danger")
		Rumble.Play("Grab")
	elseif PlayerRole.IsHuman(player) then
		self:_say("A CABLE HAS THE KAIJU! HIT IT NOW", GREEN, RANK.Teammate)
	end
end

-- Somebody is driving something at this player's kaiju and means it (RamController).
function KaijuIntelController:RamComing(flies: boolean)
	local now = os.clock()
	if now - self._ramToldAt < RAM_REST_SECONDS then
		return
	end
	self._ramToldAt = now
	self:_say(
		if flies then "RAM COMING! SMASH IT!" else "RAM COMING! JUMP OR SMASH IT!",
		RED,
		RANK.Urgent
	)
end

-- It has trodden on one of the commanders' mines (MineController).
function KaijuIntelController:SteppedOnMine()
	self:_say("MINE! JUMP OVER THEM OR THROW A CAR", RED, RANK.Urgent)
end

-- One of this player's own has caught it, wherever they are looking.
function KaijuIntelController:MineWorked(points: number)
	self:_say(
		if points > 0
			then `YOUR MINE GOT IT! +{points * RoundTwist.PointTimes()}`
			else "YOUR MINE TRIPPED IT! MINES NO LONGER HURT IT",
		GOLD,
		RANK.Teammate
	)
	Sfx.Play("Capture")
end

-- With its power station gone, a city on the moon weighs no more than the rest of it.
function KaijuIntelController:LostWeight(city: WorldPlan.CityPlan)
	if PlayerRole.IsSpectator(player) then
		return
	end
	self:_say(
		`{string.upper(city.displayName)} HAS LOST ITS GRAVITY!`,
		if PlayerRole.IsKaiju(player) then GREEN else RED,
		RANK.Teammate
	)
end

local function isStillAwake(name: string): boolean
	local state = ReplicatedStorage:FindFirstChild(WildRules.FolderName)
	local id = if state then state:GetAttribute(WildRules.Attribute.Awake) else nil
	local place = if type(id) == "string" then WorldPlan.WildPlace(id) else nil
	local ends = if state then state:GetAttribute(WildRules.Attribute.Until) else nil
	return place ~= nil
		and place.name == name
		and type(ends) == "number"
		and ends - Workspace:GetServerTimeNow() > WILD_LEFT_SECONDS
end

-- A wild place has woken, or one side has got there first.
function KaijuIntelController:WildPlace(what: "Awake" | "Kaiju" | "Commander", place: string)
	if PlayerRole.IsSpectator(player) then
		return
	end
	local isKaiju = PlayerRole.IsKaiju(player)
	local name = string.upper(place)
	if what == "Awake" then
		local function say()
			self:_say(
				if isKaiju
					then `{name}: HEAL THERE AND CALL A PACK`
					else `{name}: GET THERE FIRST FOR {WildRules.HolderPoints * RoundTwist.PointTimes()} POINTS`,
				GREEN,
				RANK.Teammate
			)
			Sfx.Play("Capture", nil, 0.6)
		end
		if self._isOpening or not FirstRoundStage.Shows("Wild") then
			self:_hold(say, function()
				return not isStillAwake(place)
			end, function()
				return not FirstRoundStage.Shows("Wild")
			end)
		else
			say()
		end
	elseif what == "Kaiju" then
		self:_say(
			if isKaiju
				then "YOU FEEL AT HOME! A PACK FIGHTS FOR YOU"
				else `{name}: THE KAIJU GOT THERE FIRST AND HEALED`,
			if isKaiju then GREEN else RED,
			RANK.Teammate
		)
	else
		self:_say(
			if isKaiju
				then `{name}: COMMANDERS GOT THERE FIRST`
				else `{name}: COMMANDERS GOT THERE FIRST! EVERYONE IS PAID`,
			if isKaiju then RED else GREEN,
			RANK.Teammate
		)
	end
end

-- A nest has been woken by the kaiju, or put out by commanders (NestController).
function KaijuIntelController:SkyNest(what: "Woken" | "Broken")
	if PlayerRole.IsSpectator(player) then
		return
	end
	local isKaiju = PlayerRole.IsKaiju(player)
	if what == "Woken" then
		self:_say(
			if isKaiju
				then "THE NEST IS AWAKE! ITS FLYERS GUARD YOU"
				else "THE KAIJU WOKE A SKY NEST! BREAK ITS EGGS",
			if isKaiju then GREEN else RED,
			RANK.Teammate
		)
	else
		self:_say(
			if isKaiju
				then "COMMANDERS BROKE YOUR NEST! IT WILL GROW BACK"
				else "THE SKY NEST IS BROKEN! NO MORE FLYERS HATCH",
			if isKaiju then RED else GREEN,
			RANK.Teammate
		)
	end
end

-- A commander has taken an airbase, or the kaiju has smashed its hangar (AirbaseController).
function KaijuIntelController:Airbase(what: "Taken" | "Smashed", cityId: string)
	local isKaiju = PlayerRole.IsKaiju(player)
	local isTheirs = PlayerRole.IsHuman(player) and player:GetAttribute("AssignedCityId") == cityId
	if not isKaiju and not isTheirs then
		return
	elseif what == "Taken" then
		self:_say(
			if isKaiju
				then "COMMANDERS HAVE PLANES NOW! SMASH THEIR HANGAR"
				else "THE AIRBASE IS YOURS! NOW YOU CAN FLY PLANES",
			if isKaiju then RED else GREEN,
			RANK.Teammate
		)
	else
		self:_say(
			if isKaiju
				then "HANGAR SMASHED! NO MORE PLANES FROM HERE"
				else "THE KAIJU SMASHED YOUR HANGAR! NO MORE PLANES",
			if isKaiju then GREEN else RED,
			RANK.Teammate
		)
	end
end

-- Two of them, on every map, and nobody has been told yet.
function KaijuIntelController:TreasureNear()
	if PlayerRole.IsSpectator(player) then
		return
	end
	local function say()
		if LastStandRules.IsOn() then
			return
		end
		self:_say("FIND A TREASURE! WHOEVER IS FIRST KEEPS IT", GOLD, RANK.Teammate)
		Sfx.Play("Capture", nil, 0.6)
	end
	if FirstRoundStage.IsNewcomer() and PlayerRole.IsHuman(player) then
		-- It becomes the goal on the card by itself (FirstRound).
		return
	elseif self._isOpening or not FirstRoundStage.Shows("Treasure") then
		self:_hold(say, function()
			return player:GetAttribute("RoundActive") ~= true
		end, function()
			return not FirstRoundStage.Shows("Treasure")
		end)
	else
		say()
	end
end

-- Somebody else was first. `who` is a commander, if it was one.
function KaijuIntelController:TreasureTaken(
	side: "Kaiju" | "Commander",
	place: string,
	prize: string,
	who: string?
)
	if PlayerRole.IsSpectator(player) then
		return
	end
	if side == "Kaiju" then
		self:_say(`THE KAIJU FOUND A TREASURE: {prize}!`, RED, RANK.Urgent)
		Sfx.Play("BadNews")
	elseif PlayerRole.IsKaiju(player) then
		self:_say(`COMMANDERS TOOK A TREASURE: {prize}!`, RED, RANK.Teammate)
	elseif who then
		self:_say(`{string.upper(who)} FOUND A TREASURE: {prize}!`, GOLD, RANK.Teammate)
	else
		self:_say(`{string.upper(place)}: THE TREASURE IS GONE`, GOLD, RANK.Teammate)
	end
end

-- The last minute, and a tick for each of the last ten seconds.
function KaijuIntelController:_countDown(snapshot: any)
	if snapshot.phase ~= "Active" or PlayerRole.IsSpectator(player) then
		return
	end
	local left = math.ceil(self._roundController:GetRemainingSeconds())
	if left <= 0 or left >= self._countedAt then
		return
	end
	if left <= LAST_SECONDS and self._countedAt > LAST_SECONDS and left > LAST_SECONDS - 5 then
		self:_say(
			if PlayerRole.IsKaiju(player)
				then (if GameMode.IsRuin()
					then "1 MINUTE LEFT! FLATTEN THE CITIES"
					else "1 MINUTE LEFT! BREAK THE CORES")
				else "1 MINUTE LEFT! HOLD ON",
			RED,
			RANK.Urgent
		)
		Sfx.Play("LastMinute")
		Rumble.Play("Siren")
	elseif left <= 10 then
		-- Louder with every one, and the last three are higher.
		Sfx.Play("ClockTick", nil, 1.2 - left * 0.05, nil, if left <= 3 then 1.3 else 1)
		Rumble.Play("Tick")
	end
	self._countedAt = left
end

-- What the kaiju has learned, for those who have to face it.
function KaijuIntelController:_watchPowers()
	local growths = if PlayerRole.IsHuman(player) then KaijuGrowth.List(self._body) else {}
	for _, id in growths do
		if self._knownPowers[id] then
			continue
		end
		self._knownPowers[id] = true
		local def = EconomyContract.GetEvolutionDef(id)
		if def then
			local title = string.upper(def.title)
			self:_hold(function()
				self:_say(`IT HAS LEARNED {title}!`, RED, RANK.Teammate)
			end, function()
				return false
			end)
		end
	end
end

-- It was nearly beaten, and is not any more (KaijuGrowth.Wind).
function KaijuIntelController:_watchWind()
	local kaiju = self._body
	local at = if kaiju then kaiju:GetAttribute(KaijuGrowth.WindAttribute) else nil
	if at == self._windAt then
		return
	end
	self._windAt = at
	if at == nil then
		return
	elseif PlayerRole.IsKaiju(player) then
		self:_say("SECOND WIND! YOU HEALED", GREEN, RANK.Urgent)
	elseif PlayerRole.IsHuman(player) then
		self:_say("IT WAS NEARLY BEATEN, BUT IT HEALED!", RED, RANK.Urgent)
		Sfx.Play("BadNews")
	end
end

-- A kaiju's young grow up when it evolves, which is easy to miss in all the light.
function KaijuIntelController:_watchPack()
	local level = if PlayerRole.IsKaiju(player) then KaijuGrowth.Level(player.Character) else 0
	-- The first time there is something bigger to say (_watchGrowth).
	if level > self._level and level == 2 then
		self:_say("YOU EVOLVED! YOUR NEXT PACK IS STRONGER", GREEN, RANK.Teammate)
	end
	self._level = level
end

-- It has turned on this player from far away and is about to fire at this spot.
function KaijuIntelController:_warnCalledOut()
	local firesAt = player:GetAttribute(KaijuLocator.CalledOutAttribute)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if type(firesAt) ~= "number" or not root or not root:IsA("BasePart") then
		return
	end
	local seconds = firesAt - Workspace:GetServerTimeNow()
	if seconds <= 0 or seconds > 5 then
		return
	end
	local warning = "IT SEES YOU! MOVE!"
	self:_say(warning, RED, RANK.Urgent)
	-- It has happened by then, or they are in its fist and there is another card to read.
	task.delay(seconds + 0.2, function()
		local notice = self._notice :: TextLabel?
		if notice and notice.Text == warning then
			self._noticeUntil = 0
		end
	end)
	Sfx.Play("Danger")
	CombatVisuals.DangerRing(root.Position, CALLED_OUT_RADIUS, seconds + 0.5)
end

-- Its sights have hold of whatever this player is driving. It is flying straight on that
-- gets them hit.
function KaijuIntelController:_watchLock()
	local now = os.clock()
	if now < self._lockLookAt then
		return
	end
	self._lockLookAt = now + LOCK_LOOK_SECONDS
	if VehicleContract.IsOnFoot(player) then
		return
	end
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if vehicle:GetAttribute(VehicleContract.Attribute.DriverUserId) ~= player.UserId then
			continue
		end
		local ends = vehicle:GetAttribute(LockRules.WarnAttribute)
		local isLocked = type(ends) == "number" and ends > Workspace:GetServerTimeNow()
		if isLocked and not self._isLocked then
			self:_say("LOCKED ON! TURN HARD!", RED, RANK.Urgent)
			Sfx.Play("Danger")
		end
		self._isLocked = isLocked
		return
	end
	self._isLocked = false
end

function KaijuIntelController:Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "KaijuIntelHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	local notice, skin = strip(gui)
	self._noticeSkin = skin
	notice.AnchorPoint = Vector2.new(0.5, 0)
	MarkerLayer.KeepClear(notice)
	local scale = Instance.new("UIScale")
	scale.Parent = notice
	local function place()
		local across = gui.AbsoluteSize.X
		local size, middle = HudScale.Get(HudPlaces.NoticeFloor), across / 2
		local isSmall = HudScale.IsCompact()
		local top = HudPlaces.NoticeTop(
			HudScale.Get(0.64),
			HudScale.IsTouch(),
			isSmall,
			PlayerRole.IsKaiju(player)
		)
		if isSmall or PlayerRole.IsKaiju(player) then
			-- On a narrow screen that is less room than the longest of these lines wants.
			local left, right = HudScale.KaijuGap(across)
			if isSmall then
				-- The goals make way for it (GuideController), the orders of a pack do not.
				left, right = 12, right - ORDERS_ROOM
			else
				left += TORN_END
			end
			-- As wide as it is at its own size, whatever it is popping up from.
			local pop = notice:FindFirstChild("PopScale") :: UIScale?
			local whole = notice.AbsoluteSize.X / scale.Scale / (if pop then pop.Scale else 1)
			size = math.clamp((right - left) / math.max(1, whole), 0.42, size)
			local half = whole * size / 2
			middle = math.max(math.min(math.max(middle, left + half), right - half), left + half)
		end
		if math.abs(scale.Scale - size) > 0.005 then
			scale.Scale = size
		end
		notice.Position = UDim2.fromOffset(math.round(middle), top)
	end
	HudScale.Bind(notice, place)
	notice:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	self._notice = notice

	self._calledOut = player
		:GetAttributeChangedSignal(KaijuLocator.CalledOutAttribute)
		:Connect(function()
			self:_warnCalledOut()
		end)
	self._cheeky = player:GetAttributeChangedSignal(TauntRules.CheekyAttribute):Connect(function()
		self:_praiseCheek()
	end)
	self._raided = player:GetAttributeChangedSignal(EarlyRaid.Attribute):Connect(function()
		self:_warnRaid()
	end)
	local levelName = EconomyContract.PlayerAttribute.EvolutionLevel
	self._grown = player:GetAttributeChangedSignal(levelName):Connect(function()
		local level = player:GetAttribute(levelName)
		if level ~= #EconomyContract.EvolutionThresholds or not PlayerRole.IsKaiju(player) then
			return
		end
		local at = os.clock()
		self:_hold(function()
			self:_say("KEEP SMASHING! A FULL RING IS A RAMPAGE!", GREEN, RANK.Teammate)
		end, function()
			return os.clock() - at > GROWN_NEWS_SECONDS
		end)
	end)
	self._sent = player:GetAttributeChangedSignal(CityHelp.SentAttribute):Connect(function()
		local unitId, at = CityHelp.ReadSent(player:GetAttribute(CityHelp.SentAttribute))
		local unit = UnitContract.Get(unitId)
		if unit then
			self:_tellOfHelp(unit.id, SENT[UnitContract.Label(unit, MapRoster.InPlay().id)], at)
		end
	end)
	self._mended = player:GetAttributeChangedSignal(CityHelp.MendedAttribute):Connect(function()
		local at = tonumber(player:GetAttribute(CityHelp.MendedAttribute)) or 0
		self:_tellOfHelp("Gun", "YOUR CREWS FIXED A GUN!", at)
	end)
	self._connection = RunService.RenderStepped:Connect(function(dt)
		self._lookClock += dt
		if self._lookClock >= LOOK_SECONDS then
			self._lookClock = 0
			self:_look()
		end
		-- These three can be seen, or heard, to be late.
		local snapshot = self._roundController:GetSnapshot()
		if snapshot then
			self:_countDown(snapshot)
		end
		self:_updateMarker(self._report)
		self:_showNotice(self._report)
	end)
end

-- Everything that there might be something to say about.
function KaijuIntelController:_look()
	local snapshot = self._roundController:GetSnapshot()
	local report = if snapshot and snapshot.phase == "Active" then KaijuIntel.Read() else nil
	local body = KaijuLocator.Character()
	self._report = report
	self._body, self._bodyLevel = body, KaijuGrowth.Level(body)
	if snapshot then
		self:_watchCores(snapshot)
		self:_watchStart(snapshot)
	end
	self:_watchPack()
	self:_watchRetreat()
	self:_watchRest()
	self:_watchFighters()
	self:_watchPowers()
	self:_watchWind()
	self:_watchLock()
	self:_watchTooSoon()
	self:_updateNotices(report)
	if snapshot then
		self:_watchCity(report, snapshot)
		self:_watchChances(report, snapshot)
	end
	self:_watchOpening()
end

function KaijuIntelController:Destroy()
	for _, name in { "_calledOut", "_raided", "_sent", "_mended", "_cheeky", "_grown" } do
		if self[name] then
			self[name]:Disconnect()
			self[name] = nil
		end
	end
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return KaijuIntelController
