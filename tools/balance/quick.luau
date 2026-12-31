--!strict

-- The five sorts of round and nothing else, for trying one number after another.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/quick.luau
local Rounds = require("./many")

for _, sort in { "LoneKaiju", "LoneCommander", "Two", "Three", "Five" } do
	local setup = table.clone(Rounds.Sorts[sort])
	setup.tries = 240
	Rounds.Line(setup.name, Rounds.Play(setup))
end
for _, sort in { "LoneCommander", "Two", "Three" } do
	local setup = table.clone(Rounds.Sorts[sort])
	setup.tries, setup.held = 240, false
	Rounds.Line(`{setup.name}, factory to be taken`, Rounds.Play(setup))
end
for _, level in { 1, 3 } do
	local kaiju = table.clone(Rounds.Sorts.LoneKaiju)
	kaiju.level = level
	Rounds.Line(`lone kaiju, level {level}`, Rounds.Play(kaiju))
	local commander = table.clone(Rounds.Sorts.LoneCommander)
	commander.level = level
	Rounds.Line(`lone commander, level {level}`, Rounds.Play(commander))
end
