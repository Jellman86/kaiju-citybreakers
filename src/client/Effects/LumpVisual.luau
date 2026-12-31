--!strict

-- A lump of a building in a kaiju's fist: a corner of a floor or two with the windows
-- still in it, made out of a handful of plain blocks. It goes to pieces where it lands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local Fist = require(script.Parent.Fist)
local Homing = require(script.Parent.Homing)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local Sfx = require(script.Parent.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local LumpVisual = {}

local TALL = 13
-- Out of the hand and on to the curve it flies along.
local RELEASE_SECONDS = 0.12
local LONGEST_FALL = 3

type Look = { wall: Color3, floor: Color3, glass: Color3 }
local EARTH: Look = {
	wall = Color3.fromRGB(196, 182, 160),
	floor = Color3.fromRGB(138, 132, 126),
	glass = Color3.fromRGB(70, 96, 116),
}
-- White shell, as the moon's own ruins are.
local MOON: Look = {
	wall = Color3.fromRGB(232, 232, 236),
	floor = Color3.fromRGB(150, 152, 160),
	glass = Color3.fromRGB(255, 206, 128),
}
type Piece = { size: Vector3, at: CFrame, paint: string, material: Enum.Material }
local rubble = Enum.Material.Concrete
local PIECES: { Piece } = {
	{ size = Vector3.new(12, 11, 11), at = CFrame.identity, paint = "wall", material = rubble },
	-- The floors, sticking out where the rest of it was.
	{
		size = Vector3.new(17, 1.4, 14),
		at = CFrame.new(1.4, -4.6, 0.6),
		paint = "floor",
		material = rubble,
	},
	{
		size = Vector3.new(15, 1.4, 13),
		at = CFrame.new(-0.8, 1.6, -0.8) * CFrame.Angles(0, 0.12, 0),
		paint = "floor",
		material = rubble,
	},
	-- What is left of the wall next to it.
	{
		size = Vector3.new(5, 7, 9),
		at = CFrame.new(6.6, -1.2, 1) * CFrame.Angles(0, 0, -0.3),
		paint = "wall",
		material = rubble,
	},
	{
		size = Vector3.new(6, 4, 6),
		at = CFrame.new(-2.4, 6.2, 1.6) * CFrame.Angles(0.35, 0.5, 0.25),
		paint = "wall",
		material = rubble,
	},
	{
		size = Vector3.new(3.2, 3.6, 0.5),
		at = CFrame.new(-3, -1.4, -5.6),
		paint = "glass",
		material = Enum.Material.Glass,
	},
	{
		size = Vector3.new(3.2, 3.6, 0.5),
		at = CFrame.new(2.4, -1.4, -5.6),
		paint = "glass",
		material = Enum.Material.Glass,
	},
	{
		size = Vector3.new(0.5, 3.6, 3.2),
		at = CFrame.new(-6.1, -1.4, 0),
		paint = "glass",
		material = Enum.Material.Glass,
	},
}

type Held = { model: Model, step: RBXScriptConnection }
local held = setmetatable({} :: { [Model]: Held }, { __mode = "k" }) :: any

local function lookAt(position: Vector3): Look
	return if WorldPlan.RegionAt(position.X).id == "moon" then MOON else EARTH
end

local function build(at: Vector3): Model
	local look = lookAt(at) :: any
	local model = Instance.new("Model")
	model.Name = "Lump"
	for index, piece in PIECES do
		local part = Instance.new("Part")
		part.Size = piece.size
		part.CFrame = piece.at
		part.Color = look[piece.paint]
		part.Material = piece.material
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = index == 1
		part.Parent = model
		if index == 1 then
			model.PrimaryPart = part
		end
	end
	model:PivotTo(CFrame.new(at))
	model.Parent = Workspace
	return model
end

local function dust(at: Vector3, count: number, size: number, speed: number)
	DustPool.Burst(CFrame.new(at), {
		count = count,
		size = size,
		speed = speed,
		lifetime = 1.3,
		color = lookAt(at).wall:Lerp(Color3.fromRGB(120, 114, 106), 0.4),
		area = Vector3.new(9, 6, 9),
		spread = 180,
		opacity = 0.55,
	})
end

local function forget(character: Model): Held?
	local carried = held[character]
	held[character] = nil
	if carried then
		carried.step:Disconnect()
	end
	return carried
end

local function shatter(model: Model, at: Vector3)
	model:Destroy()
	Sfx.Play("Collapse", at, 0.6)
	dust(at, 14, 11, 26)
	CombatVisuals.Scrap(at + Vector3.new(0, 4, 0), 12, 52, 3.6, lookAt(at).wall)
	CameraShake.AddAt(at, 0.35, 300)
end

function LumpVisual.IsHolding(character: Model): boolean
	return held[character] ~= nil
end

-- `from` is where on the building the fist closed.
function LumpVisual.Lift(character: Model, from: Vector3)
	LumpVisual.Cancel(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local model = build(from)
	Sfx.Play("Crunch", from)
	Sfx.Play("Heave", from)
	dust(from, 10, 9, 18)
	local start = CFrame.new(from) * root.CFrame.Rotation
	local startedAt = os.clock()
	local step = RunService.PreRender:Connect(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not character.Parent or not root.Parent or not humanoid or humanoid.Health <= 0 then
			LumpVisual.Drop(character)
			return
		end
		local elapsed = os.clock() - startedAt
		local alpha = math.clamp((elapsed / CarryRules.LiftSeconds - 0.35) / 0.65, 0, 1)
		alpha = alpha * alpha * (3 - 2 * alpha)
		local sway =
			CFrame.Angles(math.sin(elapsed * 2.6) * 0.05, 0, math.cos(elapsed * 2.1) * 0.05)
		local swing = Vector3.new(0, math.sin(alpha * math.pi) * 6, 0)
		model:PivotTo(start:Lerp(Fist.Rest(character, root, TALL) * sway, alpha) + swing)
	end)
	held[character] = { model = model, step = step }
end

-- Along the curve the server worked out, turning over as it goes.
function LumpVisual.Throw(
	character: Model?,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	path: Homing.Path
)
	local carried = if character then forget(character) else nil
	local model = if carried then carried.model else build(origin)
	Sfx.Play("Hurl", origin)
	local start = model:GetPivot()
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local axis = if flat.Magnitude > 0.1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local isStrong = KaijuGrowth.Has(character, KaijuGrowth.Arm)
	local startedAt = os.clock()
	local trailAt = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		if elapsed < seconds and model.Parent then
			local at = GrabRules.Along(origin, velocity, Config.Combat.BoulderGravity, elapsed)
				+ path(elapsed)
			at = start.Position:Lerp(at, math.clamp(elapsed / RELEASE_SECONDS, 0, 1))
			model:PivotTo(
				CFrame.new(at)
					* CFrame.fromAxisAngle(axis, -GrabRules.Tumble(GrabRules.Rubble, elapsed))
					* start.Rotation
			)
			if elapsed >= trailAt then
				trailAt = elapsed + 0.08
				dust(at, 1, 6, 4)
			end
			return
		end
		connection:Disconnect()
		if not model.Parent then
			return
		end
		target += path(seconds)
		shatter(model, target)
		CombatVisuals.Shockring(
			target + Vector3.new(0, 3, 0),
			GrabRules.Loads.Building.splash * (if isStrong then KaijuGrowth.StrongArm.splash else 1),
			KaijuForm.Of(character).accent
		)
	end)
end

-- Let go of: it falls out of the hand and breaks on whatever is below.
function LumpVisual.Drop(character: Model)
	local carried = forget(character)
	if not carried then
		return
	end
	local model = carried.model
	local from = model:GetPivot()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, character }
	local ground = Workspace:Raycast(from.Position, Vector3.new(0, -260, 0), params)
	local drop = if ground then ground.Distance else 200
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		local fallen = Workspace.Gravity * 0.5 * elapsed * elapsed
		if fallen < drop and elapsed < LONGEST_FALL and model.Parent then
			model:PivotTo((from - Vector3.new(0, fallen, 0)) * CFrame.Angles(elapsed, 0, elapsed))
			return
		end
		connection:Disconnect()
		if model.Parent then
			shatter(model, from.Position - Vector3.new(0, drop, 0))
		end
	end)
end

-- Taken back: the server said no.
function LumpVisual.Cancel(character: Model)
	local carried = forget(character)
	if carried then
		carried.model:Destroy()
	end
end

return table.freeze(LumpVisual)
