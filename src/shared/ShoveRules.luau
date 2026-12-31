--!strict

-- The wave of air that goes out from every kaiju's big area attack: the clap, the quake, the
-- lift, the whirlpool and the slam at the end of a jump. The blow itself is what hurts, and it
-- reaches as far as it always did. This reaches much further, hurts hardly at all, and moves everything that is not bolted
-- down: commanders, vehicles, cars, and shells on their way in. It is how a kaiju that is
-- surrounded makes room. All numbers are provisional.
local ShoveRules = {}

-- From the middle of the blow, by the kaiju's area attack. The whirlpool is not round the kaiju
-- itself, and has thrown people about for seconds already.
local RADIUS: { [string]: number } =
	{ Clap = 175, Quake = 175, Lift = 160, Whirlpool = 115, Slam = 92, Torpedo = 105 }
-- How high up it still catches somebody on a jetpack, or a gunship.
ShoveRules.Height = 170
ShoveRules.Damage = 12
-- A torpedo is the commanders' own (AirstrikeRules). It throws them about like everything
-- else, and that is all.
ShoveRules.OwnDamage = 3
-- How far a vehicle slides, right beside the kaiju, and for how long its crew has their hands
-- full.
ShoveRules.Slide = 95
ShoveRules.SlideSeconds = 1.1
-- A slam comes round again so soon that it may not hold them up as long.
local STUN: { [string]: number } = { Slam = 0.5, Torpedo = 0.4 }
local STUN_SECONDS = 1.2
-- What is left of it at the very edge.
local EDGE = 0.4

function ShoveRules.Radius(power: string): number
	return RADIUS[power] or 150
end

function ShoveRules.Stun(power: string): number
	return STUN[power] or STUN_SECONDS
end

-- How hard it is at this distance, 1 beside the kaiju, or nil out of its reach.
function ShoveRules.Strength(power: string, center: Vector3, at: Vector3): number?
	local offset = at - center
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local radius = ShoveRules.Radius(power)
	if flat > radius or offset.Y > ShoveRules.Height or offset.Y < -ShoveRules.Height / 2 then
		return nil
	end
	return 1 - (1 - EDGE) * flat / radius
end

-- Straight out from the middle, along the ground.
function ShoveRules.Way(center: Vector3, at: Vector3): Vector3
	local flat = Vector3.new(at.X - center.X, 0, at.Z - center.Z)
	return if flat.Magnitude > 0.5 then flat.Unit else Vector3.zAxis
end

return table.freeze(ShoveRules)
