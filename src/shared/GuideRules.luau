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
}

GuideRules.GunGoal = 3
-- The kaiju this near the core means fight now, whatever is still unfinished.
GuideRules.AlarmDistance = 620
-- This near and it is hitting the core.
GuideRules.CoreInReach = 170
GuideRules.FinishCaptureDistance = 120
GuideRules.BadlyHurt = 0.35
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

function GuideRules.Commander(state: CommanderState): Step
	local controls = CONTROLS[state.input]
	local toCore = state.kaijuToCore or math.huge
	local alarm = state.kaijuSpotted and toCore < GuideRules.AlarmDistance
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
				detail = "They hurt it far more than anywhere else. Hold fire to keep shooting.",
			}
		elseif state.mode == "Tank" then
			return {
				id = "shoot",
				title = "SHOOT THE GLOWING SPOTS",
				detail = `{controls.shoot} to fire. Back off when {state.kaijuName} runs at you.`,
			}
		elseif state.ownGun and (state.ownGunDistance or math.huge) < 260 then
			return {
				id = "manGun",
				title = "GET ON A GUN",
				detail = `{state.kaijuName} is at your city. {controls.board} beside the gun to aim it yourself.`,
				target = state.ownGun,
				targetName = "YOUR GUN",
			}
		end
		return {
			id = "fight",
			title = if toCore < GuideRules.CoreInReach
				then "IT IS AT YOUR CORE!"
				else "STOP IT REACHING THE CORE",
			detail = `{controls.shoot} at {state.kaijuName}'s glowing spots. They hurt it most.`,
		}
	end

	if state.factoryLost then
		return {
			id = "depot",
			title = "START YOUR FACTORY AGAIN",
			detail = `{controls.shop} and set up a depot in the ruins. It costs 200 points.`,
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
				then `It builds your tanks. {controls.board} to take a vehicle: it is a long walk.`
				elseif
					state.mode == "Mobility"
				then "Go to the marker, get out, and stand in the ring."
				else "Follow the marker and stand in the ring.",
			target = if near then nil else state.factoryPosition,
			targetName = "FACTORY",
			progress = state.factoryProgress,
		}
	elseif state.tanks == 0 and state.points >= GuideRules.TankCost then
		return {
			id = "buyTank",
			title = "BUY A TANK",
			detail = if state.shopOpen
				then "Choose BUY next to Tank. It guards your city by itself."
				else `{controls.shop} to open the factory shop. Tanks guard your city by themselves.`,
		}
	elseif state.gunsHeld < GuideRules.GunGoal and state.freeGun then
		return {
			id = "guns",
			title = `TAKE {GuideRules.GunGoal} GUNS  ({state.gunsHeld}/{GuideRules.GunGoal})`,
			detail = "Stand in the ring beside a gun. It then shoots by itself, and you earn points.",
			target = state.freeGun,
			targetName = "GUN",
			progress = state.gunsHeld / GuideRules.GunGoal,
		}
	elseif
		not state.kaijuSpotted
		and state.scouts == 0
		and state.points >= GuideRules.ScoutCost
	then
		return {
			id = "scout",
			title = "FIND THE KAIJU",
			detail = `{controls.shop} and buy a scout drone. It looks for {state.kaijuName} and follows it.`,
		}
	elseif state.tier < 2 and state.points >= GuideRules.TierTwoCost then
		return {
			id = "upgrade",
			title = "UPGRADE YOUR FACTORY",
			detail = `{controls.shop} and choose UPGRADE. You get gunships and room for more units.`,
		}
	elseif state.units < state.capacity and state.points >= GuideRules.TankCost then
		return {
			id = "army",
			title = `BUILD YOUR ARMY  ({state.units}/{state.capacity})`,
			detail = `You have {state.points} points. {controls.shop} to buy more units.`,
			progress = if state.capacity > 0 then state.units / state.capacity else nil,
		}
	elseif not state.hasHitWeakSpot and state.kaijuSpotted then
		return {
			id = "strike",
			title = "GO AND FIGHT IT",
			detail = "Follow the red marker. Aim for the glowing spots, and keep your distance.",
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

	if state.canRest and (state.health or 1) < GuideRules.BadlyHurt and coreDistance > 140 then
		return {
			id = "rest",
			title = "YOU ARE BADLY HURT",
			detail = "Get away from the guns. You heal when nothing is hitting you.",
			progress = state.health,
		}
	elseif coreDistance < 300 then
		return {
			id = "core",
			title = "BREAK THE CORE",
			detail = `Stand next to the glowing tower and {string.lower(controls.smash)}. Breaking it heals you.`,
		}
	elseif not state.hasBroken then
		if settlementDistance < 60 then
			return {
				id = "smash",
				title = "SMASH A BUILDING",
				detail = `{controls.smash} when you are next to one. Breaking things gives you energy.`,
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
			detail = `{controls.walk} and follow the marker. There are buildings to break there.`,
			target = state.settlementPosition,
			targetName = string.upper(state.settlementName or "town"),
		}
	elseif not state.hasUsedSpecial and settlementDistance < 60 and isLearning then
		return {
			id = "special",
			title = `USE YOUR {special}`,
			detail = if special == "QUAKE"
				then `{useSpecial}. It hits everything around you.`
				else `{useSpecial} and aim. It reaches right across a city.`,
		}
	elseif not state.hasCharged and isLearning then
		return {
			id = "charge",
			title = "TRY A CHARGE",
			detail = `{controls.charge} to rush forward. Use it to catch tanks and break walls.`,
		}
	end
	local step: Step = {
		id = "city",
		title = `GO TO {coreName}  ({state.coresTotal - state.coresLeft}/{state.coresTotal} CORES BROKEN)`,
		detail = "Follow the blue marker. Break every core before the clock runs out.",
	}
	local goal = state.nextEvolutionAt
	if goal and goal > 0 and settlementDistance < 60 then
		step.detail =
			`Break buildings to evolve: {math.min(state.energy, goal)} of {goal} energy. Then go for the core.`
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
		return (state.settlementDistance or math.huge) < 60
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
			"Smash buildings for energy. Energy lets you evolve.",
			"Walk into a city and break its glowing core.",
			if cities == 1
				then "Break the core before the clock runs out to win."
				else `Break all {cities} cores before the clock runs out to win.`,
		}
	end
	return {
		"Stand in the rings to capture your factory and guns.",
		"Buy tanks with your points. Shoot the kaiju's glowing spots.",
		`Kill it, or keep {place} standing until the clock runs out.`,
	}
end

return table.freeze(GuideRules)
