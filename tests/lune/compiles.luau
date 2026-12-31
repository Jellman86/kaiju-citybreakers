--!strict

-- Compiles every script as Roblox would. The formatter and the linter both read Luau
-- more freely than the engine does: a line that starts with a bracket passes them and
-- then stops the whole script from loading.
-- Run via: lune run tests/lune/compiles.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOTS = { "src", "tests" }

local checked, broken = 0, 0

local function visit(path: string)
	for _, entry in fs.readDir(path) do
		local child = `{path}/{entry}`
		if fs.isDir(child) then
			visit(child)
		elseif string.sub(entry, -5) == ".luau" then
			checked += 1
			local ok, problem = pcall(luau.compile, fs.readFile(child))
			if not ok then
				broken += 1
				print(`  FAIL  {child}: {problem}`)
			end
		end
	end
end

for _, root in ROOTS do
	visit(root)
end
print(`{checked - broken} scripts compile, {broken} do not`)
process.exit(if broken == 0 and checked > 0 then 0 else 1)
