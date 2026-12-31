--!strict

-- Rounds between people, by kaiju and by map.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds_versus.luau
local Many = require("./many")

Many.Apart(Many.Sorts.Two)
Many.Apart(Many.Sorts.Three)
Many.Apart(Many.Sorts.Five)
