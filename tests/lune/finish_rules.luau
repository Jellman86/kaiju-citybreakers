--!strict

-- Who finished it and with what (FinishRules): that every kind has its sentence for whoever
-- reads it, in every language, and that they fit on the results card with a long name. And
-- that what the server writes down (LastBlow) is the blow that did it, and no later one.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/finish_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Rules =
	luau.load(fs.readFile("src/shared/FinishRules.luau"), { debugName = "FinishRules" })() :: any
local LastBlow = luau.load(fs.readFile("src/server/World/LastBlow.luau"), {
	debugName = "LastBlow",
	environment = {
		game = {
			GetService = function(): any
				return {
					Shared = setmetatable({}, {
						__index = function(_, name)
							return name
						end,
					}),
				}
			end,
		},
		require = function(name: string): any
			return if name == "FinishRules"
				then Rules
				else {
					HitTimes = function()
						return 1
					end,
					IsWorthSaying = function()
						return false
					end,
				}
		end,
	} :: { [string]: any },
})() :: any

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local JOE, ANN = 11, 22
local LONG = "WWWWWWWWWWWWWWWWWWWW"

local function eachKind(body: (side: string, kind: string, look: any) -> ())
	for side, kinds in Rules.Looks do
		for kind, look in kinds do
			body(side, kind, look)
		end
	end
end

test("whoever did it reads YOU, the others read the name", function()
	local finish = { side = "Kaiju", kind = "Ram", userId = JOE, name = "Joe" }
	assert(Rules.Words(finish, ANN, true) == "JOE FINISHED IT WITH A RAM!")
	assert(Rules.Words(finish, ANN, false) == "JOE FINISHED IT WITH A RAM!")
	finish.kind = "Mine"
	assert(Rules.Words(finish, JOE, true) == "YOU FINISHED IT WITH A MINE!")
	-- A name is only a name.
	finish.name = "100%1"
	assert(Rules.Words(finish, ANN, true) == "100%1 FINISHED IT WITH A MINE!")
end)

test("somebody who has left is left out, and so is whoever built the guns", function()
	assert(Rules.Words({ side = "Kaiju", kind = "Mine" }, ANN, true) == "A MINE FINISHED IT!")
	local guns = { side = "Kaiju", kind = "Guns" }
	assert(Rules.Words(guns, ANN, true) == "YOUR GUNS FINISHED IT!")
	assert(Rules.Words(guns, ANN, false) == "THE CITY GUNS FINISHED IT!")
	assert(Rules.IsNobodys("Kaiju", "Guns") and not Rules.IsNobodys("Kaiju", "Ram"))
	assert(Rules.Words(nil, ANN, true) == nil)
	assert(Rules.Words({ side = "Kaiju", kind = "Nonsense" }, ANN, true) == nil)
end)

test("every kind says something to everybody", function()
	eachKind(function(side, kind, look)
		assert((look.you == nil) == (look.other == nil), kind)
		for _, finish in
			{
				{ side = side, kind = kind, userId = JOE, name = "Joe" },
				{ side = side, kind = kind },
			} :: { any }
		do
			for _, reader in { JOE, ANN } do
				for _, isCommander in { true, false } do
					local words = Rules.Words(finish, reader, isCommander)
					assert(words and not string.find(words, "%", 1, true), `{side} {kind}`)
				end
			end
		end
	end)
end)

test("the server remembers the blow that did it, and nothing after that", function()
	local joe, ann = { UserId = JOE }, { UserId = ANN }
	local humanoid = { Health = 100 }
	function humanoid.TakeDamage(self: any, amount: number)
		self.Health = math.max(0, self.Health - amount)
	end
	LastBlow.Clear()
	assert(LastBlow.Strike(humanoid, 60, "Shot", joe) == 60 and LastBlow.Get("Kaiju") == nil)
	LastBlow.Strike(humanoid, 60, "Mine", ann)
	LastBlow.Strike(humanoid, 60, "Ram", joe)
	local finish = LastBlow.Get("Kaiju")
	assert(finish.kind == "Mine" and finish.userId == ANN)
	LastBlow.NoteCity("Heart", joe)
	assert(LastBlow.Get("City").kind == "Heart" and LastBlow.Get("City").userId == JOE)
	LastBlow.Clear()
	assert(LastBlow.Get("Kaiju") == nil and LastBlow.Get("City") == nil)
	-- Whoever built a gun has not done what it does by itself.
	humanoid.Health = 1
	LastBlow.Strike(humanoid, 60, "Guns", joe)
	assert(LastBlow.Get("Kaiju").userId == nil)
end)

-- Of each sentence in every language, English first.
local rows = {} :: { [string]: { string } }
for _, line in string.split(fs.readFile("src/localization/strings.csv"), "\n") do
	local fields = string.split((string.gsub(line, "\r$", "")), ",")
	if #fields == 14 and not rows[fields[2]] then
		local words = { fields[2] }
		for column = 5, 14 do
			table.insert(words, fields[column])
		end
		rows[fields[2]] = words
	end
end

test("each of them is in every language, and fits in one line of the card", function()
	-- What the line has across, and about how wide a capital is there on average and a sign
	-- that fills a square, as shares of the size of the letters.
	local ROOM, CAPITAL, SQUARE, LEAST = 704, 0.66, 1, 10
	eachKind(function(side, kind, look)
		for _, source in { look.you or "", look.other or "", look.nobody, look.ours or "" } do
			if source == "" then
				continue
			end
			local key = string.gsub(source, "%%NAME%%", "{1}")
			local words = assert(rows[key], `{key} is not translated`)
			for _, said in words do
				local width = 0
				for _, code in utf8.codes((string.gsub(said, "{1}", LONG))) do
					width += if code >= 0x2E80 then SQUARE else CAPITAL
				end
				local size = math.min(17, ROOM / width)
				assert(size >= LEAST, `{side} {kind}: {said} would be {size} high`)
			end
		end
	end)
end)

print(`finish_rules: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
