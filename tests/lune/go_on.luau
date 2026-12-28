--!strict

-- Who is in the next round without having pressed anything (GoOn), and on which side.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/go_on.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local GoOn = luau.load(fs.readFile("src/shared/GoOn.luau"), { debugName = "GoOn" })() :: any

for _, side in { "Kaiju", "Commander" } do
	local other = if side == "Kaiju" then "Commander" else "Kaiju"
	assert(GoOn.Side(side, nil) == side, "the side they had")
	assert(GoOn.Side(side, other) == side, "nobody wants their place")
	assert(GoOn.Side(side, side) == other, "they change places")
end

print("go_on: 3 passed, 0 failed")
