--!strict

-- The heart of a core in a kaiju's fist (HeartRules): a ball of light in a broken cage,
-- beating. It lights up the street, leaves a streak when it is thrown and goes off like
-- nothing else in the game. Everybody draws their own (CarryVisual).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local Fist = require(script.Parent.Fist)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local Homing = require(script.Parent.Homing)
local Sfx = require(script.Parent.Sfx)

local HeartVisual = {}

-- The colour that cores have everywhere else in the game.
local LIGHT = GameMode.Default.accent
local PALE = LIGHT:Lerp(Color3.new(1, 1, 1), 0.65)
local CAGE = Color3.fromRGB(44, 48, 58)
local ACROSS, TALL = 11, 15
local RELEASE_SECONDS = 0.12
local BEAT_SECONDS = 0.8
local OUT_SECONDS = 0.35

type Heart = {
	model: Model,
	glow: Part,
	halo: Part,
}
type Held = { heart: Heart, step: RBXScriptConnection }
local held = setmetatable({} :: { [Model]: Held }, { __mode = "k" }) :: any

local function isCalm(): boolean
	return Players.LocalPlayer:GetAttribute("ReducedEffects") == true
end

local function piece(
	model: Model,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = model
	return part
end

local function build(at: Vector3): Heart
	local model = Instance.new("Model")
	model.Name = "CoreHeart"
	local glow = piece(model, Vector3.one * ACROSS, CFrame.identity, PALE, Enum.Material.Neon)
	glow.Shape = Enum.PartType.Ball
	local halo =
		piece(model, Vector3.one * ACROSS * 1.35, CFrame.identity, LIGHT, Enum.Material.Neon)
	halo.Shape = Enum.PartType.Ball
	halo.Transparency = 0.72
	-- What is left of the cage it sat in: four ribs, and the pipes it was torn off.
	for index = 1, 4 do
		local turn = CFrame.Angles(0, index * math.pi / 2 + 0.3, 0)
		piece(
			model,
			Vector3.new(1.4, 11 + index % 2 * 2, 2.4),
			turn * CFrame.new(0, 0, -6.4) * CFrame.Angles(0.12, 0, 0),
			CAGE,
			Enum.Material.Metal
		)
	end
	for index, lean in { 0.5, -0.7, 0.2 } do
		piece(
			model,
			Vector3.new(1.8, 5, 1.8),
			CFrame.Angles(0, index * 2.1, lean) * CFrame.new(0, 7.4, 0),
			CAGE,
			Enum.Material.Metal
		)
	end
	local light = Instance.new("PointLight")
	light.Color = LIGHT
	light.Range = 60
	light.Brightness = 4
	light.Parent = glow
	model.PrimaryPart = glow
	model:PivotTo(CFrame.new(at))
	model.Parent = Workspace
	return { model = model, glow = glow, halo = halo }
end

-- Two knocks and a rest, as a heart does.
local function beat(heart: Heart, elapsed: number)
	local t = elapsed % BEAT_SECONDS / BEAT_SECONDS
	local knock = math.max(0, 1 - math.abs(t - 0.12) / 0.12)
		+ 0.6 * math.max(0, 1 - math.abs(t - 0.38) / 0.12)
	local swell = 1 + 0.12 * knock
	heart.glow.Size = Vector3.one * ACROSS * swell
	heart.halo.Size = Vector3.one * ACROSS * 1.35 * (1 + 0.24 * knock)
end

local function forget(character: Model): Held?
	local carried = held[character]
	held[character] = nil
	if carried then
		carried.step:Disconnect()
	end
	return carried
end

function HeartVisual.IsHolding(character: Model?): boolean
	return character ~= nil and held[character] ~= nil
end

-- `from` is where on the core the fist went in.
function HeartVisual.Lift(character: Model, from: Vector3)
	HeartVisual.Cancel(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local heart = build(from)
	Sfx.Play("Crunch", from)
	Sfx.Play("Heave", from)
	CombatVisuals.Sparks(from, LIGHT, if isCalm() then 16 else 46, 70)
	CombatVisuals.Scrap(from, if isCalm() then 5 else 12, 56, 3.4, CAGE)
	CameraShake.AddAt(from, 0.5, 340)
	local start = CFrame.new(from) * root.CFrame.Rotation
	local startedAt = os.clock()
	local beats = 0
	local step = RunService.PreRender:Connect(function()
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not character.Parent or not root.Parent or not humanoid or humanoid.Health <= 0 then
			HeartVisual.Drop(character)
			return
		end
		local elapsed = os.clock() - startedAt
		local alpha = math.clamp((elapsed / CarryRules.LiftSeconds - 0.35) / 0.65, 0, 1)
		alpha = alpha * alpha * (3 - 2 * alpha)
		local swing = Vector3.new(0, math.sin(alpha * math.pi) * 6, 0)
		heart.model:PivotTo(start:Lerp(Fist.Rest(character, root, TALL), alpha) + swing)
		if not isCalm() then
			beat(heart, elapsed)
		end
		if math.floor(elapsed / BEAT_SECONDS) > beats then
			beats += 1
			Sfx.Play("Heartbeat", heart.glow.Position)
		end
	end)
	held[character] = { heart = heart, step = step }
end

local function burst(heart: Heart, at: Vector3)
	heart.model:Destroy()
	local splash = HeartRules.Load.splash
	CombatVisuals.Explosion(at + Vector3.new(0, 6, 0), splash * 0.7)
	CombatVisuals.Flash(at + Vector3.new(0, 10, 0), PALE, splash * 0.5)
	CombatVisuals.Shockring(at + Vector3.new(0, 3, 0), splash, LIGHT)
	if not isCalm() then
		task.delay(0.12, CombatVisuals.Shockring, at + Vector3.new(0, 14, 0), splash * 0.7, PALE)
	end
	CombatVisuals.Scrap(at + Vector3.new(0, 5, 0), if isCalm() then 6 else 14, 78, 3.4, CAGE)
	Sfx.Play("HeartBurst", at)
	CameraShake.AddAt(at, 0.9, 700)
end

-- Along the curve the server worked out.
function HeartVisual.Throw(
	character: Model?,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	path: Homing.Path
)
	local carried = if character then forget(character) else nil
	local heart: Heart = if carried then carried.heart else build(origin)
	local model = heart.model
	Sfx.Play("Hurl", origin)
	if not isCalm() then
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, bottom.Position =
			Vector3.new(0, ACROSS * 0.4, 0), Vector3.new(0, -ACROSS * 0.4, 0)
		top.Parent, bottom.Parent = heart.glow, heart.glow
		local streak = Instance.new("Trail")
		streak.Attachment0, streak.Attachment1 = top, bottom
		streak.Color = ColorSequence.new(PALE, LIGHT)
		streak.Transparency = NumberSequence.new(0.2, 1)
		streak.LightEmission = 1
		streak.FaceCamera = true
		streak.Lifetime = 0.5
		streak.Parent = heart.glow
	end
	local start = model:GetPivot()
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		if elapsed < seconds and model.Parent then
			local at = GrabRules.Along(origin, velocity, Config.Combat.BoulderGravity, elapsed)
				+ path(elapsed)
			at = start.Position:Lerp(at, math.clamp(elapsed / RELEASE_SECONDS, 0, 1))
			model:PivotTo(CFrame.new(at) * CFrame.Angles(0, elapsed * 5, elapsed * 3))
			return
		end
		connection:Disconnect()
		if model.Parent then
			burst(heart, target + path(seconds))
		end
	end)
end

-- Let go of, or the end of the round: it goes out where it is.
function HeartVisual.Drop(character: Model)
	local carried = forget(character)
	if not carried then
		return
	end
	local heart: Heart = carried.heart
	CombatVisuals.Sparks(heart.glow.Position, LIGHT, 20, 40)
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local left = 1 - (os.clock() - startedAt) / OUT_SECONDS
		if left <= 0 or not heart.model.Parent then
			connection:Disconnect()
			heart.model:Destroy()
			return
		end
		heart.glow.Size = Vector3.one * ACROSS * left
		heart.halo.Size = Vector3.one * ACROSS * 1.35 * left
	end)
end

-- Taken back: the server said no.
function HeartVisual.Cancel(character: Model)
	local carried = forget(character)
	if carried then
		carried.heart.model:Destroy()
	end
end

return table.freeze(HeartVisual)
