--!strict

-- Which engines are heard, what each sounds like and how hard it works. Pure arithmetic with
-- no game services, so tests/lune can run it. VehicleMotionController plays them.
-- Every number is provisional: see "How loud everything is" in docs/DECISIONS.md.
local VehicleContract = require(script.Parent.VehicleContract)

local EngineRules = {}

export type Kind = "Air" | "Ground" | "Jet"

-- So many of each at once, the nearest ones. More of them only add up to a noise.
EngineRules.Most = table.freeze({ Air = 3, Ground = 2, Jet = 1 })
-- How far off one still is a reason to. Shorter than Sfx carries it, or it would come on with
-- a jump.
EngineRules.Heard = table.freeze({ Air = 660, Ground = 350, Jet = 1000 })
-- How long after it last moved the engine goes off. What hovers never stops, and neither
-- does one that somebody sits in.
EngineRules.RunsOn = table.freeze({ Air = 1.5, Ground = 6, Jet = 1.5 })
-- What this player sits in is with them all the time, so there is less of it.
EngineRules.Own = 0.72
-- Studs a second at which an engine is flat out.
EngineRules.FlatOut = table.freeze({ Air = 60, Ground = 45, Jet = 160 })

-- One that is on already counts as this much nearer, or two side by side would take turns.
local STAYS = 0.85

local PITCH = table.freeze({
	Air = NumberRange.new(0.97, 1.1),
	Ground = NumberRange.new(0.82, 1.3),
	Jet = NumberRange.new(0.92, 1.15),
})
-- How loud one is that is doing nothing.
local IDLE = table.freeze({ Air = 0.8, Ground = 0.5, Jet = 0.8 })

export type Vehicle = {
	archetype: any,
	-- UnitContract.Units, for what comes out of a factory.
	unit: any,
	map: string,
	jet: string?,
}

function EngineRules.KindOf(archetype: any): Kind
	return if archetype == VehicleContract.Archetype.Jet
		then "Jet"
		elseif VehicleContract.Flies(archetype) then "Air"
		else "Ground"
end

-- What it is called in Sfx, and how high it is there.
function EngineRules.SoundOf(vehicle: Vehicle): (string, number)
	local kind = EngineRules.KindOf(vehicle.archetype)
	if kind == "Jet" then
		return vehicle.jet or "Jets", 1
	elseif kind == "Air" then
		local isScout = vehicle.unit == "Scout"
		if vehicle.map == "deep" then
			return "Screw", if isScout then 1.5 else 1
		elseif vehicle.map == "moon" then
			return "Thrusters", if isScout then 1.35 else 1
		elseif isScout then
			return "Drone", 1
		end
		-- The one without guns is smaller.
		return "Rotor",
			if vehicle.archetype == VehicleContract.Archetype.Helicopter then 0.95 else 1.1
	elseif vehicle.archetype == VehicleContract.Archetype.Tank then
		return "EngineTank", if vehicle.unit == "SiegeTank" then 0.84 else 1
	end
	return if vehicle.map == "moon" then "EngineRover" else "EngineCar", 1
end

-- What it sounds like when this player gets in, if there is anything to start.
EngineRules.StartOf = table.freeze({
	EngineTank = "StartTank",
	EngineCar = "StartCar",
	Rotor = "StartRotor",
}) :: { [string]: string }

function EngineRules.IsRunning(archetype: any, stillFor: number, isManned: boolean): boolean
	return isManned
		or archetype == VehicleContract.Archetype.Helicopter
		or stillFor < EngineRules.RunsOn[EngineRules.KindOf(archetype)]
end

export type Candidate = { kind: Kind, distance: number, isOwn: boolean, isOn: boolean }

-- Which of those that are running are heard, by their place in the list.
function EngineRules.Choose(candidates: { Candidate }): { [number]: boolean }
	local order = {} :: { { index: number, kind: Kind, at: number } }
	for index, each in candidates do
		local at = if each.isOwn then -1 else each.distance * (if each.isOn then STAYS else 1)
		if at < EngineRules.Heard[each.kind] then
			table.insert(order, { index = index, kind = each.kind, at = at })
		end
	end
	table.sort(order, function(a, b)
		return if a.at == b.at then a.index < b.index else a.at < b.at
	end)
	local chosen, count = {}, { Air = 0, Ground = 0, Jet = 0 }
	for _, each in order do
		if count[each.kind] < EngineRules.Most[each.kind] then
			count[each.kind] += 1
			chosen[each.index] = true
		end
	end
	return chosen
end

-- How hard it works, from 0 to 1.
function EngineRules.Effort(kind: Kind, pace: number): number
	return math.clamp(pace / EngineRules.FlatOut[kind], 0, 1)
end

function EngineRules.PitchAt(kind: Kind, effort: number): number
	local range = PITCH[kind]
	return range.Min + (range.Max - range.Min) * effort
end

function EngineRules.LoudAt(kind: Kind, effort: number, isOwn: boolean): number
	return (IDLE[kind] + (1 - IDLE[kind]) * effort) * (if isOwn then EngineRules.Own else 1)
end

return table.freeze(EngineRules)
