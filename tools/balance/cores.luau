--!strict

-- How long a power station and a core take: with nobody there, for a kaiju that uses all it
-- has and for one that only uses its fists, and in whole rounds with commanders who fight back.
-- A core counts from full to where its heart can be torn out (HeartRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/cores.luau
local Figures = require("./figures")
local Many = require("./many")
local Round = require("./round")
local load = require("./shared")

local CityHelp = load("CityHelp")
local CoreShield = load("CoreShield")
local HeartRules = load("HeartRules")
local KaijuGrowth = load("KaijuGrowth")
local KaijuRoster = load("KaijuRoster")

local STATION, CORE = Round.Station, Round.Core * (1 - HeartRules.Share)

print("== LEFT ALONE, seconds for the station and for the core (average player, evolved once)")
for commanders = 1, 4 do
	local help = CityHelp.For(commanders, true)
	local share = CoreShield.DamageShare(commanders, commanders) * (if help then help.Armour else 1)
	local other = CoreShield.OtherShare(share)
	local cells = {} :: { string }
	for _, kind in KaijuRoster.Order do
		-- Nothing it can have grown by then that makes it hit a building harder.
		local might = Figures.Might(kind, { KaijuGrowth.Hide }, false)
		local effort = Round.Usual.Effort(0.5)
		local all = (might.plain * share + might.other * other) * effort
		local fists = might.fists * share * effort
		table.insert(
			cells,
			string.format(
				"%s %3.0f + %3.0f, fists %3.0f + %3.0f",
				kind.id,
				STATION / all,
				CORE / all,
				STATION / fists,
				CORE / fists
			)
		)
	end
	print(
		string.format(
			"%d: a fist %2.0f%%, the rest %2.0f%%   %s",
			commanders,
			share * 100,
			other * 100,
			table.concat(cells, "   ")
		)
	)
end

print("\n== WITH COMMANDERS WHO FIGHT BACK (middle of all that it broke in 400 rounds)")
for _, id in { "Two", "Three", "Five" } do
	for _, skill in Many.Skills do
		local setup = Many.With(Many.Sorts[id], skill.skill)
		setup.tries = 400
		local result = Many.Play(setup)
		print(
			string.format(
				"%s, %s: station %d s, core %d s",
				setup.name,
				skill.name,
				result.station,
				result.core
			)
		)
	end
end
