--!strict

-- The simulation next to the few things that have been measured in Studio
-- (docs/PLAYTESTS.md). If these drift apart, believe Studio.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/measured.luau
local Figures = require("./figures")
local Many = require("./many")

print(
	"== A COMMANDER WHO DOES NOTHING (measured, one round each: island 365 s, deep 370 s, moon 290 s)"
)
for _, map in { "island", "deep", "moon" } do
	Many.Line(
		map,
		Many.Play({
			commanders = { 0.4 },
			level = -1,
			region = map,
			kaijuId = ({ island = "tecton", deep = "maelgrim", moon = "perigon" })[map],
			idle = true,
		})
	)
end

print(
	"\n== STANDING STILL AT CENTRAL CITY'S CORE (measured: about 60 a second at 1.09 times the damage)"
)
local sum = Figures.Jets()
for _, gun in
	{
		{ "Cannon", 2 },
		{ "Minigun", 2 },
		{ "Rocket", 2 },
		{ "MachineGun", 1 },
		{ "Rocket", 1 },
	} :: { any }
do
	local figure = Figures.Gun(gun[1], gun[2])
	sum += figure.typical * figure.sight * 1.2
end
print(`here: {math.round(sum * 1.09)} a second`)
