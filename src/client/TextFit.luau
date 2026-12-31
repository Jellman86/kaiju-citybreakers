--!strict

-- The part of LocaleFit that needs no screen, so that it can be tested without one.
local TextFit = {}

-- Chinese characters and kana. A line may be broken between any two of them.
local function isUnspaced(code: number): boolean
	return code >= 0x2E80 and code < 0xAC00 or code >= 0xF900 and code <= 0xFFEF
end

-- The word that decides how narrow a paragraph can be, or nothing where the language
-- does not keep words together.
function TextFit.LongestWord(words: string): string
	local longest, most = "", 0
	for word in string.gmatch(words, "%S+") do
		local letters = 0
		for _, code in utf8.codes(word) do
			if isUnspaced(code) then
				letters = 0
				break
			end
			letters += 1
		end
		if letters > most then
			longest, most = word, letters
		end
	end
	return longest
end

-- Clocks, prices and distances are the same in every language.
function TextFit.HasWords(words: string): boolean
	return string.find(words, "[%a\128-\255]") ~= nil
end

-- The largest whole size from `least` to `most` at which `fits` holds, or `least`.
function TextFit.Largest(least: number, most: number, fits: (size: number) -> boolean): number
	if least >= most or fits(most) then
		return most
	end
	local low, high = least, most
	while high - low > 1 do
		local middle = (low + high) // 2
		if fits(middle) then
			low = middle
		else
			high = middle
		end
	end
	return low
end

return table.freeze(TextFit)
