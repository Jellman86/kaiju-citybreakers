--!strict

-- The same rounds with commanders who only ever buy one thing. What wins much more often than
-- the rest is what everybody should buy; what wins much less, nobody.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/builds.luau
local Many = require("./many")

for _, id in { "LoneCommander", "Two", "Three" } do
	print(`\n== {string.upper(Many.Sorts[id].name)}, by what the commanders buy`)
	for _, policy in { "Mixed", "MachineGun", "Minigun", "Cannon", "Rocket", "Units" } do
		local sort = table.clone(Many.Sorts[id])
		sort.policy = policy
		Many.Line(policy, Many.Play(sort))
	end
end
