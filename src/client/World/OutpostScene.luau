--!strict

-- What stands about in an outpost (WorldPlan.Outposts) besides its buildings: the board
-- that says what everybody came for, facing whatever comes out of the lair, and what they
-- came in. Cosmetic and local, trodden down like all other decor. Nothing in it moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local Faces = require(ReplicatedStorage.Shared.Faces)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Tools = {
	addChunk: (
		center: Vector3,
		reach: number,
		range: number,
		build: (chunk: any, model: Model) -> ()
	) -> (),
	addProp: (
		chunk: any,
		kind: string,
		position: Vector3,
		parts: { BasePart },
		reach: number?
	) -> (),
}

local OutpostScene = {}

local rgb = Color3.fromRGB
local INK, YELLOW, STEEL = rgb(21, 16, 14), rgb(255, 200, 10), rgb(92, 98, 106)
local RANGE = 900

-- Where they stand in the yard, as its buildings do, and which way they are turned in
-- degrees. Every prop is one that its map is drawn with anyway (PropKit.NamesOn).
type Parked = { name: string, x: number, z: number, turn: number }
type Dressing = { sign: Vector2, parked: { Parked } }
local DRESSING: { [string]: Dressing } = {
	StormPeak = {
		sign = Vector2.new(55, -20),
		parked = {
			{ name = "Van", x = -46, z = -16, turn = 24 },
			{ name = "Pickup", x = -32, z = -25, turn = -62 },
		},
	},
	Quarry = {
		sign = Vector2.new(54, -20),
		parked = {
			{ name = "RedTruck", x = -52, z = -15, turn = 14 },
			{ name = "Pickup", x = -2, z = -26, turn = 8 },
		},
	},
	Rift = {
		sign = Vector2.new(-48, -20),
		parked = {
			{ name = "Container", x = 54, z = -18, turn = 12 },
			{ name = "Container", x = 57, z = 18, turn = -4 },
		},
	},
	GreatCrater = {
		sign = Vector2.new(-49, -20),
		parked = {
			{ name = "MoonBuggy", x = 50, z = -10, turn = -20 },
			{ name = "MoonTruck", x = 53, z = -26, turn = 65 },
		},
	},
}

local function solid(size: Vector3, frame: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Parent = parent
	return part
end

-- Big enough to be read from as high up as a kaiju's eyes are.
local function raiseSign(frame: CFrame, model: Model): { BasePart }
	local parts = {} :: { BasePart }
	for side = -1, 1, 2 do
		table.insert(
			parts,
			solid(Vector3.new(1.4, 15, 1.4), frame * CFrame.new(side * 9, 7.5, 0.9), STEEL, model)
		)
	end
	local board = solid(Vector3.new(27, 9, 0.8), frame * CFrame.new(0, 13.5, 0), YELLOW, model)
	table.insert(parts, board)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	-- Letters stop growing at 100 pixels, so the canvas is small.
	gui.CanvasSize = Vector2.new(420, 140)
	gui.LightInfluence = 0.4
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.FontFace = Faces.Shout
	label.Text = "MONSTER WATCH"
	label.TextColor3 = INK
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = gui
	return parts
end

function OutpostScene.Plan(tools: Tools)
	for lairId, outpost in WorldPlan.Outposts do
		local dressing = DRESSING[lairId]
		if not dressing then
			continue
		end
		tools.addChunk(outpost.center, WorldPlan.OutpostYard.X, RANGE, function(chunk, model)
			local at = outpost.frame * Vector3.new(dressing.sign.X, 0, dressing.sign.Y)
			local lair = WorldPlan.Lairs[lairId].center
			local facing = CFrame.lookAt(at, Vector3.new(lair.X, at.Y, lair.Z))
			tools.addProp(chunk, "Lamp", at, raiseSign(facing, model), 24)
			for _, parked in dressing.parked do
				local frame = outpost.frame
					* CFrame.new(parked.x, 0, parked.z)
					* CFrame.Angles(0, math.rad(parked.turn), 0)
				local isCargo = parked.name == "Container"
				local part =
					PropKit.Clone(parked.name, if isCargo then nil else CarryRules.CarScale)
				if part then
					part.CFrame = frame * CFrame.new(0, part.Size.Y / 2, 0)
					if isCargo then
						part.Color = rgb(214, 128, 52)
						part.Material = Enum.Material.SmoothPlastic
					end
					part.Parent = model
					tools.addProp(chunk, "Car", frame.Position, { part })
				end
			end
		end)
	end
end

return table.freeze(OutpostScene)
