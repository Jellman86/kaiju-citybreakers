--!strict

-- What a kaiju does with its fists and its weight besides the plain blow. Three smashes in a
-- row are one fist, the other, and then both together, which lands much harder. A smash in the
-- middle of a jump brings it down on whatever is below. And a kaiju that runs goes through
-- cars and tanks instead of round them. The kaiju's own device and the server both go through
-- this, so what is swung on the screen is what lands. All numbers are provisional.
local BlowRules = {}

export type Blow = "Right" | "Left" | "Finish"
export type Chain = { step: number, at: number }

local BLOWS: { Blow } = { "Right", "Left", "Finish" }

-- The next blow has to follow within this time to be part of the same row.
BlowRules.ChainSeconds = 1.5
-- What the server allows on top of that, because of the trip there.
BlowRules.ChainGrace = 0.4

-- Both fists: how much harder, how much wider, and how far a vehicle under them slides.
BlowRules.Finish = table.freeze({
	Times = 2.3,
	Reach = 1.3,
	TurretTimes = 1.7,
	Slide = 52,
	SlideSeconds = 0.8,
	-- On its own device it takes a breath after this one.
	RestSeconds = 0.22,
})

BlowRules.Slam = table.freeze({
	CooldownSeconds = 3,
	-- It starts down from at least this high, or from as high as it got.
	LeastRise = 15,
	DiveSpeed = 210,
	-- How much of its speed along the ground it keeps.
	Keeps = 0.55,
	-- The server saw its feet at least this far off the ground, this recently.
	Clearance = 7,
	RememberSeconds = 0.9,
	-- As a ring of the quake is (Config.Combat.QuakeRings), but a street, not a district.
	Ring = table.freeze({
		radius = 58,
		damage = 11,
		turretDamage = 150,
		vehicleDamage = 95,
		humanDamage = 34,
		structures = 6,
	}),
	FlierShare = 0.34,
})

-- It has been thrown, and this is where it comes down: what stands there is crushed, and that
-- is food like any other.
BlowRules.Crash = table.freeze({
	radius = 62,
	damage = 15,
	turretDamage = 70,
	vehicleDamage = 70,
	humanDamage = 20,
	structures = 6,
})

BlowRules.Ram = table.freeze({
	-- From its middle, at the size that Config measures by: ahead of it and to either side.
	Ahead = 20,
	Aside = 15,
	Damage = 60,
	StunSeconds = 0.9,
	Slide = 78,
	SlideSeconds = 0.95,
	-- One vehicle is not hit again before this.
	RestSeconds = 1.2,
	-- How many low buildings go down in one step, instead of the usual number.
	Tramples = 5,
	-- And how much further to the sides it reaches for them.
	Wider = 1.25,
	-- A car in the street: how hard it is thrown, as a share of what the sea does.
	Car = 0.5,
})

function BlowRules.New(): Chain
	return { step = 0, at = -math.huge }
end

-- The row after one more blow at this time.
function BlowRules.Next(chain: Chain, now: number, grace: number?): (Chain, Blow)
	local goesOn = now - chain.at <= BlowRules.ChainSeconds + (grace or 0)
	local step = if goesOn then chain.step % #BLOWS + 1 else 1
	return { step = step, at = now }, BLOWS[step]
end

function BlowRules.IsBlow(value: any): boolean
	return table.find(BLOWS, value) ~= nil
end

-- Which way something in front of a running kaiju goes, or nil when it is not in the way.
-- `offset` is from the kaiju to it, `way` where the kaiju is going, one stud long.
function BlowRules.Rammed(offset: Vector3, way: Vector3, scale: number): Vector3?
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local ahead = flat:Dot(way)
	local aside = flat - way * ahead
	if
		ahead < -4 * scale
		or ahead > BlowRules.Ram.Ahead * scale
		or aside.Magnitude > BlowRules.Ram.Aside * scale
	then
		return nil
	end
	-- Off to its own side, so that it is not run into again at once.
	local side = if aside.Magnitude > 0.5 then aside.Unit else Vector3.new(-way.Z, 0, way.X)
	return (way + side * 0.75).Unit
end

return table.freeze(BlowRules)
