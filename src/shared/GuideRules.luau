--!strict

-- Decides the one thing a player should be told to do next. Plain values in, one
-- step out, so every rule can be tested outside Roblox. Rules are looked at from
-- the top on every update: a player who skips ahead, or comes back after losing
-- a factory, is always told about where they are now and never walked through a
-- script. Distances are in studs and all thresholds are provisional.
local GuideRules = {}

export type Input = "Touch" | "Keyboard" | "Gamepad" | "PlayStation"

export type Step = {
	id: string,
	title: string,
	detail: string,
	-- Where to go, when there is somewhere to go.
	target: Vector3?,
	-- What the marker over the target says.
	targetName: string?,
	-- 0 to 1 for a step that fills up.
	progress: number?,
}

-- The nearest place where a treasure still waits (TreasureRules).
export type Treasure = {
	id: string,
	name: string,
	distance: number,
	inRing: boolean,
	progress: number,
	contested: boolean?,
}
-- The wild place that is awake (WildRules).
export type Wild = {
	name: string,
	distance: number,
	-- Whether this player is where it counts, and how far their side is with it.
	inRing: boolean,
	progress: number,
	-- The kaiju is too close for a commander to get anywhere.
	contested: boolean?,
	secondsLeft: number,
	-- What a commander is paid for it.
	points: number?,
}

-- How far somebody is with learning to fly: to turn, to lock on, and nothing more to say.
export type JetLesson = "Turn" | "Lock" | "Fight"
export type Airbase = {
	position: Vector3,
	distance: number,
	isOpen: boolean,
	inRing: boolean,
	progress: number,
}

-- The nearest sky nest that means something to them (NestContract): one that sleeps for a
-- kaiju, one that is awake for a commander.
export type Nest = {
	position: Vector3,
	distance: number,
	inRing: boolean,
	progress: number,
}

export type CommanderState = {
	input: Input,
	mode: "OnFoot" | "Tank" | "Mobility" | "Turret",
	factoryOpen: boolean,
	factoryLost: boolean,
	factoryPosition: Vector3?,
	factoryDistance: number?,
	factoryProgress: number?,
	gunsHeld: number,
	-- The nearest gun nobody holds, and the nearest of ours with an empty seat.
	freeGun: Vector3?,
	-- The nearest wreck that it is safe to put up again, if they can pay for it.
	brokenGun: Vector3?,
	-- The nearest of ours that they can pay to make better.
	weakGun: Vector3?,
	ownGun: Vector3?,
	ownGunDistance: number?,
	points: number,
	tier: number,
	units: number,
	capacity: number,
	tanks: number,
	shopOpen: boolean,
	-- The shop in the factory yard.
	console: Vector3?,
	consoleDistance: number?,
	-- How far it is to the vehicles that stand where they start (WorldPlan.Row).
	ridesDistance: number?,
	-- Whether they have ever been in anything with an engine.
	hasDriven: boolean,
	kaijuSpotted: boolean,
	-- Whether their power station stands. It is what has to be defended until it falls,
	-- and the core from then on.
	hasPower: boolean?,
	-- Total Destruction: no core, and the whole city to hold.
	isRuin: boolean?,
	-- From the kaiju to that building, and from the commander to it.
	kaijuToCore: number?,
	coreDistance: number?,
	kaijuName: string,
	-- A teammate's city that the kaiju is attacking, and how far away it is.
	allyName: string?,
	allyPosition: Vector3?,
	allyDistance: number?,
	-- On the sea floor what flies is a submarine.
	isDeep: boolean?,
	hasHitWeakSpot: boolean,
	-- Whether they have ever been on its back (ClimbRules).
	hasClimbed: boolean?,
	-- The nearest of its young, once some are close to them or to one of their guns.
	young: Vector3?,
	youngDistance: number?,
	wild: Wild?,
	treasure: Treasure?,
	-- Only while they fly a jet.
	jet: JetLesson?,
	-- Their own city's, for as long as its hangar stands.
	airbase: Airbase?,
	hasFlown: boolean?,
	nest: Nest?,
	-- The step on the card now. Its limits are wider than those for starting it, so
	-- that standing on a boundary does not swap two steps back and forth.
	current: string?,
	-- Whether it has yet to evolve, and how far away it was last seen.
	isYoung: boolean?,
	kaijuDistance: number?,
	-- "Running", "Resting" or "Returning" once it has had enough of a city (RetreatRules).
	retreat: string?,
	-- A player's own has backed off to heal, and has enough to heal.
	isHealing: boolean?,
	-- How far a newcomer is with their first round (FirstRound), or nothing.
	stage: string?,
}

export type KaijuState = {
	input: Input,
	specialName: string,
	powerName: string,
	hasUsedPower: boolean,
	-- Whether a car could be picked up, or is in its hands, and whether one was thrown.
	canTakeCar: boolean,
	hasThrownCar: boolean,
	-- Whether there is energy to call hatchlings with, and whether it has been done.
	canCallBrood: boolean,
	hasCalledBrood: boolean,
	evolutionReady: boolean,
	hasBroken: boolean,
	hasCharged: boolean,
	-- Whether it has come down on something fists first, and run.
	hasSlammed: boolean?,
	hasRun: boolean?,
	hasUsedSpecial: boolean,
	-- Not evolved yet, and so too weak for a city (CoreShield).
	isYoung: boolean?,
	energy: number,
	nextEvolutionAt: number?,
	coresLeft: number,
	coresTotal: number,
	coreName: string?,
	coreDistance: number?,
	-- How far the power station that shields that core is, or nil when it is down.
	generatorDistance: number?,
	-- Total Destruction, and how much is left of the city it is in.
	isRuin: boolean?,
	cityLeft: number?,
	-- The nearest town or city, and how far its outer buildings are. Only towns count
	-- until it has evolved.
	settlementName: string?,
	settlementPosition: Vector3?,
	settlementDistance: number?,
	-- 0 to 1, and whether it is far enough from every city to heal fast (KaijuRest).
	health: number?,
	isAway: boolean?,
	-- The nearest gap in the walls of its lair, while the kaiju is still inside.
	wayOut: Vector3?,
	lairName: string?,
	-- The nearest house of an outpost that still stands (WorldPlan.Outposts), and how far off.
	outpost: Vector3?,
	outpostDistance: number?,
	wild: Wild?,
	treasure: Treasure?,
	nest: Nest?,
	-- Whether it has ever woken one.
	hasWokenNest: boolean?,
	-- Everything hits harder (LastMinute).
	isLastMinute: boolean?,
	-- As for a commander.
	current: string?,
	stage: string?,
}

-- On the player's own device: what they are being told to do.
GuideRules.StepAttribute = "GuideStep"
-- Beside it, while that is about a treasure: the id of the place, so that the marker is on the
-- same one.
GuideRules.TreasureAttribute = "GuideTreasure"
GuideRules.GunGoal = 3
-- This near the city it is going for, a kaiju is told how to get in.
GuideRules.SneakFrom = 1100
-- Any further, and it will have evolved before anybody gets there.
GuideRules.HuntReach = 1500
-- And one that has run from a fight is still worth going after this far off.
GuideRules.ChaseReach = 2800
-- Whoever has it this near to them is not sent to anything else.
GuideRules.BesideIt = 300
GuideRules.BesideMargin = 60
-- The kaiju this near the core means fight now, whatever is still unfinished.
GuideRules.AlarmDistance = 620
GuideRules.AlarmMargin = 120
-- Once it is this near, evolved or not (KaijuIntelController), everybody is told that it is coming, and nobody is sent
-- away from the city any more: unless they are nearly there.
GuideRules.ComingDistance = 1250
GuideRules.YoungComingDistance = 900
GuideRules.NearlyThere = 300
-- This near and it is hitting the core.
GuideRules.CoreInReach = 170
-- Too far from the core to hit whatever is breaking it.
GuideRules.InOwnCity = 700
GuideRules.OutOfReach = 330
-- This near a teammate's core, there is something to shoot at.
GuideRules.AtTheirSide = 420
-- This near its young there is no need to be told where they are.
GuideRules.YoungInSight = 90
-- And this near a commander, or one of their guns, they are that commander's to deal with.
GuideRules.YoungReach = 230
-- This near the kaiju, its back is a short flight away.
GuideRules.ClimbReach = 190
GuideRules.FinishCaptureDistance = 120
GuideRules.BadlyHurt = 0.35
GuideRules.Rested = 0.75
-- This near its outer buildings, a kaiju is in town.
GuideRules.InTown = 60
-- And this near an outpost, one that has smashed nothing yet is sent there.
GuideRules.OutpostSeen = 290
GuideRules.TankCost = 90
-- JetContract.Cost, which the tests hold it to.
GuideRules.JetCost = 120
-- UnitContract.UpgradeCost[2], likewise.
GuideRules.TierTwoCost = 160
-- UnitContract.DepotCost, likewise.
GuideRules.DepotCost = 200
-- This near a stand, the only thing left to say is which button to press.
GuideRules.AtStand = 18
-- This near the row of vehicles, whoever has never driven is told to take one.
GuideRules.NearRides = 100
-- A commander with this much to spend is sent back to the shop from anywhere.
GuideRules.WorthTheWalk = 180
GuideRules.ShortWalk = 260
-- Further from a wild place than this, there is something better to do.
GuideRules.WildReach = 2600
-- And as far as this somebody goes for a nest that is awake.
GuideRules.NestReach = 800
-- What anybody covers in a second on the way there: on a kaiju's legs, or with a walk to
-- a vehicle first, and in a vehicle already.
GuideRules.WildSpeed = 38
GuideRules.WildDriveSpeed = 60

local CONTROLS: { [Input]: { [string]: string } } = table.freeze({
	Touch = table.freeze({
		shoot = "Tap FIRE",
		aim = "Drag to look",
		board = "Tap the button",
		jet = "Hold the jump button",
		better = "Tap UPGRADE",
		smash = "Tap SMASH",
		charge = "Tap CHARGE",
		jump = "Tap JUMP",
		run = "Tap SPRINT",
		special = "Tap",
		power = "Tap",
		brood = "Tap PACK",
		car = "Tap GRAB CAR",
		rip = "Tap RIP IT OUT!",
		walk = "Drag with your left thumb",
		pick = "Tap EVOLVE",
		turn = "Left thumb to the side leans it over. Then pull back and it turns.",
		missile = "tap MISSILES",
		gun = "Hold GUN",
	}),
	Keyboard = table.freeze({
		shoot = "Click",
		aim = "Hold the right mouse button to aim",
		board = "Press E",
		jet = "Hold SPACE",
		better = "Press U",
		smash = "Click",
		charge = "Press Q",
		jump = "Press SPACE",
		run = "Hold SHIFT",
		special = "Press R",
		power = "Press F",
		brood = "Press G",
		car = "Press T",
		rip = "Press T",
		walk = "Hold W",
		pick = "Press EVOLVE (V)",
		turn = "A and D lean it over. Then hold S and it turns. The mouse steers too.",
		missile = "click the right mouse button",
		gun = "Hold the left mouse button",
	}),
	Gamepad = table.freeze({
		shoot = "Pull RT",
		aim = "Hold LT to aim",
		board = "Press X",
		jet = "Hold A",
		better = "Press Y",
		smash = "Pull RT",
		charge = "Pull LT",
		jump = "Press A",
		run = "Press the left stick in",
		special = "Press X",
		power = "Press RB",
		brood = "Press LB",
		car = "Press Y",
		rip = "Press Y",
		walk = "Push the left stick",
		pick = "Press EVOLVE (D-pad down)",
		turn = "Left stick to the side leans it over. Then pull back and it turns.",
		missile = "press X",
		gun = "Hold A",
	}),
	PlayStation = table.freeze({
		shoot = "Pull R2",
		aim = "Hold L2 to aim",
		board = "Press SQUARE",
		jet = "Hold CROSS",
		better = "Press TRIANGLE",
		smash = "Pull R2",
		charge = "Pull L2",
		jump = "Press CROSS",
		run = "Press L3",
		special = "Press SQUARE",
		power = "Press R1",
		brood = "Press L1",
		car = "Press TRIANGLE",
		rip = "Press TRIANGLE",
		walk = "Push the left stick",
		pick = "Press EVOLVE (D-pad down)",
		turn = "Left stick to the side leans it over. Then pull back and it turns.",
		missile = "press SQUARE",
		gun = "Hold CROSS",
	}),
})

-- Further from a treasure than this, a kaiju has something better to do. A commander can
-- drive there.
local KAIJU_TREASURE_REACH = 1500
-- So little left of a core that its heart comes out (HeartRules.Share).
GuideRules.HeartShare = 0.2
local HEART_REACH = 240
local COMMANDER_TREASURE_REACH = 3000

-- Whether there is time to get to a wild place that is awake.
local function canReach(wild: Wild?, isDriving: boolean?): boolean
	local speed = if isDriving then GuideRules.WildDriveSpeed else GuideRules.WildSpeed
	return wild ~= nil
		and wild.distance < GuideRules.WildReach
		and wild.distance / speed + 8 < wild.secondsLeft
end

local ALARM_STEPS: { [string]: boolean } =
	table.freeze({ shoot = true, manGun = true, fight = true, climb = true, beside = true })

-- How to do each thing on what the player is holding.
function GuideRules.Controls(input: Input): { [string]: string }
	return CONTROLS[input]
end

function GuideRules.IsAlarm(id: string?): boolean
	return id ~= nil and ALARM_STEPS[id] == true
end

-- "Press R" in the middle of a sentence.
local function lowerFirst(words: string): string
	return string.lower(string.sub(words, 1, 1)) .. string.sub(words, 2)
end
GuideRules.LowerFirst = lowerFirst

-- Hanging on to its back is the best thing there is to do on foot, and nobody would think
-- of it. Said once they know what the yellow spots are for, and until they have done it.
local function climb(state: CommanderState): Step?
	if
		state.mode ~= "OnFoot"
		or not state.hasHitWeakSpot
		or state.hasClimbed
		or (state.kaijuDistance or math.huge)
			> GuideRules.ClimbReach * (if state.current == "climb" then 1.3 else 1)
	then
		return nil
	end
	local controls = CONTROLS[state.input]
	return {
		id = "climb",
		title = "GRAB ITS BACK!",
		detail = `{controls.jet} to fly behind it, then {lowerFirst(controls.board)}. Hang on to set a bomb!`,
	}
end

-- In the air there is one thing to learn at a time, and nothing on the ground to be sent to.
local function flying(state: CommanderState): Step
	local controls = CONTROLS[state.input]
	if state.jet == "Turn" then
		return { id = "jetTurn", title = "LEAN, THEN PULL", detail = controls.turn }
	elseif state.jet == "Lock" then
		return {
			id = "jetLock",
			title = "LOCK ON",
			detail = `Keep {state.kaijuName} in the box until it turns red, then {controls.missile}.`,
		}
	end
	return {
		id = "jetFight",
		title = "ATTACK FROM THE AIR",
		detail = `{controls.gun} to shoot. Fly past, boost away and come round again.`,
	}
end

function GuideRules.Commander(state: CommanderState): Step
	if state.jet then
		return flying(state)
	end
	local controls = CONTROLS[state.input]
	local toCore = state.kaijuToCore or math.huge
	local stage = state.stage
	local isLearning = stage == "First" or stage == "Learning"
	local alarm = state.kaijuSpotted
		and toCore
			< GuideRules.AlarmDistance + (if GuideRules.IsAlarm(state.current)
				then GuideRules.AlarmMargin
				else 0)
	-- A few seconds more in the ring are worth a tank, unless the core is being hit.
	if
		not state.factoryOpen
		and not state.factoryLost
		and (state.factoryDistance or math.huge) < GuideRules.FinishCaptureDistance
		and toCore > GuideRules.CoreInReach
	then
		alarm = false
	end
	-- It is on its way out or licking its wounds, and the news has just told everybody to go
	-- after it: "chase" below.
	local isResting = state.retreat == "Resting" or state.isHealing == true
	if
		(state.retreat == "Running" or (isResting and toCore > GuideRules.CoreInReach))
		and (state.kaijuDistance or math.huge) < GuideRules.ChaseReach
	then
		alarm = false
	end

	-- What is being defended, so that every line names the same thing.
	local ward = if state.isRuin then "CITY" elseif state.hasPower then "POWER STATION" else "CORE"
	if alarm then
		if state.mode == "Turret" then
			return {
				id = "shoot",
				title = "SHOOT THE YELLOW SPOTS",
				detail = "Huge damage! Hold the button down to keep shooting.",
			}
		elseif state.mode == "Tank" then
			return {
				id = "shoot",
				title = "SHOOT THE YELLOW SPOTS",
				detail = `{controls.shoot}! Back off if {state.kaijuName} runs at you.`,
			}
		elseif state.mode == "Mobility" then
			return {
				id = "fight",
				title = `DEFEND YOUR {ward}`,
				detail = `Get there, then get out and shoot {state.kaijuName}'s yellow spots.`,
			}
		elseif state.ownGun and (state.ownGunDistance or math.huge) < 260 then
			return {
				id = "manGun",
				title = "GET ON A GUN",
				detail = `{state.kaijuName} is close! Go up to the gun and {lowerFirst(
					controls.board
				)}.`,
				target = state.ownGun,
				targetName = "YOUR GUN",
			}
		end
		if (state.coreDistance or 0) > GuideRules.OutOfReach then
			return {
				id = "fight",
				-- The marker is on the last building that was hit, so somebody
				-- can be far from it and still stand in their own city.
				title = if state.isRuin and state.coreDistance < GuideRules.InOwnCity
					then `DEFEND YOUR {ward}`
					else `GET TO YOUR {ward}`,
				detail = `Go up to a vehicle and {lowerFirst(controls.board)} for a fast ride. Or {lowerFirst(
					controls.jet
				)} to fly.`,
			}
		end
		local onItsBack = climb(state)
		if onItsBack then
			return onItsBack
		end
		return {
			id = "fight",
			title = if toCore < GuideRules.CoreInReach
				then `IT IS AT YOUR {ward}!`
				else `DEFEND YOUR {ward}`,
			detail = `Aim at {state.kaijuName}'s yellow spots, then {lowerFirst(controls.shoot)}.`,
		}
	end

	-- It has had enough of a city, and is slower than anything with wheels or a rotor. The line
	-- across the screen says CHASE IT the moment it runs, so then it comes before its young.
	local chase: Step? = nil
	if
		(state.retreat == "Running" or isResting)
		-- Whoever is about to have a factory waits for that.
		and (state.factoryOpen or state.factoryLost or (state.factoryDistance or math.huge) >= GuideRules.FinishCaptureDistance)
		and not state.shopOpen
		and (state.kaijuDistance or math.huge) < GuideRules.ChaseReach
	then
		local isFar = (state.kaijuDistance or 0) > GuideRules.OutOfReach
		-- Only the computer's is worth double while it is away.
		local isPrey = state.retreat == "Running" or state.retreat == "Resting"
		chase = {
			id = "chase",
			title = if state.retreat == "Running" then "CHASE IT!" else "DO NOT LET IT REST!",
			detail = if isFar and (state.mode == "OnFoot" or state.mode == "Turret")
				then (if isPrey
					then "Get a vehicle and follow the red marker. Every hit pays double!"
					else "Get a vehicle and follow the red marker. It heals until you hit it!")
				elseif isFar then (if isPrey
					then "Follow the red marker. Every hit pays double!"
					else "Follow the red marker. It heals until you hit it!")
				elseif state.retreat == "Running" then "It is hurt! Every hit pays double."
				elseif not isPrey then "It heals until you hit it!"
				else "It heals until you hit it. Every hit pays double!",
		}
	end

	-- Right beside it there is only one thing to do, wherever in the country that is. Whoever has
	-- its young at their feet as well shoots those first.
	local isBeside = (state.kaijuDistance or math.huge)
		< GuideRules.BesideIt
			+ (if state.current == "beside" then GuideRules.BesideMargin else 0)
	if
		isBeside
		and state.kaijuSpotted
		and not chase
		and not state.shopOpen
		and (state.youngDistance or math.huge) >= GuideRules.YoungInSight
		and not (state.wild and state.wild.inRing)
		and not (state.treasure and state.treasure.inRing)
	then
		return climb(state)
			or {
				id = "beside",
				title = "SHOOT THE YELLOW SPOTS",
				detail = if state.mode == "Turret"
					then "Huge damage! Hold the button down to keep shooting."
					elseif
						state.mode == "Mobility"
					then `Get there, then get out and shoot {state.kaijuName}'s yellow spots.`
					elseif
						state.mode == "Tank"
					then `{controls.shoot}! Back off if {state.kaijuName} runs at you.`
					else `Aim at {state.kaijuName}'s yellow spots, then {lowerFirst(
						controls.shoot
					)}.`,
			}
	end

	-- They are quicker than it is, and get there first. Not for somebody who has a factory
	-- almost taken, or is in the middle of buying something to stop them with.
	local youngDistance = state.youngDistance or math.huge
	-- Nor for somebody on the way to a treasure: the guns at home can manage a few.
	local isOnTheWay = (state.current == "treasure" or stage == "Treasure")
		and youngDistance > GuideRules.YoungReach
	if
		state.young
		and not state.shopOpen
		and not isOnTheWay
		and not (isBeside and youngDistance > GuideRules.YoungInSight)
		and not (chase and state.retreat == "Running" and youngDistance > GuideRules.YoungInSight)
		and (
			state.factoryOpen
			or state.factoryLost
			or (state.factoryDistance or math.huge) >= GuideRules.FinishCaptureDistance
			-- Somebody new who has not got a factory going yet has the first few at their feet.
			or (
				stage ~= nil
				and youngDistance < GuideRules.YoungInSight
				and (state.factoryProgress or 0) <= 0
			)
		)
	then
		local isThere = youngDistance < GuideRules.YoungInSight
		return {
			id = "young",
			title = "SHOOT ITS YOUNG!",
			detail = if not isThere
				then "They are biting your guns! Follow the marker."
				elseif state.mode == "Mobility" then "Get out and shoot them! Each one pays points."
				else `{controls.shoot}! Each one pays points. They bite your guns.`,
			target = if isThere then nil else state.young,
			targetName = "ITS YOUNG",
		}
	end

	-- One thing after another in a first round. Whoever has walked into a ring by themselves is
	-- told about it all the same.
	local wild, treasure = state.wild, state.treasure
	if wild and not wild.inRing and stage ~= nil and stage ~= "Open" then
		wild = nil
	end
	if treasure and not treasure.inRing and isLearning then
		treasure = nil
	end
	if wild and wild.inRing then
		return {
			id = "wild",
			title = if wild.contested then "DRIVE THE KAIJU OFF" else "HOLD THE RING",
			detail = if wild.contested
				then "It is too close! Shoot its yellow spots until it leaves."
				elseif state.mode ~= "OnFoot" then "Get out and stand in the ring."
				else `Stay inside until the bar is full. It pays {wild.points or 0} points!`,
			progress = wild.progress,
		}
	end

	if treasure and treasure.inRing then
		return {
			id = "treasure",
			title = if treasure.contested then "DRIVE THE KAIJU OFF" else "TAKE THE TREASURE",
			detail = if treasure.contested
				then "It is too close! Shoot its yellow spots until it leaves."
				elseif state.mode ~= "OnFoot" then "Get out and stand in the ring."
				else "Stay inside until the bar is full. Then it is yours for the whole round!",
			progress = treasure.progress,
		}
	end

	local airbase = state.airbase
	if airbase and airbase.inRing and not airbase.isOpen then
		return {
			id = "airbase",
			title = "TAKE THE AIRBASE",
			detail = if state.mode ~= "OnFoot"
				then "Get out and stand in the ring."
				else "Stay inside until the bar is full. You get planes and two guns!",
			progress = airbase.progress,
		}
	end

	if chase then
		return chase
	end

	local hasRoom = state.units < state.capacity
	-- Sends the player to the shop, then says what to do once they are there.
	local function shop(id: string, title: string, there: string, away: string): Step
		local atStand = (state.consoleDistance or math.huge) < GuideRules.AtStand
		return {
			id = id,
			title = title,
			detail = if state.shopOpen
				then there
				elseif atStand then `{controls.board} to open the shop. {there}`
				else away,
			target = if atStand or state.shopOpen then nil else state.console,
			targetName = "FACTORY",
		}
	end
	local nearShop = state.shopOpen or (state.consoleDistance or math.huge) < GuideRules.ShortWalk
	local worthTheWalk = nearShop or state.points >= GuideRules.WorthTheWalk

	-- With the kaiju on its way nobody is sent off into the country.
	local isComing = state.kaijuSpotted
		and not isResting
		and toCore
			< (if state.isYoung then GuideRules.YoungComingDistance else GuideRules.ComingDistance)
	local canGo = treasure ~= nil
		and treasure.distance < COMMANDER_TREASURE_REACH
		and state.retreat ~= "Returning"
		and (not isComing or treasure.distance < GuideRules.NearlyThere)

	-- Out to the airbase, which takes half a minute that guns could be bought in. So first when
	-- there is nothing to spend, and else once it has been spent.
	local takeAirbase = if airbase
			and not airbase.isOpen
			and not isComing
			and state.gunsHeld >= GuideRules.GunGoal
		then {
			id = "airbase",
			title = "TAKE THE AIRBASE",
			detail = if state.mode == "OnFoot" and airbase.distance > 180
				then `It gives you planes and two guns. Go up to a vehicle and {lowerFirst(
					controls.board
				)}.`
				else "It gives you planes and two guns. Stand in its ring.",
			target = airbase.position,
			targetName = "AIRBASE",
		} :: Step
		else nil

	-- Until the kaiju has evolved it can do a city little harm, and whatever is there by then is
	-- what it has to get through. So all there is to spend goes into the city first.
	local prepare: Step? = nil
	if
		state.isYoung
		and state.factoryOpen
		and state.gunsHeld >= GuideRules.GunGoal
		and (
			(state.coreDistance or 0) < GuideRules.InOwnCity
			or state.points >= GuideRules.WorthTheWalk
		)
	then
		if hasRoom and state.points >= GuideRules.TankCost then
			local step = shop(
				"army",
				`BUILD YOUR ARMY  ({state.units}/{state.capacity})`,
				"Pick a unit to buy. It guards your city.",
				"The kaiju is still small. Buy more units at your FACTORY before it comes!"
			)
			step.progress = if state.capacity > 0 then state.units / state.capacity else nil
			prepare = step
		elseif state.weakGun and not state.shopOpen then
			prepare = {
				id = "betterGun",
				title = "UPGRADE A GUN",
				detail = if state.mode == "OnFoot"
					then `Go up to your gun and {lowerFirst(controls.better)}. It shoots harder!`
					else "Go to your gun and get out there. An upgrade makes it shoot harder!",
				target = state.weakGun,
				targetName = "UPGRADE",
			}
		end
	end

	if state.factoryLost then
		return shop(
			"depot",
			"REBUILD YOUR FACTORY",
			`Pick REBUILD. It costs {GuideRules.DepotCost} points.`,
			`Go to the blue stand in the ruins. Rebuilding costs {GuideRules.DepotCost} points.`
		)
	elseif not state.factoryOpen then
		local near = (state.factoryDistance or math.huge) < 45
		return {
			id = "factory",
			title = if near then "HOLD THE RING" else "CAPTURE YOUR FACTORY",
			detail = if near
				then "Stay inside until the bar is full. Your first tank is free."
				elseif
					state.mode == "OnFoot" and (state.factoryDistance or 0) > 180
				then `Go up to a vehicle and {lowerFirst(controls.board)} for a fast ride. Or {lowerFirst(
					controls.jet
				)} to fly.`
				elseif state.mode == "Mobility" then "Go to the marker, get out, stand in the ring."
				else "Follow the marker and stand in the ring.",
			target = if near then nil else state.factoryPosition,
			targetName = "FACTORY",
			progress = state.factoryProgress,
		}
	elseif
		not state.hasDriven
		and state.mode == "OnFoot"
		and not state.shopOpen
		and (state.ridesDistance or math.huge) < GuideRules.NearRides
	then
		return {
			id = "ride",
			title = "PICK A RIDE",
			detail = `The helicopter, the buggy or the tank. Go up to one and {lowerFirst(
				controls.board
			)}.`,
		}
	elseif stage == "Treasure" and treasure and canGo and not prepare and not state.shopOpen then
		-- What there is to do before the kaiju comes: a prize and a way through the country,
		-- in place of errands.
		return {
			id = "treasure",
			title = `TREASURE AT THE {string.upper(treasure.name)}`,
			detail = if state.mode == "OnFoot" and treasure.distance > 180
				then `Get it before the kaiju comes! Go up to a vehicle and {lowerFirst(
					controls.board
				)}.`
				else "Get it before the kaiju comes! Follow the gold marker.",
		}
	elseif state.tanks == 0 and hasRoom and state.points >= GuideRules.TankCost and nearShop then
		return shop(
			"buyTank",
			"BUY A TANK",
			"Pick BUY on Tank. It guards your city.",
			"Go to the blue stand at your factory. A tank guards your city on its own."
		)
	elseif state.gunsHeld < GuideRules.GunGoal and state.freeGun then
		return {
			id = "guns",
			title = `TAKE {GuideRules.GunGoal} GUNS  ({state.gunsHeld}/{GuideRules.GunGoal})`,
			detail = if state.mode == "Tank" or state.mode == "Mobility"
				then "Go to a gun and stop in its ring until it is yours. Guns earn points."
				else "Stand in a gun's ring. It fires on its own and earns points.",
			target = state.freeGun,
			targetName = "GUN",
			progress = state.gunsHeld / GuideRules.GunGoal,
		}
	elseif state.gunsHeld < GuideRules.GunGoal and state.brokenGun then
		return {
			id = "rebuild",
			title = "REBUILD A GUN",
			detail = `Go up to the wreck and {lowerFirst(controls.board)}. It costs less than a new gun.`,
			target = state.brokenGun,
			targetName = "WRECK",
		}
	elseif state.retreat == "Returning" then
		return {
			id = "ready",
			title = "GET READY",
			detail = "It is coming back! Fix your guns and buy more units.",
		}
	elseif prepare then
		return prepare
	elseif state.isYoung and takeAirbase and not isLearning then
		return takeAirbase
	elseif
		state.isYoung
		and not isLearning
		and state.gunsHeld >= GuideRules.GunGoal
		and (state.kaijuDistance or math.huge) < GuideRules.HuntReach
	then
		-- Only once the guns are up: these minutes are there to build the city's defence.
		return {
			id = "hunt",
			title = "HUNT IT WHILE IT IS SMALL",
			detail = "Follow the red marker. Every hit pays double until it evolves.",
		}
	elseif treasure and canGo and state.gunsHeld >= GuideRules.GunGoal then
		return {
			id = "treasure",
			title = `TREASURE AT THE {string.upper(treasure.name)}`,
			detail = if state.mode == "OnFoot" and treasure.distance > 180
				then `First one there keeps it! Go up to a vehicle and {lowerFirst(controls.board)}.`
				else "First one there keeps it! Follow the gold marker and stand in the ring.",
		}
	elseif state.allyName and state.allyPosition then
		local near = (state.allyDistance or math.huge) < GuideRules.AtTheirSide
		return {
			id = "help",
			title = `HELP {string.upper(state.allyName)}`,
			detail = if near
				then `Aim at {state.kaijuName}'s yellow spots. You can use your teammate's guns.`
				elseif
					state.mode == "OnFoot"
				then `{state.kaijuName} is attacking it. Go up to a vehicle and {lowerFirst(
					controls.board
				)} to ride there.`
				elseif
					state.mode == "Turret"
				then `{state.kaijuName} is attacking it. Your guns can manage without you.`
				else `Go to the marker and hit {state.kaijuName}'s yellow spots.`,
			target = if near then nil else state.allyPosition,
			targetName = "HELP HERE",
		}
	elseif wild and not isComing and canReach(wild, state.mode == "Mobility") then
		return {
			id = "wild",
			title = `RACE TO {string.upper(wild.name)}`,
			detail = if state.mode == "OnFoot" and wild.distance > 180
				then `Go up to a vehicle and {lowerFirst(controls.board)}. First to the green marker gets {wild.points or 0} points!`
				else `Get to the green marker before the kaiju. It pays {wild.points or 0} points!`,
		}
	elseif isLearning then
		-- No errands: the first of its young are about to come for their guns.
		return {
			id = "ready",
			title = "GET READY",
			detail = `{state.kaijuName} is coming. Stay near your guns and save up for more units.`,
		}
	elseif takeAirbase and (state.points < GuideRules.TankCost or not worthTheWalk) then
		return takeAirbase
	elseif state.nest and not isComing and state.nest.distance < GuideRules.NestReach then
		return {
			id = "nest",
			title = "BREAK THE SKY NEST",
			detail = "Shoot its eggs! Each one pays points, and no more flyers hatch.",
			target = state.nest.position,
			targetName = "SKY NEST",
		}
	elseif state.tier < 2 and state.points >= GuideRules.TierTwoCost and worthTheWalk then
		return shop(
			"upgrade",
			"UPGRADE YOUR FACTORY",
			`Pick UPGRADE. It unlocks {if state.isDeep then "attack subs" else "gunships"}.`,
			`Go to the blue stand and pick UPGRADE. It unlocks {if state.isDeep
				then "attack subs"
				else "gunships"} and more units.`
		)
	elseif
		airbase
		and airbase.isOpen
		and not state.hasFlown
		and state.points >= GuideRules.JetCost
	then
		return {
			id = "fly",
			title = "FLY A PLANE",
			detail = `Go to your airbase and {lowerFirst(controls.board)}. It costs {GuideRules.JetCost} points.`,
			target = airbase.position,
			targetName = "AIRBASE",
		}
	elseif hasRoom and state.points >= GuideRules.TankCost and worthTheWalk then
		local step = shop(
			"army",
			`BUILD YOUR ARMY  ({state.units}/{state.capacity})`,
			"Pick a unit to buy.",
			`You have {state.points} points to spend at your factory's blue stand.`
		)
		step.progress = if state.capacity > 0 then state.units / state.capacity else nil
		return step
	elseif takeAirbase then
		return takeAirbase
	elseif not state.hasHitWeakSpot and state.kaijuSpotted then
		return {
			id = "strike",
			title = "HUNT THE KAIJU",
			detail = "Follow the red marker. Stay back and hit its yellow spots.",
		}
	end
	return {
		id = "ready",
		title = "GET READY",
		detail = `{state.kaijuName} is coming. Stay near your guns and save up for more units.`,
	}
end

function GuideRules.Kaiju(state: KaijuState): Step
	local controls = CONTROLS[state.input]
	if state.evolutionReady then
		return {
			id = "evolve",
			title = "YOU CAN EVOLVE!",
			detail = `{controls.pick} and pick what to become.`,
		}
	end
	local coreDistance = state.coreDistance or math.huge
	local settlementDistance = state.settlementDistance or math.huge
	local coreName = string.upper(state.coreName or "the city")
	local special = string.upper(state.specialName)
	-- The touch button carries the name of the attack.
	local useSpecial = if state.input == "Touch"
		then `{controls.special} {special}`
		else controls.special
	local power = string.upper(state.powerName)
	local usePower = if state.input == "Touch" then `{controls.power} {power}` else controls.power

	-- Whoever has broken a core without these attacks does not need telling.
	local isLearning = state.coresLeft == state.coresTotal
	local current = state.current
	local inTown = settlementDistance
		< GuideRules.InTown
			+ (if current == "smash" or current == "special" or current == "power" then 50 else 0)
	local hurtBelow = if current == "rest" then GuideRules.Rested else GuideRules.BadlyHurt
	local generatorDistance = state.generatorDistance or math.huge
	-- Whichever of the two is nearer: a kaiju at either wants to know about both.
	local siteDistance = math.min(coreDistance, generatorDistance)

	local stage = state.stage
	local treasure = state.treasure
	local wild, nest = state.wild, state.nest
	-- Its buttons first, in a first round, and then one thing after another. Whoever stands in a
	-- ring is told about it all the same.
	if wild and not wild.inRing and stage ~= nil and stage ~= "Open" then
		wild = nil
	end
	if treasure and not treasure.inRing and (stage == "First" or stage == "Learning") then
		treasure = nil
	end
	if state.isLastMinute then
		-- There is no time left to heal, or for anything that lies outside the city.
		hurtBelow = 0
		wild = if wild and wild.inRing then wild else nil
		treasure = if treasure and treasure.inRing then treasure else nil
		nest = nil
	end
	local canRip = not state.isYoung
		and not state.generatorDistance
		and state.cityLeft
		and state.cityLeft <= GuideRules.HeartShare
		and coreDistance < HEART_REACH
	local goHome: Step? = if wild
			and canReach(wild)
			and not state.wayOut
		then {
			id = "wild",
			title = `GO TO {string.upper(wild.name)}`,
			detail = "Follow the green marker and stand in the ring. It heals you and calls a free pack.",
		}
		else nil
	if wild and wild.inRing then
		return {
			id = "wild",
			title = "YOU ARE HOME",
			detail = "Stay in the ring. It heals you and helps you evolve.",
			progress = wild.progress,
		}
	elseif state.isLastMinute and not state.isYoung and (state.isRuin or not canRip) then
		return {
			id = "core",
			title = "ALL OR NOTHING!",
			detail = if state.isRuin
				then "Everything hits harder now. Flatten the city!"
				elseif
					state.generatorDistance
				then "Everything hits harder now. Smash the power station, then the core!"
				else "Everything hits harder now. Smash the core!",
			progress = if state.isRuin then 1 - (state.cityLeft or 1) else nil,
		}
	elseif goHome and (state.health or 1) < hurtBelow then
		-- It heals far more there than by keeping out of the way.
		return goHome
	elseif (state.health or 1) < hurtBelow and coreDistance > 140 then
		return {
			id = "rest",
			title = if state.isAway then "GETTING STRONGER" else "GET OUT OF THE CITY",
			detail = if state.isAway
				then "You heal fast out here. Go back in when you are strong!"
				else "Sprint away! You heal fast out in the country.",
			progress = state.health,
		}
	elseif
		state.generatorDistance
		and not state.isYoung
		and siteDistance < (if current == "generator" then 440 else 380)
	then
		return {
			id = "generator",
			title = "BREAK THE POWER STATION",
			detail = `{controls.smash} next to it. It holds up the core's shield.`,
		}
	elseif
		state.isRuin
		and not state.isYoung
		and coreDistance < (if current == "core" then 520 else 430)
	then
		return {
			id = "core",
			title = "FLATTEN THE CITY",
			detail = `{controls.smash} next to buildings. One that falls damages the ones beside it!`,
			progress = 1 - (state.cityLeft or 1),
		}
	elseif canRip then
		return {
			id = "core",
			title = "RIP OUT ITS HEART!",
			detail = `{controls.rip} next to the glowing tower. Then throw it!`,
		}
	elseif not state.isYoung and coreDistance < (if current == "core" then 360 else 300) then
		return {
			id = "core",
			title = "BREAK THE CORE",
			detail = `{controls.smash} next to the glowing tower. Breaking it heals you.`,
		}
	elseif goHome and state.hasBroken and not inTown then
		-- Not before its first smash: that is what it came for, and what teaches the rest.
		return goHome
	elseif treasure and treasure.inRing then
		return {
			id = "treasure",
			title = "TAKE THE TREASURE",
			detail = "Stay in the ring. It makes you stronger for the whole round!",
			progress = treasure.progress,
		}
	elseif nest and nest.inRing then
		return {
			id = "nest",
			title = "WAKE THE NEST",
			detail = "Stay in the ring. What hatches here flies with you and fights for you.",
			progress = nest.progress,
		}
	elseif
		treasure
		and state.hasBroken
		and not inTown
		and treasure.distance < KAIJU_TREASURE_REACH
	then
		return {
			id = "treasure",
			title = `TREASURE AT THE {string.upper(treasure.name)}`,
			detail = "Get there before the commanders do! Follow the gold marker.",
		}
	elseif not state.hasBroken then
		local toOutpost = if state.outpost then state.outpostDistance or math.huge else math.huge
		if inTown or toOutpost < GuideRules.InTown + (if current == "smash" then 50 else 0) then
			return {
				id = "smash",
				title = "SMASH A BUILDING",
				detail = `{controls.smash} next to a building. Breaking things gives you energy.`,
			}
		end
		-- The first thing to flatten, long before the first town.
		if toOutpost < GuideRules.OutpostSeen + (if current == "outpost" then 60 else 0) then
			return {
				id = "outpost",
				title = "SMASH THE OUTPOST!",
				detail = `{controls.walk} and follow the marker. Smash buildings there.`,
				target = state.outpost,
				targetName = "OUTPOST",
			}
		end
		if state.wayOut then
			return {
				id = "leave",
				title = `LEAVE {string.upper(state.lairName or "the Lair")}`,
				detail = if stage ~= nil
					then `{controls.walk} and follow the marker. {controls.run} to go faster!`
					else `{controls.walk} and follow the marker through the gap in the rocks.`,
				target = state.wayOut,
				targetName = "WAY OUT",
			}
		end
		return {
			id = "walk",
			title = `WALK TO {string.upper(state.settlementName or "the nearest town")}`,
			detail = if stage ~= nil
				then `{controls.walk} and follow the marker. {controls.run} to go faster!`
				else `{controls.walk} and follow the marker. Smash buildings there.`,
			target = state.settlementPosition,
			targetName = string.upper(state.settlementName or "town"),
		}
	elseif not state.hasUsedSpecial and inTown and isLearning then
		return {
			id = "special",
			title = `USE YOUR {special}`,
			detail = if special == "ROCKS"
				then `{useSpecial}, then aim. The rocks lock on to enemy vehicles.`
				elseif
					special == "STARS"
				then `{useSpecial}, then aim. The stars chase planes and helicopters.`
				else `{useSpecial}, then aim. It locks on to enemy vehicles.`,
		}
	elseif not state.hasUsedPower and inTown and isLearning then
		return {
			id = "power",
			title = `TRY YOUR {power}`,
			detail = if power == "QUAKE"
				then `{usePower}. It hits everything around you.`
				elseif
					power == "WHIRLPOOL"
				then `Aim at a group, then {lowerFirst(usePower)}. It drags them in.`
				elseif
					power == "LIFT"
				then `{usePower}. Everything near you flies up, then slams back down.`
				else `{usePower}. It knocks missiles away and stops guns for a moment.`,
		}
	elseif not state.hasCharged and isLearning then
		return {
			id = "charge",
			title = "TRY A CHARGE",
			detail = `{controls.charge} to rush forward. Great for tanks and walls.`,
		}
	elseif state.canTakeCar and not state.hasThrownCar and isLearning then
		return {
			id = "car",
			title = "THROW A CAR",
			detail = `Go near a car and {lowerFirst(controls.car)}. Aim, then do it again to throw.`,
		}
	elseif state.canCallBrood and not state.hasCalledBrood then
		return {
			id = "brood",
			title = "CALL YOUR PACK",
			detail = `{controls.brood} when the button is full. They bite guns and tanks and bring energy back.`,
		}
	elseif state.hasSlammed == false and inTown and isLearning then
		return {
			id = "slam",
			title = "TRY A BODY SLAM",
			-- The alien's jump is a leap, and its button says so.
			detail = `{if special == "STARS" and state.input == "Touch"
				then "Tap LEAP"
				else controls.jump}, then {lowerFirst(controls.smash)} while you are in the air.`,
		}
	elseif state.hasRun == false and not inTown and isLearning then
		return {
			id = "run",
			title = "TRY RUNNING",
			detail = `{controls.run}. Run straight through small buildings to flatten them!`,
			target = if state.isYoung then state.settlementPosition else nil,
			targetName = string.upper(state.settlementName or "town"),
		}
	end
	local goal = state.nextEvolutionAt
	if state.isYoung then
		local town = string.upper(state.settlementName or "the nearest town")
		return {
			id = "grow",
			title = if inTown then `SMASH UP {town}` else `GO TO {town}`,
			detail = if inTown
				then "Fill the energy bar to evolve. Then you can attack a city."
				else "Cities are too tough for you yet. Smash a town to evolve.",
			target = if inTown then nil else state.settlementPosition,
			targetName = town,
			progress = if goal and goal > 0 then math.min(1, state.energy / goal) else nil,
		}
	end
	-- On its way to a city, with nothing about it that needs doing first.
	if
		nest
		and not state.hasWokenNest
		and not inTown
		and not state.wayOut
		and (stage == nil or stage == "Open")
		and nest.distance < (if current == "nest" then 1100 else 900)
	then
		return {
			id = "nest",
			title = "WAKE A SKY NEST",
			detail = "Stand in its ring. It hatches flyers that fight planes for you.",
			target = nest.position,
			targetName = "SKY NEST",
		}
	end
	local step: Step = {
		id = "city",
		title = `ATTACK {coreName}  ({state.coresTotal - state.coresLeft}/{state.coresTotal})`,
		-- Nearly there: how to get in is worth more now than where to go.
		detail = if siteDistance < GuideRules.SneakFrom
			then "Guns and tanks have to see you first. Come in from the side or behind buildings."
			elseif
				state.generatorDistance
			then "Follow the blue marker. Break the power station, then the core."
			elseif
				state.isRuin
			then "Follow the blue marker. Flatten every city before time runs out."
			else "Follow the blue marker. Break every core before time runs out.",
	}
	if goal and goal > 0 and inTown then
		local energy = math.min(state.energy, goal)
		step.detail = if state.isRuin
			then `Break buildings to evolve ({energy}/{goal} energy), then flatten a city.`
			else `Break buildings to evolve ({energy}/{goal} energy), then hit the core.`
	end
	return step
end

-- Whether a step has been carried out, as opposed to overtaken by something more
-- urgent. Only these are worth a tick.
function GuideRules.IsCommanderStepDone(id: string, state: CommanderState): boolean
	if id == "factory" or id == "depot" then
		return state.factoryOpen
	elseif id == "buyTank" then
		return state.tanks > 0
	elseif id == "guns" or id == "rebuild" then
		return state.gunsHeld >= GuideRules.GunGoal
	elseif id == "upgrade" then
		return state.tier >= 2
	elseif id == "manGun" then
		return state.mode == "Turret"
	elseif id == "ride" then
		-- A jet goes by the same mode as a tank.
		return (state.mode == "Tank" or state.mode == "Mobility") and state.jet == nil
	elseif id == "young" then
		return state.young == nil
	elseif id == "climb" then
		return state.hasClimbed == true
	elseif id == "airbase" then
		return state.airbase ~= nil and state.airbase.isOpen
	elseif id == "nest" then
		return state.nest == nil
	elseif id == "fly" then
		return state.jet ~= nil
	elseif id == "jetTurn" then
		return state.jet == "Lock"
	elseif id == "jetLock" then
		return state.jet == "Fight"
	end
	return false
end

function GuideRules.IsKaijuStepDone(id: string, state: KaijuState): boolean
	if id == "leave" then
		return state.wayOut == nil
	elseif id == "walk" then
		return (state.settlementDistance or math.huge) < GuideRules.InTown
	elseif id == "outpost" then
		-- Not for getting there: the card says SMASH, so "Done!" on arrival is a lie.
		return state.hasBroken
	elseif id == "smash" then
		return state.hasBroken
	elseif id == "special" then
		return state.hasUsedSpecial
	elseif id == "power" then
		return state.hasUsedPower
	elseif id == "car" then
		return state.hasThrownCar
	elseif id == "brood" then
		return state.hasCalledBrood
	elseif id == "charge" then
		return state.hasCharged
	elseif id == "slam" then
		return state.hasSlammed == true
	elseif id == "run" then
		return state.hasRun == true
	elseif id == "evolve" then
		return not state.evolutionReady
	end
	return false
end

-- The three lines shown before a round, for whoever is about to play that side.
function GuideRules.Briefing(
	isKaiju: boolean,
	cities: number,
	place: string,
	isRuin: boolean?
): { string }
	if isRuin then
		return if isKaiju
			then {
				"TOTAL DESTRUCTION! There are no cores. Whole cities have to fall.",
				"Smash a town for energy and evolve. Then you can attack a city.",
				"Falling buildings damage the ones beside them. Knock them down in rows!",
			}
			else {
				"TOTAL DESTRUCTION! There are no cores. The kaiju wants your whole city.",
				"Fight it at the edge of the city, and use REPAIR CITY before damaged buildings fall.",
				if cities <= 1
					then `Beat the kaiju, or hold {place} until time runs out.`
					else "Beat the kaiju, or keep one city standing until time runs out.",
			}
	end
	if isKaiju then
		return {
			"Smash a town for energy and evolve. Then you can attack a city.",
			"Break a city's power station to drop its shield. Then break its core.",
			if cities == 1
				then "Break the core before time runs out to win."
				else `Break all {cities} cores before time runs out to win.`,
		}
	end
	return {
		"Your power station holds up your shield. Two guns help you guard it!",
		"Get your city ready first: take guns, buy tanks, upgrade them.",
		if cities <= 1
			then `Beat the kaiju, or hold {place} until time runs out.`
			else "Beat the kaiju, or keep one city standing until time runs out.",
	}
end

return table.freeze(GuideRules)
