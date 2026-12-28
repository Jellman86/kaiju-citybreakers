--!strict

-- What makes smashing worth keeping up: the chain that ends in a rampage (RampageRules),
-- and one small goal at a time for whoever plays the kaiju (ChallengeRules). Other services
-- say what has been broken; everything that comes of it is decided here. The computer's
-- kaiju has the chain and no goals. The screen is told through attributes on the player.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerReadiness = require(script.Parent.PlayerReadiness)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local ShuffleBag = require(ReplicatedStorage.Shared.ShuffleBag)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local CALM: RampageRules.Tuning = Config.Rampage
local TEMPERED = RampageRules.Tempered(CALM, Config.Rampage.Temper)
local GOALS = Config.Rampage.Challenge
local TROPHY = Config.Rampage.Trophy
local FEATS = Config.Rampage.Feats
local RULES: ChallengeRules.Tuning = GOALS :: any

local STEP_SECONDS = 0.2
-- Looking round for something to do costs more than the rest of this put together.
local LOOK_SECONDS = 1
-- The robot was hit by nobody in particular, and the kaiju is this close to it.
local ROBOT_REACH = 460
-- A landing says so just after it has done its damage.
local LANDING_SECONDS = 0.3

local CHAIN, CHALLENGE = RampageRules.Attribute, ChallengeRules.Attribute
-- Which attack each of the names that are announced belongs to.
local USES: { [string]: string } = table.freeze({
	basic = "smash",
	beamStart = "special",
	barrageLift = "special",
	clap = "power",
	quake = "power",
	whirlpool = "power",
	lift = "power",
}) :: any

export type Links = {
	roundService: any,
	economyService: any,
	kaijuService: any,
	cityCoreService: any,
	wildService: any,
	broodService: any,
	combatService: any,
}

local RampageService = {}
RampageService.__index = RampageService

function RampageService.new(links: Links)
	return setmetatable({
		_links = links,
		_running = false,
		_chain = RampageRules.New(),
		_isRaging = false,
		-- What chains and goals have paid since the last evolution.
		_paid = 0,
		_paidAtLevel = 0,
		-- The same for hitting back at things.
		_featsPaid = 0,
		_featsAtLevel = 0,
		_used = {} :: { [string]: boolean },
		_challenge = nil :: ChallengeRules.Challenge?,
		_lastGoal = nil :: number?,
		_nextGoalAt = 0,
		_ended = 0,
		_trophies = 0,
		_bag = ShuffleBag.new(),
		_health = 0,
		_crushed = nil :: { at: number, position: Vector3 }?,
		-- Whose screen it was last on.
		_shownTo = nil :: Player?,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, RampageService)
end

local function set(target: Instance?, name: string, value: any)
	if target and target:GetAttribute(name) ~= value then
		target:SetAttribute(name, value)
	end
end

local function body(): (Model?, Humanoid?, Vector3)
	local character = KaijuLocator.Character()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, humanoid, root.Position
	end
	return nil, nil, Vector3.zero
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- The chain ------------------------------------------------------------------------

function RampageService:_isOn(): boolean
	return self._running == true and self._links.roundService:GetPhase() == "Active"
end

function RampageService:_tuning(): RampageRules.Tuning
	return if self._links.economyService:HasEvolution(KaijuGrowth.Temper) then TEMPERED else CALM
end

-- What is left to pay out before the next evolution.
function RampageService:_left(): number
	local economy = self._links.economyService
	local level = economy:GetEvolutionLevel()
	if level ~= self._paidAtLevel then
		self._paid, self._paidAtLevel = 0, level
	end
	if not economy:IsGrowing() then
		return 0
	end
	return RampageRules.Allowance(CALM, EconomyContract.EvolutionThresholds, level) - self._paid
end

-- Returns what the kaiju got out of it: half, while it rests after evolving.
function RampageService:_pay(amount: number): number
	if amount <= 0 then
		return 0
	end
	-- First, as this may be what makes the computer's kaiju evolve.
	self._paid += amount
	return self._links.economyService:AwardBioEnergy(
		self._links.kaijuService:GetKaijuPlayer(),
		amount,
		"Food"
	)
end

function RampageService:_setRage(isRaging: boolean)
	if isRaging == self._isRaging then
		return
	end
	self._isRaging = isRaging
	self._links.kaijuService:SetRampageSpeed(if isRaging then CALM.Speed else 1)
	set(
		KaijuLocator.Character(),
		RampageRules.RageAttribute,
		if isRaging then self._chain.ragesUntil else nil
	)
end

function RampageService:_showChain()
	local player = self._links.kaijuService:GetKaijuPlayer()
	local chain = self._chain
	set(player, CHAIN.Until, chain.endsAt)
	set(player, CHAIN.Step, chain.step)
	set(player, CHAIN.Count, math.floor(chain.count))
end

-- One thing broken, unless it is said to count for more.
function RampageService:_hit(weight: number?)
	if not self:_isOn() then
		return
	end
	local isPack = self._links.broodService:IsBiting()
	local tuning = self:_tuning()
	local chain, step = RampageRules.Hit(
		tuning,
		self._chain,
		(weight or (if isPack then tuning.PackShare else 1)) * LastStandRules.Chain(),
		workspace:GetServerTimeNow()
	)
	self._chain = chain
	if step then
		local pay = RampageRules.StepPay(tuning, step, self:_left())
		local player: Player? = self._links.kaijuService:GetKaijuPlayer()
		set(player, CHAIN.Paid, math.floor(self:_pay(pay) + 0.5))
		if player then
			self._links.kaijuService:HealKaiju(tuning.StepHeal[step] or 0)
		end
		if step == #tuning.Steps then
			self:_setRage(true)
		end
	end
	self:_showChain()
	self:_note({ kind = "Chain", amount = chain.count })
	self:_record("Chain", math.floor(chain.count))
end

-- For the results card. Nothing for the computer's kaiju, which is not shown one.
function RampageService:_count(feat: string)
	self._links.roundService:RecordFeat(self._links.kaijuService:GetKaijuPlayer(), feat)
end

function RampageService:_record(feat: string, value: number)
	self._links.roundService:RecordBest(self._links.kaijuService:GetKaijuPlayer(), feat, value)
end

-- How much harder the kaiju hits right now.
function RampageService:GetStrength(): number
	return if self._isRaging then CALM.Strength else 1
end

function RampageService:IsRaging(): boolean
	return self._isRaging
end

-- What others say has happened ---------------------------------------------------------

function RampageService:NoteStructure(structure: Model, isToppling: boolean)
	local id = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
	if RampageRules.Feeds(id, isToppling) then
		self:_hit()
	end
	local cityId = structure:GetAttribute("HomeCityId")
	self:_note({
		kind = "Building",
		townId = if type(cityId) == "string" then cityId else nil,
	})
end

-- A piece of a tower, or a supply crate.
function RampageService:NotePiece()
	self:_hit()
end

-- It has roared over something it has just beaten (RoarService).
function RampageService:NoteVictoryRoar()
	self:_hit(RoarRules.VictoryHits)
end

function RampageService:NoteGun()
	self:_hit()
	self:_note({ kind = "Gun" })
	self:_count("Guns")
end

local function isFlier(model: Instance): boolean
	return VehicleContract.Flies(model:GetAttribute(VehicleContract.Attribute.Archetype))
end

local function isTank(model: Instance): boolean
	return model:GetAttribute(VehicleContract.Attribute.Archetype) == VehicleContract.Archetype.Tank
end

function RampageService:NoteVehicle(model: Model)
	self:_hit()
	self:_count("Vehicles")
	if isFlier(model) then
		self:_note({ kind = "Flier" })
	elseif isTank(model) then
		self._crushed = { at = os.clock(), position = model:GetPivot().Position }
	end
end

function RampageService:NoteRobot(model: Model, attacker: Player?)
	local character, _, position = body()
	if
		not attacker
		and character
		and flatDistance(model:GetPivot().Position, position) < ROBOT_REACH
	then
		self:_hit()
	end
end

function RampageService:NoteMissiles(count: number)
	self:_note({ kind = "Missile", amount = count })
end

-- A commander has gone down. `backFor` is how many seconds they had been in the fight.
function RampageService:NoteCommander(victim: Player, character: Model, backFor: number)
	local kaiju: Player? = self._links.kaijuService:GetKaijuPlayer()
	local struckAt = character:GetAttribute(RampageRules.StruckAttribute)
	if not kaiju or not self:_isOn() or type(struckAt) ~= "number" then
		return
	end
	local isIts, isWorthIt =
		RampageRules.IsTrophy(TROPHY, workspace:GetServerTimeNow() - struckAt, backFor)
	if not isIts then
		return
	end
	if isWorthIt then
		-- Before the energy, which may evolve it.
		self._links.kaijuService:HealKaiju(TROPHY.HealShare)
		self._links.combatService:Recharge(kaiju)
	end
	local gained = if isWorthIt
		then self._links.economyService:AwardBioEnergy(kaiju, TROPHY.Energy, "Food")
		else RampageRules.TooSoon
	self:_shout(kaiju, "", victim.DisplayName, gained)
	if isWorthIt then
		self:_hit(TROPHY.ChainHits)
	end
end

function RampageService:_shout(kaiju: Player, feat: string, name: string, energy: number)
	set(kaiju, RampageRules.Trophy.Feat, feat)
	set(kaiju, RampageRules.Trophy.Name, name)
	set(kaiju, RampageRules.Trophy.Paid, math.floor(energy + 0.5))
	self._trophies += 1
	set(kaiju, RampageRules.Trophy.Count, self._trophies)
end

-- It has hit back at something. Nothing for the computer's kaiju but the chain. It counts as
-- food, even for one that has never evolved: nobody can do this by standing still.
function RampageService:NoteFeat(feat: RampageRules.Feat)
	if not self:_isOn() then
		return
	end
	local worth = FEATS[feat]
	local kaiju: Player? = self._links.kaijuService:GetKaijuPlayer()
	if kaiju then
		if worth.HealShare > 0 then
			self._links.kaijuService:HealKaiju(worth.HealShare)
		end
		if worth.Readies then
			self._links.combatService:Recharge(kaiju)
		end
		local economy = self._links.economyService
		local level = economy:GetEvolutionLevel()
		if level ~= self._featsAtLevel then
			self._featsPaid, self._featsAtLevel = 0, level
		end
		local energy = RampageRules.FeatPay(
			CALM,
			EconomyContract.EvolutionThresholds,
			level,
			worth.Energy,
			self._featsPaid
		)
		self._featsPaid += energy
		self:_shout(kaiju, feat, "", economy:AwardBioEnergy(kaiju, energy, "Food"))
	end
	self:_hit(worth.ChainHits)
end

function RampageService:NoteWild()
	self:_note({ kind = "Wild" })
end

function RampageService:_landedOnTank(at: Vector3): boolean
	local splash = MoonRules.Landing.splash
	local crushed = self._crushed
	if
		crushed
		and os.clock() - crushed.at < LANDING_SECONDS
		and flatDistance(crushed.position, at) <= splash
	then
		return true
	end
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			model:IsA("Model")
			and isTank(model)
			and (model:GetPivot().Position - at).Magnitude <= splash
		then
			return true
		end
	end
	return false
end

-- Every attack that is drawn on anybody's screen comes past here.
function RampageService:NoteAttack(userId: number, result: any)
	local player: Player? = self._links.kaijuService:GetKaijuPlayer()
	if not self:_isOn() or not player or player.UserId ~= userId then
		return
	end
	local use = USES[result.abilityId]
	if use then
		self._used[use] = true
	elseif
		(result.abilityId == "carHit" or result.abilityId == "grabHit") and result.hitCount > 0
	then
		self:_note({ kind = "CarHit" })
		if result.weapon == GrabRules.Kind.Heart then
			self._links.economyService:AwardBioEnergy(player, HeartRules.Energy, "Fight")
		end
	elseif result.abilityId == "leapLand" and self:_landedOnTank(result.effectOrigin) then
		self:_note({ kind = "TankLanding" })
	elseif result.abilityId == "carThrow" or result.abilityId == "grabThrow" then
		-- Whatever it was: a car, a lump, a tank or somebody.
		self:_count("Cars")
	end
end

-- Goals --------------------------------------------------------------------------------

function RampageService:_showChallenge()
	local player = self._links.kaijuService:GetKaijuPlayer()
	local challenge: ChallengeRules.Challenge? = self._challenge
	if challenge then
		set(player, CHALLENGE.Count, challenge.count)
		set(player, CHALLENGE.Target, challenge.target)
		set(player, CHALLENGE.Seconds, challenge.seconds)
		set(player, CHALLENGE.Until, challenge.endsAt)
		set(player, CHALLENGE.Place, challenge.place or "")
	end
	set(player, CHALLENGE.Goal, if challenge then challenge.goal else "")
end

function RampageService:_end(result: "Energy" | "Heal" | "Missed" | "", paid: number)
	local player = self._links.kaijuService:GetKaijuPlayer()
	self._challenge = nil
	self._nextGoalAt = os.clock() + RULES.PauseSeconds
	self._ended += 1
	set(player, CHALLENGE.Result, result)
	set(player, CHALLENGE.Paid, paid * RoundTwist.EnergyTimes())
	set(player, CHALLENGE.Ended, self._ended)
	self:_showChallenge()
end

function RampageService:_note(event: ChallengeRules.Event)
	local challenge: ChallengeRules.Challenge? = self._challenge
	if not challenge or not self:_isOn() then
		return
	end
	local after = ChallengeRules.Note(challenge, event)
	if after == challenge then
		return
	end
	self._challenge = after
	self:_showChallenge()
	if not ChallengeRules.IsDone(after) then
		return
	end
	-- What it feels is worth more than what a meter says.
	local player = self._links.kaijuService:GetKaijuPlayer()
	if player then
		self._links.combatService:Recharge(player)
	end
	if self:_left() >= RULES.Energy then
		self:_end("Energy", RULES.Energy)
		self:_pay(RULES.Energy)
	else
		self:_end("Heal", 0)
		self._links.kaijuService:HealKaiju(RULES.HealShare)
	end
end

local function isTown(cityId: any): boolean
	return type(cityId) == "string" and string.sub(cityId, 1, 4) == "Town"
end

local function isInCity(at: Vector3): boolean
	local here = WorldPlan.CityAt(at)
	return here ~= nil and not isTown(here.cityId)
end

-- Somebody who has never been to the end of a round here (FirstRound).
function RampageService:_isNewcomer(player: Player): boolean
	return not self._links.roundService:HasPlayed(player)
end

function RampageService:_moment(player: Player, at: Vector3): ChallengeRules.Moment
	local elapsed, left = self._links.roundService:GetActiveSeconds()
	local cores = self._links.cityCoreService
	local weakest: number? = nil
	cores:SyncCoreHealth()
	for _, core in cores:GetSnapshots() do
		local power = core.power
		if core.health > 0 and core.maxHealth > 0 and not (power and power.health > 0) then
			weakest = math.min(weakest or 1, core.health / core.maxHealth)
		end
	end
	local choices = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionChoicesPending)
	return {
		elapsed = elapsed,
		left = left,
		isBusy = PlayerReadiness.IsBusy(player) or (type(choices) == "string" and choices ~= ""),
		hasLearnt = ChallengeRules.HasLearnt(
			RULES,
			self._links.economyService:GetEvolutionLevel(),
			self._used,
			elapsed
		),
		inCity = isInCity(at),
		isFirstRound = self:_isNewcomer(player),
		weakestCore = weakest,
	}
end

-- What there is to do from where the kaiju stands.
function RampageService:_look(character: Model, at: Vector3): ChallengeRules.Field
	local kind = KaijuRoster.Of(character)
	local isYoung = self._links.cityCoreService:IsKaijuYoung()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local here = WorldPlan.CityAt(at)
	local field: ChallengeRules.Field = {
		mapId = MapRoster.InPlay().id,
		power = kind.power,
		leaps = kind.leaps == true,
		isYoung = isYoung,
		hasCars = false,
		guns = 0,
		launchers = 0,
		buildings = 0,
		fliers = 0,
		tanks = 0,
		health = if humanoid then humanoid.Health / math.max(1, humanoid.MaxHealth) else 1,
		inCity = isInCity(at),
	}
	for _, street in WorldPlan.Get().streets do
		if
			CarryRules.HasCars(street)
			and flatDistance(CarryRules.OnStreet(street, at), at) < GOALS.CarReach
		then
			field.hasCars = true
			break
		end
	end
	for _, model in CollectionService:GetTagged(TurretContract.Tag) do
		local health = model:GetAttribute(TurretContract.Attribute.Health)
		if
			model:IsA("Model")
			and model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
			and type(health) == "number"
			and health > 0
			and flatDistance(model:GetPivot().Position, at) < GOALS.GunReach
		then
			field.guns += 1
			if model:GetAttribute(TurretContract.Attribute.Archetype) == "Rocket" then
				field.launchers += 1
			end
		end
	end
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			model:IsA("Model")
			and model:GetAttribute(VehicleContract.Attribute.OwnerTeam) == PlayerRole.Human
			-- They are gone again before anybody has read what to do about them.
			and model:GetAttribute(VehicleContract.Attribute.Archetype)
				~= VehicleContract.Archetype.Jet
		then
			local distance = flatDistance(model:GetPivot().Position, at)
			if isFlier(model) and distance < GOALS.FlierReach then
				field.fliers += 1
			elseif
				isTank(model)
				and distance < GOALS.TankReach
				and distance > MoonRules.LeapNearest
			then
				field.tanks += 1
			end
		end
	end
	local town = if here and isTown(here.cityId) then here.cityId else nil
	local standing = 0
	for _, model in CollectionService:GetTagged(DestructibleContract.Tag) do
		if
			model:IsA("Model")
			and model:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
		then
			local cityId = model:GetAttribute("HomeCityId")
			if cityId == town and town then
				standing += 1
			end
			if
				(isTown(cityId) or not isYoung)
				and flatDistance(model:GetPivot().Position, at) < GOALS.BuildingReach
			then
				field.buildings += 1
			end
		end
	end
	if town then
		field.town = { id = town, left = standing }
	end
	local place, secondsLeft = self._links.wildService:GetAwake()
	if place then
		field.wild = {
			name = place.name,
			walkSeconds = flatDistance(place.center, at)
				/ (Config.StarterKaiju.WalkSpeed * kind.speed),
			secondsLeft = secondsLeft,
		}
	end
	return field
end

function RampageService:_offer(character: Model, at: Vector3)
	local field = self:_look(character, at)
	local candidates = {} :: { ShuffleBag.Candidate }
	for _, number in ChallengeRules.Suitable(RULES, field, self._lastGoal) do
		table.insert(candidates, { id = number, optOut = false })
	end
	local number = self._bag:Draw(candidates)
	if number then
		self._lastGoal = number
		self._challenge = ChallengeRules.Begin(RULES, number, field, workspace:GetServerTimeNow())
		self:_showChallenge()
	end
end

-- Once a second.
function RampageService:_guideGoals(player: Player, character: Model, at: Vector3)
	local challenge: ChallengeRules.Challenge? = self._challenge
	if not challenge and os.clock() < self._nextGoalAt then
		return
	end
	local moment = self:_moment(player, at)
	if challenge then
		if ChallengeRules.IsCalledOff(RULES, moment) then
			self:_end("", 0)
		end
	elseif ChallengeRules.MayStart(RULES, moment) then
		self:_offer(character, at)
	end
end

-- Rounds ------------------------------------------------------------------------------

function RampageService:_step(isLooking: boolean)
	local now = workspace:GetServerTimeNow()
	local chain = RampageRules.Settle(self._chain, now)
	if chain ~= self._chain then
		self._chain = chain
		self:_showChain()
	end
	self:_setRage(RampageRules.IsRaging(chain, now))
	local player: Player? = self._links.kaijuService:GetKaijuPlayer()
	local character, humanoid, at = body()
	if not player or not character or not humanoid then
		return
	end
	if
		not RampageRules.IsRaging(chain, now)
		and not RampageRules.IsClimbing(chain, now)
		and self._links.economyService:TakeFrenzy(player)
	then
		local tuning = self:_tuning()
		self._chain = RampageRules.Enrage(tuning, chain, now)
		self._links.combatService:Recharge(player)
		-- As one that was earned with a chain does.
		self._links.kaijuService:HealKaiju(tuning.StepHeal[#tuning.Steps] or 0)
		set(player, CHAIN.Paid, 0)
		self:_setRage(true)
		self:_showChain()
	end
	if humanoid.Health < self._health - 0.5 then
		self:_note({ kind = "Hurt" })
	end
	self._health = humanoid.Health
	local challenge: ChallengeRules.Challenge? = self._challenge
	if challenge and now >= challenge.endsAt then
		self:_end("Missed", 0)
	end
	if isLooking then
		self:_guideGoals(player, character, at)
	end
end

function RampageService:_reset()
	self:_setRage(false)
	self._chain = RampageRules.New()
	self._challenge = nil
	local shownTo: Player? = self._shownTo
	if shownTo then
		for _, names in { CHAIN, CHALLENGE, RampageRules.Trophy } :: { { [string]: string } } do
			for _, name in names do
				set(shownTo, name, nil)
			end
		end
		self._shownTo = nil
	end
end

-- A new round, once everybody has a body.
function RampageService:Begin()
	self:_reset()
	self._shownTo = self._links.kaijuService:GetKaijuPlayer()
	self._paid, self._paidAtLevel = 0, 0
	self._featsPaid, self._featsAtLevel = 0, 0
	self._used = {}
	self._health = 0
	self._crushed = nil
	self._lastGoal = nil
	self._nextGoalAt = 0
	-- Every goal is in the bag from the start. Left to itself the bag only knows the ones
	-- that were possible the first time, and would repeat those before a new one.
	self._bag:Reset()
	for number in ChallengeRules.Order do
		self._bag:Return(number)
	end
	self._running = true
end

function RampageService:Clear()
	self._running = false
	self:_reset()
end

function RampageService:Start()
	local untilLook = 0
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock < STEP_SECONDS then
			return
		end
		untilLook -= self._clock
		self._clock = 0
		if self:_isOn() then
			local isLooking = untilLook <= 0
			if isLooking then
				untilLook = LOOK_SECONDS
			end
			self:_step(isLooking)
		end
	end)
end

function RampageService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
end

return RampageService
