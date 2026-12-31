--!strict

-- A commander's jetpack: a short, strong climb that reaches most rooftops, then a
-- moment on something solid to fill up again. All numbers are provisional.
local JetpackRules = {}

-- Set on the local player the first time they fly, which ends the lesson about it.
JetpackRules.UsedAttribute = "HasFlown"
JetpackRules.PackName = "Jetpack"
JetpackRules.NozzleName = "Nozzle"

-- Seconds of thrust in a full tank, and seconds on the ground to fill it.
JetpackRules.FuelSeconds = 2.8
JetpackRules.RefillSeconds = 1.5
-- How fast it climbs, and how hard it pushes to get there, in studs. Gravity is
-- 196, and takes its share back every step.
JetpackRules.RiseSpeed = 46
JetpackRules.Acceleration = 380
-- Walking speed in the air while the jets are lit.
JetpackRules.AirSpeed = 30
-- An ordinary jump comes first; the jets light if the button is still down.
JetpackRules.LightAfterSeconds = 0.16

-- Fuel is 0 to 1. Returns what is left, and whether the jets burned this step.
function JetpackRules.Step(
	fuel: number,
	wants: boolean,
	grounded: boolean,
	dt: number
): (number, boolean)
	if grounded then
		return math.min(1, fuel + dt / JetpackRules.RefillSeconds), false
	elseif wants and fuel > 0 then
		return math.max(0, fuel - dt / JetpackRules.FuelSeconds), true
	end
	return fuel, false
end

function JetpackRules.Climb(vertical: number, dt: number): number
	-- A fast fall is caught at once, so a late press still saves a landing.
	local from = math.max(vertical, -JetpackRules.RiseSpeed)
	return math.max(
		vertical,
		math.min(JetpackRules.RiseSpeed, from + JetpackRules.Acceleration * dt)
	)
end

return table.freeze(JetpackRules)
