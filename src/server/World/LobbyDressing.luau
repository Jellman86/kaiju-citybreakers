--!strict

-- Makes the parts that LobbyDressingPlan lays out: paint, vehicles under canvas, stores,
-- a control room, masts and lights. All of it is scenery. Nothing here is needed to
-- start a game, so it is a model of its own that arrives after the deck and its pad,
-- and nothing in it moves on the server: clients turn the radar and fly the flag.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local LobbyDressingPlan = require(script.Parent.LobbyDressingPlan)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local LobbyDressing = {}

local function still(part: BasePart, shadow: boolean)
	part.Anchored = true
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = shadow
end

local function setMoving(part: BasePart, moves: LobbyDressingPlan.Motion?)
	if not moves then
		return
	end
	local life = LobbyContract.Life
	part:SetAttribute(life.Rate, moves.rate)
	part:SetAttribute(life.Phase, moves.phase)
	part:SetAttribute(life.Swing, moves.swing)
	CollectionService:AddTag(part, if moves.kind == "Turns" then life.Turns else life.Waves)
end

local function makePiece(model: Model, frame: CFrame, piece: LobbyDressingPlan.Piece)
	local part = Instance.new("Part")
	part.Name = piece.name
	part.Shape = if piece.shape == "Cylinder" then Enum.PartType.Cylinder else Enum.PartType.Block
	part.Size = piece.size
	part.CFrame = frame * piece.frame
	part.Color = piece.color
	part.Material = piece.material
	part.Transparency = piece.transparency
	part.CanCollide = piece.collide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	still(part, piece.shadow)
	if piece.pivot then
		part.PivotOffset = piece.pivot
	end
	setMoving(part, piece.moves)
	part.Parent = model
end

local function makeProp(model: Model, frame: CFrame, prop: LobbyDressingPlan.Prop)
	-- A place that has not got the model yet is only without it.
	if not PropPieces.Has(prop.prop) then
		return
	end
	local part = PropPieces.Place(prop.prop, frame * prop.frame, nil, prop.scale)
	part.Name = prop.name
	part.CanCollide = false
	still(part, prop.shadow)
	setMoving(part, prop.moves)
	part.Parent = model
end

local function holder(model: Model, name: string, size: Vector3, at: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Transparency = 1
	part.CanCollide = false
	still(part, false)
	part.Parent = model
	return part
end

local function makeLight(model: Model, frame: CFrame, light: LobbyDressingPlan.Light)
	local part = holder(model, light.name, light.size, frame * light.frame)
	local made: Light
	if light.kind == "Spot" then
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = light.angle
		spot.Range = light.range
		made = spot
	elseif light.kind == "Surface" then
		local surface = Instance.new("SurfaceLight")
		surface.Face = Enum.NormalId.Front
		surface.Angle = light.angle
		surface.Range = light.range
		made = surface
	else
		local point = Instance.new("PointLight")
		point.Range = light.range
		made = point
	end
	made.Color = light.color
	made.Brightness = light.brightness
	made.Shadows = light.shadows
	made.Parent = part
end

-- A thin wisp, which clients switch on while they are in the lobby.
local function makeSteam(model: Model, at: Vector3)
	local part = holder(model, "Steam", Vector3.new(0.6, 0.2, 0.6), CFrame.new(at))
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Wisp"
	steam.Texture = SMOKE
	steam.Enabled = false
	steam.Rate = 3
	steam.Lifetime = NumberRange.new(2.2, 3.2)
	steam.Speed = NumberRange.new(1.6, 2.4)
	steam.SpreadAngle = Vector2.new(9, 9)
	steam.Acceleration = Vector3.new(0.6, 0.5, 0)
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-20, 20)
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 2.6),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Color = ColorSequence.new(Color3.fromRGB(236, 236, 230))
	steam.LightEmission = 0
	steam.LightInfluence = 1
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Parent = part
	CollectionService:AddTag(steam, LobbyContract.Life.Steam)
end

-- `frame` is the middle of the deck's top. `pad` is in the world, and so are the feet
-- of the statues, each of which looks at where people arrive.
function LobbyDressing.Build(frame: CFrame, arrival: Vector3, pad: Vector3, feet: { CFrame }): Model
	local plinths = {}
	for index, foot in feet do
		plinths[index] = frame:ToObjectSpace(foot)
	end
	local plan = LobbyDressingPlan.Plan({
		arrival = frame:PointToObjectSpace(arrival) * Vector3.new(1, 0, 1),
		pad = frame:PointToObjectSpace(pad),
		plinths = plinths,
	})
	local model = Instance.new("Model")
	model.Name = LobbyContract.DressingName
	-- All of it at once, when it is near enough to be seen, and never before the deck.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	for _, piece in plan.pieces do
		makePiece(model, frame, piece)
	end
	for _, prop in plan.props do
		makeProp(model, frame, prop)
	end
	for _, light in plan.lights do
		makeLight(model, frame, light)
	end
	for _, at in plan.steam do
		makeSteam(model, frame * at)
	end
	model.Parent = workspace
	return model
end

return table.freeze(LobbyDressing)
