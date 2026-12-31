--!strict

-- Who wins each sort of round. rounds_alone and rounds_versus take them apart by kaiju and map.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds.luau
local Many = require("./many")

print("== WHO WINS")
for _, id in { "LoneKaiju", "LoneCommander", "Two", "Three", "Five" } do
	local sort = table.clone(Many.Sorts[id])
	sort.tries = 400
	Many.Line(sort.name, Many.Play(sort))
end
print("\n== ALONE, BY THE LEVEL IT HAS REACHED (SoloTuning moves it a notch after every round)")
for level = -4, 3 do
	local kaiju, commander =
		table.clone(Many.Sorts.LoneKaiju), table.clone(Many.Sorts.LoneCommander)
	kaiju.level, commander.level = level, level
	Many.Line(`kaiju, level {level}`, Many.Play(kaiju))
	Many.Line(`commander, level {level}`, Many.Play(commander))
end
