--!strict

-- Standalone Lune test: validates every Roblox LocalizationTable CSV under src/localization/.
-- Checks CSV syntax, required columns, non-empty translations, parameter consistency, and
-- duplicate (Source, Context) pairs.
-- Run via: lune run tests/lune/localization.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local LOCALIZATION_DIR = "src/localization"
local EXPECTED_LOCALES = { "es", "pt", "fr", "de", "it", "pl", "tr", "id", "ja", "ko" }
local RESERVED_COLUMNS = {
	Key = true,
	Source = true,
	Context = true,
	Example = true,
}
local VALID_SPECIFIERS = {
	int = true,
	fixed = true,
	num = true,
	HEX = true,
	hex = true,
	datetime = true,
	iso8601 = true,
	shorttime = true,
	shortdatetime = true,
	shortdate = true,
	translate = true,
}

type ParsedRow = {
	line: number,
	fields: { string },
}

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

local function trim(value: string): string
	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

-- Strict RFC 4180 CSV parser that rejects unclosed quotes, stray quotes, and ragged rows.
local function parseCsv(raw: string): ({ ParsedRow }?, string?)
	local content = raw
	if string.sub(content, 1, 3) == "\239\187\191" then
		content = string.sub(content, 4)
	end

	local rows: { ParsedRow } = {}
	local len = #content
	local pos = 1
	local line = 1

	while pos <= len do
		local rowStartLine = line
		local fields: { string } = {}

		while true do
			local ch = string.sub(content, pos, pos)
			if ch == '"' then
				pos += 1
				local chunks: { string } = {}
				local closed = false
				while pos <= len do
					local c = string.sub(content, pos, pos)
					if c == '"' then
						if string.sub(content, pos + 1, pos + 1) == '"' then
							table.insert(chunks, '"')
							pos += 2
						else
							pos += 1
							closed = true
							break
						end
					else
						if c == "\n" then
							line += 1
						end
						table.insert(chunks, c)
						pos += 1
					end
				end
				if not closed then
					return nil, `line {rowStartLine}: unclosed quoted field`
				end
				table.insert(fields, table.concat(chunks))

				local nextCh = string.sub(content, pos, pos)
				if nextCh == "," then
					pos += 1
					if pos > len then
						table.insert(fields, "")
						break
					end
				elseif nextCh == "\r" then
					if string.sub(content, pos + 1, pos + 1) == "\n" then
						pos += 2
					else
						pos += 1
					end
					line += 1
					break
				elseif nextCh == "\n" then
					pos += 1
					line += 1
					break
				elseif nextCh == "" then
					break
				else
					return nil,
						`line {rowStartLine}: unexpected character "{nextCh}" after closing quote`
				end
			else
				local startPos = pos
				while pos <= len do
					local c = string.sub(content, pos, pos)
					if c == "," or c == "\n" or c == "\r" then
						break
					elseif c == '"' then
						return nil, `line {rowStartLine}: unescaped quote inside unquoted field`
					end
					pos += 1
				end
				table.insert(fields, string.sub(content, startPos, pos - 1))

				local nextCh = string.sub(content, pos, pos)
				if nextCh == "," then
					pos += 1
					if pos > len then
						table.insert(fields, "")
						break
					end
				elseif nextCh == "\r" then
					if string.sub(content, pos + 1, pos + 1) == "\n" then
						pos += 2
					else
						pos += 1
					end
					line += 1
					break
				elseif nextCh == "\n" then
					pos += 1
					line += 1
					break
				else
					break
				end
			end
		end

		table.insert(rows, { line = rowStartLine, fields = fields })
	end

	return rows, nil
end

-- Extract every Roblox localization placeholder `{...}` and validate Roblox's parameter rules.
local function extractParameters(text: string): ({ [string]: number }?, string?)
	local counts: { [string]: number } = {}
	local hasNumeric = false
	local hasNamed = false
	local pos = 1
	local len = #text

	while pos <= len do
		local ch = string.sub(text, pos, pos)
		if ch == "{" then
			local closePos = string.find(text, "}", pos + 1, true)
			if not closePos then
				return nil, `unclosed "\{" in "{text}"`
			end
			local inner = string.sub(text, pos + 1, closePos - 1)
			if inner == "" or string.find(inner, "{", 1, true) then
				return nil, `malformed placeholder "\{{inner}\}" in "{text}"`
			end
			local colonPos = string.find(inner, ":", 1, true)
			local ident = if colonPos then string.sub(inner, 1, colonPos - 1) else inner
			local spec = if colonPos then string.sub(inner, colonPos + 1) else nil
			if ident == "" then
				return nil, `empty parameter name in "\{{inner}\}"`
			end
			if string.match(ident, "^%d+$") then
				hasNumeric = true
			elseif string.match(ident, "^[%a_][%w_]*$") then
				hasNamed = true
			else
				return nil, `invalid parameter name "{ident}" in "\{{inner}\}"`
			end
			if spec ~= nil and not VALID_SPECIFIERS[spec] then
				return nil, `unknown format specifier "{spec}" in "\{{inner}\}"`
			end
			counts[inner] = (counts[inner] or 0) + 1
			pos = closePos + 1
		elseif ch == "}" then
			return nil, `stray "\}" in "{text}"`
		else
			pos += 1
		end
	end

	if hasNumeric and hasNamed then
		return nil, `mixed numeric and named parameters in "{text}"`
	end
	return counts, nil
end

local function sameCounts(a: { [string]: number }, b: { [string]: number }): boolean
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key, value in b do
		if a[key] ~= value then
			return false
		end
	end
	return true
end

local function formatParamMap(params: { [string]: number }): string
	local items: { string } = {}
	for key, count in params do
		if count == 1 then
			table.insert(items, `\{{key}\}`)
		else
			table.insert(items, `\{{key}\}x{count}`)
		end
	end
	table.sort(items)
	return table.concat(items, ", ")
end

local function validateCsvContent(
	fileName: string,
	raw: string,
	seenSourceContext: { [string]: string },
	seenKeys: { [string]: string }
): ({ string }, { string }, number)
	local issues: { string } = {}
	local rows, parseErr = parseCsv(raw)
	if not rows then
		table.insert(issues, `{fileName}: malformed CSV ({parseErr})`)
		return issues, {}, 0
	end
	if #rows < 2 then
		table.insert(issues, `{fileName}: expected a header row and at least one data row`)
		return issues, {}, 0
	end

	local header = rows[1].fields
	local colIndex: { [string]: number } = {}
	local localeColumns: { { name: string, index: number } } = {}
	local foundLocales: { string } = {}

	for idx, rawName in header do
		local name = trim(rawName)
		if name == "" then
			table.insert(issues, `{fileName}: empty header column at index {idx}`)
		elseif colIndex[name] then
			table.insert(issues, `{fileName}: duplicate header column "{name}"`)
		else
			colIndex[name] = idx
			if not RESERVED_COLUMNS[name] then
				table.insert(localeColumns, { name = name, index = idx })
				table.insert(foundLocales, name)
			end
		end
	end

	for required in RESERVED_COLUMNS do
		if not colIndex[required] then
			table.insert(issues, `{fileName}: missing required column "{required}"`)
		end
	end
	if #localeColumns == 0 then
		table.insert(issues, `{fileName}: no locale columns found`)
	end
	if #issues > 0 then
		return issues, foundLocales, 0
	end

	local keyCol = colIndex.Key
	local sourceCol = colIndex.Source
	local contextCol = colIndex.Context
	local expectedCols = #header
	local rowCount = 0

	for rowIdx = 2, #rows do
		local row = rows[rowIdx]
		if #row.fields ~= expectedCols then
			table.insert(
				issues,
				`{fileName}:{row.line}: expected {expectedCols} columns, got {#row.fields}`
			)
			continue
		end

		rowCount += 1
		local key = row.fields[keyCol]
		local source = row.fields[sourceCol]
		local context = row.fields[contextCol]

		if trim(source) == "" then
			table.insert(issues, `{fileName}:{row.line}: empty Source cell`)
			continue
		end

		-- It says where on the screen a row applies, and nothing here needs that. A note for
		-- whoever translates belongs in Example.
		if context ~= "" then
			table.insert(issues, `{fileName}:{row.line}: Context must be blank for "{source}"`)
		end

		local scKey = `{source}\0{context}`
		local prevSc = seenSourceContext[scKey]
		if prevSc then
			table.insert(
				issues,
				`{fileName}:{row.line}: duplicate (Source, Context) "{source}" (already in {prevSc})`
			)
		else
			seenSourceContext[scKey] = `{fileName}:{row.line}`
		end

		if key ~= "" then
			local prevKey = seenKeys[key]
			if prevKey then
				table.insert(
					issues,
					`{fileName}:{row.line}: duplicate Key "{key}" (already in {prevKey})`
				)
			else
				seenKeys[key] = `{fileName}:{row.line}`
			end
		end

		local sourceParams, sourceParamErr = extractParameters(source)
		if not sourceParams then
			table.insert(
				issues,
				`{fileName}:{row.line}: invalid Source parameter ({sourceParamErr})`
			)
			continue
		end

		for _, locale in localeColumns do
			local value = row.fields[locale.index]
			if trim(value) == "" then
				table.insert(
					issues,
					`{fileName}:{row.line}: empty "{locale.name}" translation for "{source}"`
				)
				continue
			end

			local targetParams, targetParamErr = extractParameters(value)
			if not targetParams then
				table.insert(
					issues,
					`{fileName}:{row.line} [{locale.name}]: invalid parameter ({targetParamErr})`
				)
			elseif not sameCounts(sourceParams, targetParams) then
				table.insert(
					issues,
					`{fileName}:{row.line} [{locale.name}]: parameter mismatch for "{source}" (expected [{formatParamMap(
						sourceParams
					)}], got [{formatParamMap(targetParams)}])`
				)
			end
		end
	end

	return issues, foundLocales, rowCount
end

-- Self-tests to prove the validator catches every failure class.
test("validator rejects malformed CSV with unclosed quote", function()
	local issues = validateCsvContent(
		"bad.csv",
		'Key,Source,Context,Example,es\nk1,"Hello, world,,\n',
		{},
		{}
	)
	assert(#issues > 0, "expected malformed CSV error")
end)

test("validator rejects ragged CSV row with wrong column count", function()
	local issues = validateCsvContent(
		"bad.csv",
		"Key,Source,Context,Example,es\nk1,PLAY,\n",
		{},
		{}
	)
	assert(#issues > 0, "expected column count error")
end)

test("validator rejects empty translation cell", function()
	local issues = validateCsvContent(
		"bad.csv",
		"Key,Source,Context,Example,es\nk1,PLAY,,,   \n",
		{},
		{}
	)
	assert(#issues > 0, "expected empty translation error")
end)

test("validator rejects mismatched parameters between source and translation", function()
	local issues = validateCsvContent(
		"bad.csv",
		'Key,Source,Context,Example,es\nk1,"{1:int} VOTES",,,"VOTOS"\n',
		{},
		{}
	)
	assert(#issues > 0, "expected parameter mismatch error")
end)

test("validator rejects mixed numbered and named parameters", function()
	local issues = validateCsvContent(
		"bad.csv",
		'Key,Source,Context,Example,es\nk1,"{1:int} {city}",,,"{1:int} {city}"\n',
		{},
		{}
	)
	assert(#issues > 0, "expected mixed parameter error")
end)

test("validator rejects duplicate (Source, Context) rows", function()
	local issues = validateCsvContent(
		"bad.csv",
		"Key,Source,Context,Example,es\nk1,PLAY,,,JUGAR\nk2,PLAY,,,JUGAR\n",
		{},
		{}
	)
	assert(#issues > 0, "expected duplicate (Source, Context) error")
end)

-- Validate the real localisation tables in src/localization/.
local csvFiles: { string } = {}
for _, entry in fs.readDir(LOCALIZATION_DIR) do
	if string.sub(entry, -4) == ".csv" then
		table.insert(csvFiles, entry)
	end
end
table.sort(csvFiles)

test("src/localization contains at least one CSV table", function()
	assert(#csvFiles > 0, `no .csv files found in {LOCALIZATION_DIR}`)
end)

local seenSourceContext: { [string]: string } = {}
local seenKeys: { [string]: string } = {}
local allIssues: { string } = {}
local allLocalesPresent: { [string]: boolean } = {}
local totalRows = 0

for _, fileName in csvFiles do
	local path = `{LOCALIZATION_DIR}/{fileName}`
	local raw = fs.readFile(path)
	local issues, locales, rows = validateCsvContent(path, raw, seenSourceContext, seenKeys)
	totalRows += rows
	for _, issue in issues do
		table.insert(allIssues, issue)
	end
	for _, loc in locales do
		allLocalesPresent[loc] = true
	end
end

test("every CSV table in src/localization has valid syntax, rows and parameters", function()
	if #allIssues > 0 then
		local preview = {}
		local limit = math.min(#allIssues, 20)
		for i = 1, limit do
			table.insert(preview, allIssues[i])
		end
		error(`{#allIssues} issue(s):\n` .. table.concat(preview, "\n"))
	end
	assert(totalRows > 0, "expected at least one translation row")
end)

test("all 10 target locale columns are present", function()
	local missing: { string } = {}
	for _, locale in EXPECTED_LOCALES do
		if not allLocalesPresent[locale] then
			table.insert(missing, locale)
		end
	end
	assert(#missing == 0, `missing locale columns: {table.concat(missing, ", ")}`)
end)

-- What a new player is told while playing is put together from pieces, so no search of
-- the source can say whether it is covered. This asks for all of it, as the game does.
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")

local sources: { string } = {}
for _, fileName in csvFiles do
	local parsed = parseCsv(fs.readFile(`{LOCALIZATION_DIR}/{fileName}`))
	assert(parsed, `cannot read {fileName}`)
	local column = table.find(parsed[1].fields, "Source") :: number
	for index = 2, #parsed do
		table.insert(sources, parsed[index].fields[column])
	end
end
local exact: { [string]: boolean } = {}
local templates: { { pattern: string, kinds: { string } } } = {}
for _, source in sources do
	exact[source] = true
	-- "{1} is {2}." is for who plays the kaiju, and would let half of English through.
	if string.find(source, "{%d") and source ~= "{1} is {2}." then
		local kinds = {}
		local pattern = string.gsub(source, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
		pattern = string.gsub(pattern, "{%d+:?(%a*)}", function(kind)
			table.insert(kinds, kind)
			return if kind == "int" then "(%d+)" else "(.-)"
		end)
		table.insert(templates, { pattern = `^{pattern}$`, kinds = kinds })
	end
end

local function isCovered(words: string): boolean
	if words == "" or exact[words] then
		return true
	end
	for _, template in templates do
		local found = { string.match(words, template.pattern) }
		if #found > 0 then
			local isWhole = true
			for index, kind in template.kinds do
				if kind == "translate" and not exact[found[index]] then
					isWhole = false
					break
				end
			end
			if isWhole then
				return true
			end
		end
	end
	return false
end

local modules: { [string]: any } = {}
local function shared(name: string): any
	if modules[name] == nil then
		local path = `src/shared/{name}.luau`
		modules[name] = luau.load(fs.readFile(path), {
			debugName = path,
			environment = {
				game = {
					GetService = function()
						return {
							Shared = setmetatable({}, {
								__index = function(_, child)
									return child
								end,
							}),
						}
					end,
				},
				require = shared,
				Vector3 = roblox.Vector3,
				Color3 = roblox.Color3,
				Enum = roblox.Enum,
			} :: { [string]: any },
		})()
	end
	return modules[name]
end

local GuideRules = shared("GuideRules")
local TutorialRules = shared("TutorialRules")
local KaijuRoster = shared("KaijuRoster")
local INPUTS = { "Touch", "Keyboard", "Gamepad", "PlayStation" }
math.randomseed(7)

local function pick(...: any): any
	local options = table.pack(...)
	return options[math.random(1, options.n)]
end

local function report(uncovered: { [string]: boolean })
	local list = {}
	for words in uncovered do
		table.insert(list, words)
	end
	table.sort(list)
	assert(
		#list == 0,
		`{#list} not in the table:\n{table.concat(list, "\n", 1, math.min(#list, 40))}`
	)
end

test("a sentence that is not in the table is noticed", function()
	assert(isCovered("GET ON A GUN") and isCovered("CORE BROKEN! 2 TO GO"), "these are in it")
	for _, words in { "The bar is empty.", "Press E to open the shop. Pick a hat.", "GET ON A BUS" } do
		assert(not isCovered(words), `"{words}" is not in the table`)
	end
end)

test("the picture guide and the briefing are covered on every kind of controls", function()
	local uncovered = {}
	local function ask(words: string)
		if not isCovered(words) then
			uncovered[words] = true
		end
	end
	for _, input in INPUTS do
		for _, side in TutorialRules.Sides do
			ask(TutorialRules.Title[side])
			for _, page in TutorialRules.Pages(side, input) do
				ask(page.title)
				ask(page.short)
				ask(page.text)
			end
		end
	end
	for _, isKaiju in { true, false } do
		for cities = 1, 4 do
			for _, isRuin in { true, false } do
				for _, line in GuideRules.Briefing(isKaiju, cities, "Central City", isRuin) do
					ask(line)
				end
			end
		end
	end
	report(uncovered)
end)

test("every step the guide can give is covered, whatever the state of the game", function()
	local uncovered = {}
	local steps = {}
	local somewhere = roblox.Vector3.new(50, 0, 0)
	local function ask(step: any)
		steps[step.id] = true
		for _, words in { step.title, step.detail, step.targetName or "" } do
			if not isCovered(words) then
				uncovered[words] = true
			end
		end
	end
	for _ = 1, 30000 do
		local kind = KaijuRoster.Order[math.random(1, #KaijuRoster.Order)]
		local input = INPUTS[math.random(1, #INPUTS)]
		local wild = pick(nil, {
			name = pick("Whispering Wood", "Coral Gardens"),
			distance = pick(30, 150, 700),
			inRing = pick(true, false),
			progress = 0.4,
			contested = pick(true, false),
			secondsLeft = 80,
			points = 500,
		})
		ask(GuideRules.Commander({
			wild = wild,
			input = input,
			mode = pick("OnFoot", "OnFoot", "Tank", "Mobility", "Turret"),
			factoryOpen = pick(true, true, false),
			factoryLost = math.random() < 0.1,
			factoryPosition = somewhere,
			factoryDistance = pick(20, 150, 300),
			gunsHeld = pick(0, 2, 3, 5),
			freeGun = pick(nil, somewhere),
			ownGun = pick(nil, somewhere),
			ownGunDistance = pick(20, 400),
			points = pick(0, 45, 100, 230, 500),
			tier = pick(1, 2, 3),
			units = pick(0, 2, 3),
			capacity = 3,
			tanks = pick(0, 1),
			scouts = pick(0, 1),
			shopOpen = pick(true, false),
			console = somewhere,
			consoleDistance = pick(10, 100, 500),
			station = somewhere,
			stationDistance = pick(10, 100, 500),
			hasDriven = pick(true, false),
			hasFlown = pick(true, false),
			kaijuSpotted = pick(true, false),
			kaijuToCore = pick(100, 400, 3000),
			hasPower = pick(true, false),
			isRuin = pick(true, false),
			coreDistance = pick(50, 900),
			kaijuName = kind.name,
			allyName = pick(nil, "Titan Fortress"),
			allyPosition = pick(nil, somewhere),
			allyDistance = pick(100, 2000),
			isDeep = pick(true, false),
			hasHitWeakSpot = pick(true, false),
			retreat = pick(nil, nil, "Running", "Resting", "Returning"),
			kaijuDistance = pick(120, 900),
		}))
		ask(GuideRules.Kaiju({
			wild = wild,
			input = input,
			specialName = kind.specialLabel,
			powerName = kind.powerLabel,
			hasUsedPower = pick(true, false),
			canCallBrood = pick(true, false),
			hasCalledBrood = pick(true, false),
			evolutionReady = math.random() < 0.1,
			hasBroken = pick(true, true, false),
			hasCharged = pick(true, false),
			hasUsedSpecial = pick(true, false),
			energy = pick(10, 90),
			nextEvolutionAt = pick(nil, 140),
			coresLeft = pick(1, 4),
			coresTotal = 4,
			coreName = pick(nil, "Arc Power Plant"),
			coreDistance = pick(150, 900),
			generatorDistance = pick(nil, 150, 900),
			isRuin = pick(true, false),
			cityLeft = pick(0.15, 0.4),
			settlementName = pick(nil, "Pinegate"),
			settlementPosition = somewhere,
			settlementDistance = pick(20, 900),
			health = pick(0.2, 1),
			isLastMinute = pick(true, false),
			stage = pick(nil, "Learning", "Open"),
			isAway = pick(true, false),
			wayOut = pick(nil, somewhere),
			lairName = pick(nil, "Storm Peak", "The Old Quarry", "The Rift"),
			outpost = pick(nil, somewhere),
			outpostDistance = pick(20, 200, 900),
		}))
	end
	report(uncovered)
	local count = 0
	for _ in steps do
		count += 1
	end
	assert(count >= 20, `only {count} different steps came up`)
end)

test("every word of the rampage chain and every challenge is covered", function()
	local RampageRules, ChallengeRules = shared("RampageRules"), shared("ChallengeRules")
	local uncovered = {}
	local asked = { "NICE ONE!", "TOO SLOW!", "Never mind. Another one is on its way." }
	for _, kind in KaijuRoster.Order do
		local both = `{kind.specialLabel} and {kind.powerLabel} are ready!`
		table.insert(asked, `+8 energy! {both}`)
		table.insert(asked, `That healed you! {both}`)
	end
	for _, word in RampageRules.Words do
		table.insert(asked, word)
	end
	for _, goal in ChallengeRules.Order do
		for _, place in { "Whispering Wood", "Coral Gardens", "Fallen Star", "Crystal Garden" } do
			for _, map in { "island", "deep", "moon" } do
				for _, power in { "Clap", "Quake", "Whirlpool", "Lift" } do
					local title, detail = ChallengeRules.Say(goal, 7, place, map, power)
					table.insert(asked, title)
					table.insert(asked, detail)
				end
			end
		end
	end
	for _, words in asked do
		if not isCovered(words) then
			uncovered[words] = true
		end
	end
	report(uncovered)
end)

test("everything a falling building can land on is covered", function()
	local TimberRules = shared("TimberRules")
	local uncovered = {}
	for _, what in { "gun", "vehicle", "commander", "building" } do
		for number = 1, 3 do
			local words = TimberRules.Say(what, number)
			assert(words ~= "", what)
			if not isCovered(words) then
				uncovered[words] = true
			end
		end
	end
	report(uncovered)
end)

test("every title and every number on the results card is covered", function()
	local RoundTally = shared("RoundTally")
	local uncovered = {}
	local asked = { "NEW BEST", "BEST KAIJU", "BEST COMMANDER" }
	for side, stats in RoundTally.Stats do
		table.insert(asked, RoundTally.Consolation[side])
		for _, entry in RoundTally.Titles[side] do
			table.insert(asked, entry.title)
			if entry.lost then
				table.insert(asked, entry.lost)
			end
		end
		for _, stat in stats do
			table.insert(asked, RoundTally.Label(stat.id, 1))
			table.insert(asked, RoundTally.Label(stat.id, 2))
		end
	end
	assert(#asked > 30, `only {#asked} came up`)
	for _, words in asked do
		if not isCovered(words) then
			uncovered[words] = true
		end
	end
	report(uncovered)
end)

print(`{passed} passed, {failed} failed ({totalRows} rows across {#csvFiles} CSV file(s))`)
process.exit(if failed == 0 then 0 else 1)
