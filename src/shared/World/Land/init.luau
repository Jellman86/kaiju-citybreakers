--!strict
--!native
--!optimize 2

-- The natural shape of the three maps: mountains, sea floor and moon, as they were before
-- anybody built there. tools/landform makes it and packs it into the values under this
-- script; WorldPlan puts the cities, roads and lairs on top.

local EncodingService = game:GetService("EncodingService")

local Land = {}

local STEP = 8
-- Heights are kept in eighths of a stud.
local UNIT = 1 / 8

type Map = { side: number, west: number, north: number, heights: buffer }
local maps = {} :: { [string]: Map }

local function unpack(region: string): (number, buffer)
	local pieces = {}
	while true do
		local piece = script:FindFirstChild(`{region}_{#pieces + 1}`)
		if not piece then
			break
		end
		table.insert(pieces, (piece :: StringValue).Value)
	end
	local packed = EncodingService:DecompressBuffer(
		EncodingService:Base64Decode(buffer.fromstring(table.concat(pieces))),
		Enum.CompressionAlgorithm.Zstd
	)
	local count = buffer.len(packed) / 2
	local side = math.round(math.sqrt(count))
	local heights = buffer.create(count * 2)
	-- See pack.luau: each height is a guess from the three before it, and how far off that was.
	local index = 0
	for row = 0, side - 1 do
		local left, corner = 0, 0
		for column = 0, side - 1 do
			local above = if row > 0 then buffer.readi16(heights, (index - side) * 2) else left
			if row == 0 or column == 0 then
				corner = above
			end
			local guess
			if corner >= left and corner >= above then
				guess = if left < above then left else above
			elseif corner <= left and corner <= above then
				guess = if left > above then left else above
			else
				guess = left + above - corner
			end
			local code = buffer.readu8(packed, index) + buffer.readu8(packed, count + index) * 256
			local height = guess + (if code % 2 == 0 then code / 2 else -(code + 1) / 2)
			buffer.writei16(heights, index * 2, height)
			left, corner = height, above
			index += 1
		end
	end
	return side, heights
end

-- To be called once for each map, before anything is asked about it.
function Land.Load(region: string, originX: number)
	local side, heights = unpack(region)
	maps[region] = {
		side = side,
		-- The middle of the first square.
		west = originX - side * STEP / 2 + STEP / 2,
		north = -side * STEP / 2 + STEP / 2,
		heights = heights,
	}
end

local function curve(a: number, b: number, c: number, d: number, t: number): number
	return b + 0.5 * t * (c - a + t * (2 * a - 5 * b + 4 * c - d + t * (3 * (b - c) + d - a)))
end

-- How high the ground is, on a smooth curve through the heights around it.
function Land.Height(region: string, x: number, z: number): number
	local map = maps[region]
	local side, heights = map.side, map.heights
	local u = math.clamp((x - map.west) / STEP, 1, side - 2.001)
	local v = math.clamp((z - map.north) / STEP, 1, side - 2.001)
	local column, row = math.floor(u), math.floor(v)
	u -= column
	v -= row
	local width = side * 2
	local at = ((row - 1) * side + column - 1) * 2
	local a = curve(
		buffer.readi16(heights, at),
		buffer.readi16(heights, at + 2),
		buffer.readi16(heights, at + 4),
		buffer.readi16(heights, at + 6),
		u
	)
	at += width
	local b = curve(
		buffer.readi16(heights, at),
		buffer.readi16(heights, at + 2),
		buffer.readi16(heights, at + 4),
		buffer.readi16(heights, at + 6),
		u
	)
	at += width
	local c = curve(
		buffer.readi16(heights, at),
		buffer.readi16(heights, at + 2),
		buffer.readi16(heights, at + 4),
		buffer.readi16(heights, at + 6),
		u
	)
	at += width
	local d = curve(
		buffer.readi16(heights, at),
		buffer.readi16(heights, at + 2),
		buffer.readi16(heights, at + 4),
		buffer.readi16(heights, at + 6),
		u
	)
	return curve(a, b, c, d, v) * UNIT
end

-- Which way the ground bends: over 0 in a gully or a hollow, under 0 on a ridge. About 1
-- where two steep slopes meet.
function Land.Bend(region: string, x: number, z: number): number
	local map = maps[region]
	local side, heights = map.side, map.heights
	local column = math.clamp(math.round((x - map.west) / STEP), 3, side - 4)
	local row = math.clamp(math.round((z - map.north) / STEP), 3, side - 4)
	local at = (row * side + column) * 2
	local far = side * 6
	return (
		buffer.readi16(heights, at - 6)
		+ buffer.readi16(heights, at + 6)
		+ buffer.readi16(heights, at - far)
		+ buffer.readi16(heights, at + far)
		- 4 * buffer.readi16(heights, at)
	)
		* UNIT
		/ (3 * STEP)
end

return table.freeze(Land)
