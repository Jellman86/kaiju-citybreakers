--!strict

-- A car in a kaiju's hand: up off the street, held beside its head, and through the
-- air to wherever the server says it comes down. Everybody draws their own. A lump of a
-- building goes the same way and is drawn by LumpVisual, and the heart of a core by
-- HeartVisual.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local CrumpleRules = require(ReplicatedStorage.Shared.CrumpleRules)
local CrumpleVisual = require(script.Parent.CrumpleVisual)
local DustPool = require(script.Parent.DustPool)
local Fist = require(script.Parent.Fist)
local Homing = require(script.Parent.Homing)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local HeartVisual = require(script.Parent.HeartVisual)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LumpVisual = require(script.Parent.LumpVisual)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local CarryVisual = {}

-- Larger than life once it is off the ground: its fist is twice as long as a car, and
-- a car no bigger than its knuckles is lost up there.
local IN_HAND = 1.75
-- Or much larger, in a round of GIANT CARS.
local function inHand(): number
	return IN_HAND * (if RoundTwist.Is(RoundTwist.GiantCars) then RoundTwist.GiantCar.size else 1)
end
-- Out of the hands and on to the curve it flies along.
local RELEASE_SECONDS = 0.12
local WRECK_SECONDS = 7
local SINK_SECONDS = 0.8
-- How hard it folds up against what it was thrown at, and then against the road.
local IMPACT = 1
local LANDING = 0.6
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

type Held = { part: MeshPart, step: RBXScriptConnection, size: Vector3 }

local held = setmetatable({} :: { [Model]: Held }, { __mode = "k" }) :: any
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- What a wreck would come to rest on: a street, a roof or a hillside, but nobody's
-- head and nothing that is about to drive off.
local function groundUnder(position: Vector3): Vector3?
	local moving = {} :: { Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(moving, player.Character)
		end
	end
	local computer = KaijuLocator.Ai()
	if computer then
		table.insert(moving, computer)
	end
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		table.insert(moving, vehicle)
	end
	groundParams.FilterDescendantsInstances = moving
	-- On a slope it may be inside the hill already.
	for _, above in { 0, 16, 48 } do
		local hit = Workspace:Raycast(
			position + Vector3.new(0, above, 0),
			Vector3.new(0, -260 - above, 0),
			groundParams
		)
		if hit then
			return hit.Position
		end
	end
	return nil
end

function CarryVisual.IsHolding(character: Model?): boolean
	return character ~= nil
		and (
			held[character] ~= nil
			or LumpVisual.IsHolding(character)
			or HeartVisual.IsHolding(character)
		)
end

local function forget(character: Model): Held?
	local carried = held[character]
	held[character] = nil
	if carried then
		carried.step:Disconnect()
	end
	return carried
end

-- `from` is where the car was standing.
function CarryVisual.Lift(character: Model, kind: string, from: CFrame)
	if kind == GrabRules.Rubble then
		LumpVisual.Lift(character, from.Position)
		return
	elseif kind == GrabRules.Kind.Heart then
		HeartVisual.Lift(character, from.Position)
		return
	end
	local old = forget(character)
	if old then
		old.part:Destroy()
	end
	local root = rootOf(character)
	local part = PropKit.Clone(kind, CarryRules.ScaleOf(kind))
	if not root or not part then
		return
	end
	local size = part.Size
	local start = CFrame.new(from.Position) * from.Rotation
	part.CFrame = start
	part.Parent = Workspace
	Sfx.Play("Bump", from.Position)
	Sfx.Play("Heave", from.Position)
	DustPool.Burst(CFrame.new(from.Position), {
		count = 8,
		size = 7,
		speed = 14,
		lifetime = 1.2,
		color = Color3.fromRGB(150, 142, 130),
		area = Vector3.new(8, 1, 8),
		opacity = 0.5,
	})
	local grown = inHand()
	local startedAt = os.clock()
	local step = RunService.PreRender:Connect(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not character.Parent or not root.Parent or not humanoid or humanoid.Health <= 0 then
			CarryVisual.Drop(character)
			return
		end
		local elapsed = os.clock() - startedAt
		-- The hand gets to it first, then bring it up.
		local alpha = math.clamp((elapsed / CarryRules.LiftSeconds - 0.35) / 0.65, 0, 1)
		alpha = alpha * alpha * (3 - 2 * alpha)
		local sway =
			CFrame.Angles(math.sin(elapsed * 2.6) * 0.05, 0, math.cos(elapsed * 2.1) * 0.05)
		local wanted = Fist.Rest(character, root, size.Y * grown) * sway
		part.Size = size * (1 + (grown - 1) * alpha)
		-- Out and round the body instead of through it.
		local swing = Vector3.new(0, math.sin(alpha * math.pi) * 6, 0)
		part.CFrame = start:Lerp(wanted, alpha) + swing
	end)
	held[character] = { part = part, step = step, size = size }
end

-- Down on whichever side it was coming down on: its wheels, its roof or a door.
local function settle(part: MeshPart, ground: Vector3): MeshPart
	local down = part.CFrame:VectorToObjectSpace(-Vector3.yAxis)
	local under = CrumpleRules.Underside(down)
	local bent = CrumpleVisual.Hit(part, part.CFrame:VectorToWorldSpace(under), LANDING)
	if not bent then
		part.Size *= Vector3.new(1.1, 0.34, 1.06)
		local _, yaw = part.CFrame:ToOrientation()
		part.CFrame = CFrame.new(ground + Vector3.new(0, part.Size.Y / 2 - 0.2, 0))
			* CFrame.Angles(0.07, yaw, -0.1)
		return part
	end
	-- The turn that puts that side flat on the road, and no more turn than that.
	local was = bent.CFrame:VectorToWorldSpace(under)
	local axis = was:Cross(-Vector3.yAxis)
	local turn = if axis.Magnitude > 0.001
		then CFrame.fromAxisAngle(axis.Unit, was:Angle(-Vector3.yAxis))
		else CFrame.identity
	local tall = if under.Y ~= 0 then bent.Size.Y else bent.Size.X
	-- That side has been pushed in, so the middle is nearer to the road than it was.
	local middle = tall * (0.5 - CrumpleRules.Depth * LANDING * 0.8)
	bent.CFrame = CFrame.new(ground + Vector3.new(0, middle, 0))
		* CFrame.Angles(0.05, 0, -0.06)
		* turn
		* bent.CFrame.Rotation
	return bent
end

local function burnOut(fresh: MeshPart, ground: Vector3)
	local part = settle(fresh, ground)
	for _, look in
		{
			{ image = FIRE, size = 4.5, rate = 26, life = 0.5, light = 0.9 },
			{ image = SMOKE, size = 6, rate = 9, life = 1.9, light = 0 },
		}
	do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = look.image
		emitter.Color = if look.light > 0
			then ColorSequence.new(Color3.fromRGB(255, 200, 110), Color3.fromRGB(255, 92, 34))
			else ColorSequence.new(Color3.fromRGB(58, 56, 58))
		emitter.LightEmission = look.light
		emitter.LightInfluence = if look.light > 0 then 0 else 1
		emitter.Size =
			NumberSequence.new(look.size * 0.7, look.size * (if look.light > 0 then 0.3 else 2))
		emitter.Transparency = NumberSequence.new(0.3, 1)
		emitter.Lifetime = NumberRange.new(look.life * 0.7, look.life)
		emitter.Speed = NumberRange.new(5, 9)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Rate = look.rate
		emitter.Parent = part
	end
	task.delay(WRECK_SECONDS, function()
		for _, child in part:GetChildren() do
			if child:IsA("ParticleEmitter") then
				child.Enabled = false
			end
		end
		local from = part.CFrame
		local startedAt = os.clock()
		local connection: RBXScriptConnection
		connection = RunService.PreRender:Connect(function()
			local alpha = (os.clock() - startedAt) / SINK_SECONDS
			if alpha >= 1 or not part.Parent then
				connection:Disconnect()
				part:Destroy()
				return
			end
			part.CFrame = from - Vector3.new(0, alpha * (part.Size.Y + 2), 0)
		end)
	end)
end

-- Drops from where it is to whatever is below, and is a wreck from then on.
local function fallAndBurn(part: MeshPart, from: CFrame)
	local ground = groundUnder(from.Position)
	if not ground then
		part:Destroy()
		return
	end
	local rest = ground
	local drop = math.max(0, from.Position.Y - rest.Y - part.Size.Y / 2)
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		local fallen = Workspace.Gravity * 0.5 * elapsed * elapsed
		if fallen < drop and part.Parent then
			part.CFrame = (from - Vector3.new(0, fallen, 0))
				* CFrame.Angles(elapsed * 2, 0, elapsed)
			return
		end
		connection:Disconnect()
		if part.Parent then
			Sfx.Play("Crunch", rest)
			burnOut(part, rest)
		end
	end)
end

-- Along the curve the server worked out, turning over as it goes.
function CarryVisual.Throw(
	character: Model?,
	kind: string,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	-- What it follows, and where that was going.
	lock: Model?,
	lead: Vector3?
)
	local path = Homing.After(lock, lead, target, seconds, "Throw")
	if kind == GrabRules.Rubble then
		LumpVisual.Throw(character, origin, velocity, target, seconds, path)
		return
	elseif kind == GrabRules.Kind.Heart then
		HeartVisual.Throw(character, origin, velocity, target, seconds, path)
		return
	end
	local carried = if character then forget(character) else nil
	local strength = if KaijuGrowth.Has(character, KaijuGrowth.Arm)
		then KaijuGrowth.StrongArm.splash
		else 1
	if RoundTwist.Is(RoundTwist.GiantCars) then
		strength = RoundTwist.GiantCar.splash
	end
	local part = if carried
		then carried.part
		else PropKit.Clone(kind, CarryRules.ScaleOf(kind) * inHand())
	Sfx.Play("Hurl", origin)
	if not part then
		return
	end
	if not carried then
		part.CFrame = CFrame.new(origin)
		part.Parent = Workspace
	end
	local start = part.CFrame
	local fall = Vector3.new(0, -Config.Combat.BoulderGravity / 2, 0)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local axis = if flat.Magnitude > 0.1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local startedAt = os.clock()
	local trailAt = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		if elapsed < seconds and part.Parent then
			local at = origin + velocity * elapsed + fall * elapsed * elapsed + path(elapsed)
			at = start.Position:Lerp(at, math.clamp(elapsed / RELEASE_SECONDS, 0, 1))
			part.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(axis, -elapsed * 8) * start.Rotation
			if elapsed >= trailAt then
				trailAt = elapsed + 0.07
				DustPool.Burst(CFrame.new(at), {
					count = 1,
					size = 5,
					speed = 3,
					lifetime = 0.7,
					color = Color3.fromRGB(84, 82, 84),
					area = Vector3.one * 4,
					spread = 180,
					opacity = 0.45,
				})
			end
			return
		end
		connection:Disconnect()
		if not part.Parent then
			return
		end
		target += path(seconds)
		CombatVisuals.Explosion(target + Vector3.new(0, 3, 0), 22 * strength)
		if strength > 1 then
			CombatVisuals.Shockring(
				target + Vector3.new(0, 3, 0),
				CarryRules.Splash * strength,
				KaijuForm.Of(character).accent
			)
		end
		CombatVisuals.Scrap(
			target + Vector3.new(0, 3, 0),
			8,
			64,
			2.4,
			Color3.fromRGB(104, 104, 110)
		)
		CameraShake.AddAt(target, 0.4, 320)
		-- A little way back from whatever it hit, or it would be inside a wall.
		local back = if flat.Magnitude > 0.1 then flat.Unit * 5 else Vector3.zero
		local blow = velocity + fall * 2 * seconds
		local wreck = CrumpleVisual.Hit(part, blow, IMPACT) or part
		fallAndBurn(wreck, CFrame.new(target - back + Vector3.new(0, 3, 0)) * wreck.CFrame.Rotation)
	end)
end

-- Let go of: it falls out of the hands and is a wreck where it lands.
function CarryVisual.Drop(character: Model)
	LumpVisual.Drop(character)
	HeartVisual.Drop(character)
	local carried = forget(character)
	if not carried then
		return
	end
	carried.part.Size = carried.size
	fallAndBurn(carried.part, carried.part.CFrame)
end

-- Taken back: the server said no.
function CarryVisual.Cancel(character: Model)
	LumpVisual.Cancel(character)
	HeartVisual.Cancel(character)
	local carried = forget(character)
	if carried then
		carried.part:Destroy()
	end
end

return table.freeze(CarryVisual)
