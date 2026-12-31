--!strict

-- What lies round the hangar of an airbase: the runway with its lines and lamps, a radar
-- that goes round and a windsock on the island, and on the maps with domes the lamps that
-- lead in to the dock. Cosmetic and local. The hangar and the tower are buildings like any
-- other (BuildingKit), and what flies out of them is the server's (AirbaseService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Tools = {
	addChunk: (
		center: Vector3,
		reach: number,
		range: number,
		build: (chunk: any, model: Model) -> ()
	) -> (),
}

local AirfieldScene = {}

local rgb = Color3.fromRGB
local FIELD = WorldPlan.Airfield
local TARMAC, PAINT = rgb(58, 60, 65), rgb(226, 224, 214)
local EDGE, FAR_END, LEAD = rgb(255, 214, 128), rgb(255, 86, 66), rgb(126, 232, 255)
local RANGE, DETAIL_RANGE = 1500, 620
-- A hand's breadth of tarmac over the ground, and the paint on it.
local TARMAC_TOP, PAINT_TOP = 0.55, 0.62
local RADAR, RADAR_TOP = CFrame.new(82, 0, 122), 26
local SOCK = CFrame.new(44, 0, 58)
local TURN_SECONDS = 6
local MOVING = 900

type Moving = { dish: MeshPart?, dishAt: CFrame, sock: MeshPart?, sockAt: CFrame, at: Vector3 }
local moving = {} :: { [Instance]: Moving }

local function plate(
	parent: Instance,
	size: Vector2,
	frame: CFrame,
	top: number,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(size.X, 1, size.Y)
	part.CFrame = frame * CFrame.new(0, top - 0.5, 0)
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function lamp(parent: Instance, frame: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(1.4, 1.5, 1.4)
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Parent = parent
end

local function runway(tools: Tools, base: WorldPlan.Airbase)
	local from, to, wide = FIELD.runwayFrom, FIELD.runwayTo, FIELD.runwayWidth
	local middle, long = (from + to) / 2, from - to
	local frame = base.frame * CFrame.new(0, 0, middle)
	tools.addChunk(frame.Position, long / 2, RANGE, function(_chunk, model)
		plate(model, Vector2.new(wide, long), frame, TARMAC_TOP, TARMAC, Enum.Material.Asphalt)
		-- In front of the hangar it is as wide as the doors.
		plate(
			model,
			Vector2.new(86, 52),
			base.frame * CFrame.new(0, 0, from - 18),
			TARMAC_TOP - 0.03,
			TARMAC,
			Enum.Material.Asphalt
		)
	end)
	tools.addChunk(frame.Position, long / 2, DETAIL_RANGE, function(_chunk, model)
		local function paint(size: Vector2, x: number, z: number)
			plate(
				model,
				size,
				base.frame * CFrame.new(x, 0, z),
				PAINT_TOP,
				PAINT,
				Enum.Material.SmoothPlastic
			)
		end
		for step = 0, 6 do
			paint(Vector2.new(1.4, 20), 0, from - 58 - step * 34)
		end
		-- A row of bars at the far end, where they touch down.
		for bar = -3, 3 do
			if bar ~= 0 then
				paint(Vector2.new(2.6, 22), bar * 5.6, to + 16)
			end
		end
		for side = -1, 1, 2 do
			paint(Vector2.new(1, long - 6), side * (wide / 2 - 2), middle)
			for step = 0, 9 do
				local z = from - 6 - step * (long - 12) / 9
				lamp(
					model,
					base.frame * CFrame.new(side * (wide / 2 + 2), 0.7, z),
					if step == 9 then FAR_END else EDGE
				)
			end
		end
		local thing: Moving = {
			dish = nil,
			dishAt = base.frame * RADAR * CFrame.new(0, RADAR_TOP, 0),
			sock = nil,
			sockAt = base.frame * SOCK,
			at = frame.Position,
		}
		if PropPieces.Has("AirRadar") then
			PropPieces.Place("AirRadar", base.frame * RADAR, model)
			thing.dish = PropPieces.Place("AirRadarDish", thing.dishAt, model)
		end
		if PropPieces.Has("AirSock") then
			thing.sock = PropPieces.Place("AirSock", thing.sockAt, model)
		end
		moving[model] = thing
		model.Destroying:Once(function()
			moving[model] = nil
		end)
	end)
end

-- Two rows of lamps on the ground, further apart the further out.
local function leadIn(tools: Tools, base: WorldPlan.Airbase)
	local middle = base.frame * Vector3.new(0, 0, -44)
	tools.addChunk(middle, 60, DETAIL_RANGE, function(_chunk, model)
		for step = 0, 5 do
			for side = -1, 1, 2 do
				local at = Vector3.new(side * (42 + step * 3), 1.2, 6 - step * 18)
				-- Not where people stand to get in.
				if (base.frame * at - base.stand.Position).Magnitude > 9 then
					lamp(model, base.frame * CFrame.new(at), if step == 5 then FAR_END else LEAD)
				end
			end
		end
	end)
end

function AirfieldScene.Plan(tools: Tools)
	for _, city in WorldPlan.Get().cities do
		local base = WorldPlan.AirbaseOf(city.cityId)
		if base and base.region == WorldPlan.Island.id then
			runway(tools, base)
		elseif base then
			leadIn(tools, base)
		end
	end
end

function AirfieldScene.Step(camera: Vector3)
	local now = os.clock()
	for _, thing in moving do
		if (thing.at - camera).Magnitude > MOVING then
			continue
		end
		if thing.dish then
			thing.dish:PivotTo(thing.dishAt * CFrame.Angles(0, now / TURN_SECONDS * math.pi * 2, 0))
		end
		if thing.sock then
			thing.sock:PivotTo(
				thing.sockAt
					* CFrame.Angles(0, 0.35 * math.sin(now * 0.5) + 0.08 * math.sin(now * 2.7), 0)
			)
		end
	end
end

return table.freeze(AirfieldScene)
