--!strict

-- Standalone Lune tests for the arithmetic that makes translations fit (TextFit).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/text_fit.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local TextFit = luau.load(fs.readFile("src/client/TextFit.luau"), {
	debugName = "TextFit",
	environment = { string = string, table = table, utf8 = utf8 } :: { [string]: any },
})()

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

test("the longest word is the one with most letters, not most bytes", function()
	assert(TextFit.LongestWord("Tout de suite !") == "suite", "French")
	assert(TextFit.LongestWord("żółć abcdef") == "abcdef", "bytes were counted")
	assert(TextFit.LongestWord("") == "", "nothing")
end)

test("a Japanese sentence is not one long word", function()
	assert(TextFit.LongestWord("工場のスタンドに近づこう。") == "", "Japanese")
	assert(TextFit.LongestWord("ショップを開こう（E を押す）") == "", "mixed")
	assert(TextFit.LongestWord("카이주를 쓰러뜨리세요") ~= "", "Korean has words")
end)

test("clocks and prices need no fitting", function()
	for _, same in { "1:14", "3.4", "+25", "99%", "" } do
		assert(not TextFit.HasWords(same), same)
	end
	assert(TextFit.HasWords("BACK IN 15"), "letters")
	assert(TextFit.HasWords("残り"), "Japanese letters")
end)

test("it finds the largest size that fits, in a few looks", function()
	for limit = 6, 44 do
		local looks = 0
		local found = TextFit.Largest(8, 38, function(size)
			looks += 1
			return size <= limit
		end)
		assert(found == math.clamp(limit, 8, 38), `limit {limit} gave {found}`)
		assert(looks <= 6, `{looks} looks`)
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
