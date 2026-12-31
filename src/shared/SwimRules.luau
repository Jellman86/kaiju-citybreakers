--!strict

-- How a commander moves in the sea of The Deep, where their jetpack is a pair of water
-- jets. On the bottom they walk as they do anywhere. Off it they hang in the water, go
-- the way they look and never run out of thrust. A player's own device moves their own
-- body, so all of this is for that. Numbers are provisional.
local SwimRules = {}

-- Slower than a kaiju walks, quicker than a commander does.
SwimRules.Speed = 30
SwimRules.SprintSpeed = 40
-- Straight up, on the jets.
SwimRules.RiseSpeed = 34
-- What somebody who does nothing does.
SwimRules.SinkSpeed = 2.5
-- How soon it has the speed it is after. The sea is thick.
SwimRules.Response = 4.5
-- The camera of somebody walking along looks a little down at them. Up to here that is
-- not a wish to dive (sine of the angle), and from there on it counts more and more.
SwimRules.LevelBelow = 0.36
SwimRules.LevelAbove = 0.1

-- When the sea comes up over somebody standing in a street it takes them off their feet.
SwimRules.LiftSpeed = 26
SwimRules.LiftSeconds = 1.1
-- This long off the ground is a swim and not a step off a kerb.
SwimRules.AfterSeconds = 0.12
-- Feet this near the ground, with no wish to go up, are standing on it.
SwimRules.StandGap = 1.2

-- How far over the bottom of the sea anybody can go: over a grown kaiju's head.
SwimRules.HighestOverBottom = 190
-- And how far they stay off the inside of the glass.
SwimRules.GlassMargin = 9

-- How much of the way they push the stick goes up or down, from -1 to 1.
function SwimRules.Pitch(lookY: number): number
	if lookY < 0 then
		return math.min(0, lookY + SwimRules.LevelBelow) / (1 - SwimRules.LevelBelow)
	end
	return math.max(0, lookY - SwimRules.LevelAbove) / (1 - SwimRules.LevelAbove)
end

-- The speed they are after. `move` is along the ground and up to one long, `look` is
-- where the camera looks, and `up` is the button.
function SwimRules.Wanted(move: Vector3, look: Vector3, up: boolean, sprints: boolean): Vector3
	local along = Vector3.new(move.X, 0, move.Z)
	local push = math.min(along.Magnitude, 1)
	local speed = if sprints then SwimRules.SprintSpeed else SwimRules.Speed
	local rise = 0
	if push > 0.05 then
		-- Forwards goes where they look, backwards the other way, sideways neither.
		local flat = Vector3.new(look.X, 0, look.Z)
		local ahead = if flat.Magnitude > 0.01 then along.Unit:Dot(flat.Unit) else 0
		rise = SwimRules.Pitch(look.Y) * ahead * push
		along = along.Unit * push * math.sqrt(math.max(0, 1 - rise * rise))
	else
		along = Vector3.zero
	end
	local vertical = rise * speed
	if up then
		vertical = math.max(vertical, 0) * 0.3 + SwimRules.RiseSpeed
	elseif push <= 0.05 then
		vertical = -SwimRules.SinkSpeed
	end
	return Vector3.new(along.X * speed, vertical, along.Z * speed)
end

-- The next speed of a body with this one. `ceiling` is how much room it has over it.
function SwimRules.Step(velocity: Vector3, wanted: Vector3, ceiling: number, dt: number): Vector3
	local next = velocity:Lerp(wanted, 1 - math.exp(-SwimRules.Response * dt))
	-- It slows down as it gets there, and comes back down if it was already past.
	local most = math.clamp(ceiling * 2, -24, 200)
	return Vector3.new(next.X, math.min(next.Y, most), next.Z)
end

return table.freeze(SwimRules)
