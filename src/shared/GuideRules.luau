--!strict

-- Decides the one thing a player should be told to do next. Plain values in, one
-- step out, so every rule can be tested outside Roblox. Rules are looked at from
-- the top on every update: a player who skips ahead, or comes back after losing
-- a factory, is always told about where they are now and never walked through a
-- script. Distances are in studs and all thresholds are provisional.
local GuideRules = {}

export type Input = "Touch" | "Keyboard" | "Gamepad"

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
	ownGun: Vector3?,
	ownGunDistance: number?,
	points: number,
	tier: number,
	units: number,
	capacity: number,
	tanks: number,
	scouts: number,
	shopOpen: boolean,
	kaijuSpotted: boolean,
	-- From the kaiju to this commander's core.
	kaijuToCore: number?,
	kaijuName: string,
	hasHitWeakSpot: boolean,
	-- The step on the card now. Its limits are wider than those for starting it, so
	-- that standing on a boundary does not swap two steps back and forth.
	current: string?,
}

export type KaijuState = {
	input: Input,
	specialName: string,
	evolutionReady: boolean,
	hasBroken: boolean,
	hasCharged: boolean,
	hasUsedSpecial: boolean,
	energy: number,
	nextEvolutionAt: number?,
	coresLeft: number,
	coresTotal: number,
	coreName: string?,
	coreDistance: number?,
	-- The nearest town or city, and how far its outer buildings are.
	settlementName: string?,
	settlementPosition: Vector3?,
	settlementDistance: number?,
	-- 0 to 1, and whether this kaiju heals by getting away from the guns.
	health: number?,
	canRest: boolean?,
	-- The nearest gap in the crater wall, while the kaiju is still behind it.
	wayOut: Vector3?,
	-- As for a commander.
	current: string?,
}

GuideRules.GunGoal = 3
-- The kaiju this near the core means fight now, whatever is still unfinished.
GuideRules.AlarmDistance = 620
GuideRules.AlarmMargin = 120
-- This near and it is hitting the core.
GuideRules.CoreInReach = 170
GuideRules.FinishCaptureDistance = 120
GuideRules.BadlyHurt = 0.35
GuideRules.Rested = 0.5
-- This near its outer buildings, a kaiju is in town.
GuideRules.InTown = 60
GuideRules.TankCost = 90
GuideRules.ScoutCost = 40
GuideRules.TierTwoCost = 200

local CONTROLS: { [Input]: { [string]: string } } = table.freeze({
	Touch = table.freeze({
		shop = "Tap UNITS",
		shoot = "Tap FIRE",
		board = "Tap the prompt",
		smash = "Tap SMASH",
		charge = "Tap CHARGE",
		special = "Tap",
		walk = "Push the left stick",
		pick = "Tap a card",
	}),
	Keyboard = table.freeze({
		shop = "Press B",
		shoot = "Click",
		board = "Press E",
		smash = "Click",
		charge = "Press Q",
		special = "Press R",
		walk = "Hold W",
		pick = "Press 1, 2 or 3",
	}),
	Gamepad = table.freeze({
		shop = "Press D-pad left",
		shoot = "Pull RT",
		board = "Press X",
		smash = "Pull RT",
		charge = "Pull LT",
		special = "Press X",
		walk = "Push the left stick",
		pick = "Press D-pad left, down or right",
	}),
})

local ALARM_STEPS: { [string]: boolean } =
	table.freeze({ shoot = true, manGun = true, fight = true })

function GuideRules.IsAlarm(id: string?): boolean
	return id ~= nil and ALARM_STEPS[id] == true
end

function GuideRules.Commander(state: CommanderState): Step
	local controls = CONTROLS[state.input]
	local toCore = state.kaijuToCore or math.huge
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

	if alarm then
		if state.mode == "Turret" then
			return {
				id = "shoot",
				title = "SHOOT THE GLOWING SPOTS",
				detail = "Huge damage! Hold the button down to keep shooting.",
			}
		elseif state.mode == "Tank" then
			return {
				id = "shoot",
				title = "SHOOT THE GLOWING SPOTS",
				detail = `{controls.shoot}! Back off if {state.kaijuName} runs at you.`,
			}
		elseif state.mode == "Mobility" then
			return {
				id = "fight",
				title = "DEFEND YOUR CORE",
				detail = `Get there, then get out and shoot {state.kaijuName}'s glowing spots.`,
			}
		elseif state.ownGun and (state.ownGunDistance or math.huge) < 260 then
			return {
				id = "manGun",
				title = "GET ON A GUN",
				detail = `{state.kaijuName} is close! {controls.board} by the gun to aim it.`,
				target = state.ownGun,
				targetName = "YOUR GUN",
			}
		end
		return {
			id = "fight",
			title = if toCore < GuideRules.CoreInReach
				then "IT IS AT YOUR CORE!"
				else "DEFEND YOUR CORE",
			detail = `Aim at {state.kaijuName}'s glowing spots. {controls.shoot}!`,
		}
	end

	local hasRoom = state.units < state.capacity
	if state.factoryLost then
		return {
			id = "depot",
			title = "REBUILD YOUR FACTORY",
			detail = `{controls.shop} to rebuild your factory. Costs 200 points.`,
		}
	elseif not state.factoryOpen then
		local near = (state.factoryDistance or math.huge) < 45
		return {
			id = "factory",
			title = if near then "HOLD THE RING" else "CAPTURE YOUR FACTORY",
			detail = if near
				then "Stay inside until the bar is full. Your first tank is free."
				elseif
					state.mode == "OnFoot" and (state.factoryDistance or 0) > 180
				then `{controls.board} beside a vehicle. It is a fast ride to your factory.`
				elseif state.mode == "Mobility" then "Go to the marker, get out, stand in the ring."
				else "Follow the marker and stand in the ring.",
			target = if near then nil else state.factoryPosition,
			targetName = "FACTORY",
			progress = state.factoryProgress,
		}
	elseif state.tanks == 0 and hasRoom and state.points >= GuideRules.TankCost then
		return {
			id = "buyTank",
			title = "BUY A TANK",
			detail = if state.shopOpen
				then "Choose BUY on Tank. It guards your city on its own."
				else `{controls.shop} to buy a tank. It guards your city on its own.`,
		}
	elseif state.gunsHeld < GuideRules.GunGoal and state.freeGun then
		return {
			id = "guns",
			title = `TAKE {GuideRules.GunGoal} GUNS  ({state.gunsHeld}/{GuideRules.GunGoal})`,
			detail = "Stand in a gun's ring. It fires on its own and earns points.",
			target = state.freeGun,
			targetName = "GUN",
			progress = state.gunsHeld / GuideRules.GunGoal,
		}
	elseif
		not state.kaijuSpotted
		and state.scouts == 0
		and hasRoom
		and state.points >= GuideRules.ScoutCost
	then
		return {
			id = "scout",
			title = "FIND THE KAIJU",
			detail = `{controls.shop} to buy a scout drone. It finds and tracks {state.kaijuName}.`,
		}
	elseif state.tier < 2 and state.points >= GuideRules.TierTwoCost then
		return {
			id = "upgrade",
			title = "UPGRADE YOUR FACTORY",
			detail = `{controls.shop}, pick UPGRADE. Unlocks gunships and more units.`,
		}
	elseif hasRoom and state.points >= GuideRules.TankCost then
		return {
			id = "army",
			title = `BUILD YOUR ARMY  ({state.units}/{state.capacity})`,
			detail = `You have {state.points} points. {controls.shop} to buy more units.`,
			progress = if state.capacity > 0 then state.units / state.capacity else nil,
		}
	elseif not state.hasHitWeakSpot and state.kaijuSpotted then
		return {
			id = "strike",
			title = "HUNT THE KAIJU",
			detail = "Follow the red marker. Stay back and hit its glowing spots.",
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
			title = "CHOOSE AN EVOLUTION",
			detail = `{controls.pick}. It lasts for the rest of the round.`,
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

	-- Whoever has broken a core without these attacks does not need telling.
	local isLearning = state.coresLeft == state.coresTotal
	local current = state.current
	local inTown = settlementDistance
		< GuideRules.InTown + (if current == "smash" or current == "special" then 50 else 0)
	local hurtBelow = if current == "rest" then GuideRules.Rested else GuideRules.BadlyHurt

	if state.canRest and (state.health or 1) < hurtBelow and coreDistance > 140 then
		return {
			id = "rest",
			title = "LOW HEALTH",
			detail = "Get away from the guns. You heal when you are safe.",
			progress = state.health,
		}
	elseif coreDistance < (if current == "core" then 360 else 300) then
		return {
			id = "core",
			title = "BREAK THE CORE",
			detail = `{controls.smash} next to the glowing tower. Breaking it heals you.`,
		}
	elseif not state.hasBroken then
		if inTown then
			return {
				id = "smash",
				title = "SMASH A BUILDING",
				detail = `{controls.smash} next to a building. Breaking things gives you energy.`,
			}
		end
		if state.wayOut then
			return {
				id = "leave",
				title = "LEAVE THE VOLCANO",
				detail = `{controls.walk} and follow the marker through the gap in the rocks.`,
				target = state.wayOut,
				targetName = "WAY OUT",
			}
		end
		return {
			id = "walk",
			title = `WALK TO {string.upper(state.settlementName or "the nearest town")}`,
			detail = `{controls.walk} and follow the marker. Smash buildings there.`,
			target = state.settlementPosition,
			targetName = string.upper(state.settlementName or "town"),
		}
	elseif not state.hasUsedSpecial and inTown and isLearning then
		return {
			id = "special",
			title = `USE YOUR {special}`,
			detail = if special == "QUAKE"
				then `{useSpecial}. Hits everything around you.`
				else `{useSpecial} and aim. Reaches right across the city.`,
		}
	elseif not state.hasCharged and isLearning then
		return {
			id = "charge",
			title = "TRY A CHARGE",
			detail = `{controls.charge} to rush forward. Great for tanks and walls.`,
		}
	end
	local step: Step = {
		id = "city",
		title = `ATTACK {coreName}  ({state.coresTotal - state.coresLeft}/{state.coresTotal})`,
		detail = "Follow the blue marker. Break every core before time runs out.",
	}
	local goal = state.nextEvolutionAt
	if goal and goal > 0 and inTown then
		step.detail =
			`Break buildings to evolve ({math.min(state.energy, goal)}/{goal} energy), then hit the core.`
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
	elseif id == "guns" then
		return state.gunsHeld >= GuideRules.GunGoal
	elseif id == "scout" then
		return state.scouts > 0
	elseif id == "upgrade" then
		return state.tier >= 2
	elseif id == "manGun" then
		return state.mode == "Turret"
	end
	return false
end

function GuideRules.IsKaijuStepDone(id: string, state: KaijuState): boolean
	if id == "leave" then
		return state.wayOut == nil
	elseif id == "walk" then
		return (state.settlementDistance or math.huge) < GuideRules.InTown
	elseif id == "smash" then
		return state.hasBroken
	elseif id == "special" then
		return state.hasUsedSpecial
	elseif id == "charge" then
		return state.hasCharged
	elseif id == "evolve" then
		return not state.evolutionReady
	end
	return false
end

-- The three lines shown before a round, for whoever is about to play that side.
function GuideRules.Briefing(isKaiju: boolean, cities: number, place: string): { string }
	if isKaiju then
		return {
			"Smash buildings for energy to evolve.",
			"March into a city and break its glowing core.",
			if cities == 1
				then "Break the core before time runs out to win."
				else `Break all {cities} cores before time runs out to win.`,
		}
	end
	return {
		"Stand in the rings to capture your factory and guns.",
		"Buy tanks. Shoot the kaiju's glowing spots.",
		`Beat the kaiju, or hold {place} until time runs out.`,
	}
end

return table.freeze(GuideRules)
