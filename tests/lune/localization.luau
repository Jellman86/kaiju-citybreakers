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

print(`{passed} passed, {failed} failed ({totalRows} rows across {#csvFiles} CSV file(s))`)
process.exit(if failed == 0 then 0 else 1)
