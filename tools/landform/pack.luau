--!strict

-- Packs what sculpt.cpp wrote into text files that Rojo turns into StringValues, which
-- src/shared/World/Land reads back. Run in Lune from the root of the repository:
-- lune run tools/landform/pack.luau <data folder>

local fs = require("@lune/fs")
local process = require("@lune/process")

local OUT = "src/shared/World/Land"
-- A StringValue holds less than 200,000 characters.
local PIECE = 190000
-- Nothing is built further out than this, so there is nothing to remember about it.
local OUTSIDE = -300
local STEP, COAST_STEP = 8, 16
local folder = process.args[1] or "landform"

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64(data: buffer): string
	local size = buffer.len(data)
	local out = buffer.create(math.ceil(size / 3) * 4)
	local at = 0
	for index = 0, size - 1, 3 do
		local a = buffer.readu8(data, index)
		local b = if index + 1 < size then buffer.readu8(data, index + 1) else 0
		local c = if index + 2 < size then buffer.readu8(data, index + 2) else 0
		local word = a * 65536 + b * 256 + c
		for place = 0, 3 do
			local code = if index + place > size
				then 61
				else string.byte(LETTERS, word // 64 ^ (3 - place) % 64 + 1)
			buffer.writeu8(out, at + place, code)
		end
		at += 4
	end
	return buffer.tostring(out)
end

for _, name in fs.readDir(OUT) do
	if string.match(name, "%.txt$") then
		fs.removeFile(`{OUT}/{name}`)
	end
end
for _, region in { "island", "deep", "moon" } do
	local land = buffer.fromstring(fs.readFile(`{folder}/{region}.land`))
	local coast = buffer.fromstring(fs.readFile(`{folder}/{region}.coast`))
	local side = math.sqrt(buffer.len(land) / 2)
	local coastSide = side * STEP / COAST_STEP
	local count = side * side
	-- What is stored is how far each height is from a guess made out of the three before it:
	-- the median edge predictor of JPEG-LS. Low bytes first, then high bytes.
	local heights = buffer.create(count * 2)
	local packed = buffer.create(count * 2)
	for row = 0, side - 1 do
		for column = 0, side - 1 do
			local index = row * side + column
			local far = buffer.readf32(
				coast,
				((row // 2) * coastSide + column // 2) * 4
			) < OUTSIDE
			local height = if far then 0 else buffer.readi16(land, index * 2)
			buffer.writei16(heights, index * 2, height)
			local left = if column > 0 then buffer.readi16(heights, (index - 1) * 2) else 0
			local above = if row > 0 then buffer.readi16(heights, (index - side) * 2) else left
			local corner = if row > 0 and column > 0
				then buffer.readi16(heights, (index - side - 1) * 2)
				else above
			local guess = if corner >= math.max(left, above)
				then math.min(left, above)
				elseif corner <= math.min(left, above) then math.max(left, above)
				else left + above - corner
			local gap = height - guess
			local code = if gap >= 0 then gap * 2 else -gap * 2 - 1
			buffer.writeu8(packed, index, code % 256)
			buffer.writeu8(packed, count + index, code // 256)
		end
	end
	-- By the zstd program and not by Lune, which leaves out how big the data is unpacked.
	-- Roblox does not open it without that.
	fs.writeFile(`{folder}/packed`, packed)
	local squeezed = process.exec("zstd", { "-19", "-f", `{folder}/packed`, "-o", `{folder}/packed.zst` })
	assert(squeezed.ok, squeezed.stderr)
	local text = base64(buffer.fromstring(fs.readFile(`{folder}/packed.zst`)))
	local pieces = math.ceil(#text / PIECE)
	for piece = 1, pieces do
		fs.writeFile(
			`{OUT}/{region}_{piece}.txt`,
			string.sub(text, (piece - 1) * PIECE + 1, piece * PIECE)
		)
	end
	print(region, side, #text, pieces)
end
