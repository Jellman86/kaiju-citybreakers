--!strict

-- Rounds against the computer, by kaiju and by map.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds_alone.luau
local Many = require("./many")

Many.Apart(Many.Sorts.LoneKaiju)
Many.Apart(Many.Sorts.LoneCommander)
