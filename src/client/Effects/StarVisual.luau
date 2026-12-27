--!strict

-- Perigon's stars. Pale lights climb out of the ground all round it and turn in a crooked
-- ring over its head; then one after another they streak off, bow out to one side, and
-- come in on whatever they were sent at with a crack of light. The server says where each
-- one starts, how fast it goes and where it lands (VolleyRules).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local DustPool = require(script.Parent.DustPool)
local Homing = require(script.Parent.Homing)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local Sfx = require(script.Parent.Sfx)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)

type Star = { part: Part, halo: Part, trail: Trail }

local StarVisual = {}

local localPlayer = Players.LocalPlayer
local volley = VolleyRules.Stars
local DUST = Color3.fromRGB(206, 206, 216)
-- How far one bows out on its way, as a share of how far it goes, and at most.
local BOW, MOST_BOW = 0.16, 46
-- Stars waiting round each kaiju for their turn.
local waiting = setmetatable({} :: { [Model]: { Star } }, { __mode = "k" })

local function isCalm(): boolean
	return localPlayer:GetAttribute("ReducedEffects") == true
end

local function ball(name: string, size: number, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function build(character: Model?): Star
	local form = KaijuForm.Of(character)
	local size = 5.4 * KaijuGrowth.Size(character)
	local part = ball("Star", size, form.core, Enum.Material.Neon)
	local halo = ball("StarHalo", size * 2.3, form.accent, Enum.Material.ForceField)
	halo.Transparency = 0.35
	halo.Parent = part
	local high, low = Instance.new("Attachment"), Instance.new("Attachment")
	high.Position, low.Position = Vector3.new(0, size * 0.55, 0), Vector3.new(0, -size * 0.55, 0)
	high.Parent, low.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = high, low
	trail.Color = ColorSequence.new(form.core, form.accent)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 2
	trail.FaceCamera = true
	trail.Lifetime = 0.3
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = part
	part.Parent = workspace
	return { part = part, halo = halo, trail = trail }
end

local function place(star: Star, frame: CFrame)
	star.part.CFrame = frame
	star.halo.CFrame = frame
end

function StarVisual.Drop(character: Model)
	local stars = waiting[character]
	waiting[character] = nil
	for _, star in stars or {} do
		star.part:Destroy()
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

function StarVisual.Gather(character: Model, count: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	StarVisual.Drop(character)
	local form = KaijuForm.Of(character)
	local stars = {} :: { Star }
	for index = 1, count do
		stars[index] = build(character)
	end
	waiting[character] = stars
	Sfx.Play("StarsCall", root.Position)
	local ground = workspace:Raycast(root.Position, Vector3.new(0, -120, 0), groundParams)
	local low = if ground then ground.Position.Y - root.Position.Y else -30 * form.scale
	CombatVisuals.Shockring(root.Position + Vector3.new(0, low + 2, 0), 40, form.accent)
	DustPool.Burst(root.CFrame * CFrame.new(0, low, 0), {
		count = if isCalm() then 6 else 14,
		size = 12,
		speed = 26,
		lifetime = 1.4,
		color = DUST,
		area = Vector3.new(40, 2, 40),
		spread = 25,
		opacity = 0.45,
	})
	local startedAt = os.clock()
	local lasts = VolleyRules.Seconds(volley, count) + 1
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = os.clock() - startedAt
		if waiting[character] ~= stars or elapsed > lasts or not root.Parent then
			connection:Disconnect()
			if waiting[character] == stars then
				StarVisual.Drop(character)
			end
			return
		end
		for index, star in stars do
			if not star.part.Parent then
				continue
			end
			local late = (index - 1) / count * volley.windup * 0.4
			local risen = 1 - (1 - math.clamp((elapsed - late) / (volley.windup * 0.6), 0, 1)) ^ 3
			local over = VolleyRules.From(volley, index) * form.scale
			local turn = elapsed * 1.9 * risen
			local around = CFrame.Angles(0, turn, 0)
				:VectorToWorldSpace(Vector3.new(over.X, 0, over.Z) * (2 - risen))
			local bob = math.sin(elapsed * 4 + index * 1.3) * 1.6
			place(
				star,
				root.CFrame * CFrame.new(around.X, low + (over.Y - low) * risen + bob, around.Z)
			)
		end
	end)
end

local function burst(character: Model?, at: Vector3)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	Sfx.Play("StarHit", at)
	CameraShake.AddAt(at, 0.22, 240)
	CombatVisuals.Flash(at, form.core, 9 + 2 * level)
	CombatVisuals.Sparks(at, form.accent, if isCalm() then 6 else 12 + 4 * level, 46)
	if isCalm() then
		return
	end
	CombatVisuals.Shockring(at, volley.load.splash * (0.8 + 0.12 * level), form.accent)
	DustPool.Burst(CFrame.new(at), {
		count = 4,
		size = 9,
		speed = 24,
		lifetime = 1,
		color = DUST,
		area = Vector3.new(8, 4, 8),
		spread = 90,
		opacity = 0.5,
	})
end

function StarVisual.Shoot(
	character: Model?,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	lock: Model?,
	lead: Vector3?
)
	local path = Homing.After(lock, lead, target, seconds, "Stars")
	local from, star = origin, nil :: Star?
	local stars = if character then waiting[character] else nil
	if stars then
		-- The next one out of the ring, from wherever it has got to.
		for index, candidate in stars do
			if candidate.part.Parent then
				star = candidate
				from = candidate.part.Position
				table.remove(stars, index)
				break
			end
		end
	end
	local flying = star or build(character)
	flying.trail.Lifetime = 0.42
	Sfx.Play("StarShot", from)
	local way = if velocity.Magnitude > 0.1 then velocity.Unit else Vector3.zAxis
	local across = way:Cross(Vector3.yAxis)
	across = if across.Magnitude > 0.05 then across.Unit else Vector3.xAxis
	local bow = math.min(MOST_BOW, velocity.Magnitude * seconds * BOW)
	local side = (across * (math.random() * 2 - 1) + Vector3.yAxis * (0.35 + 0.5 * math.random()))
		* bow
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function()
		local elapsed = math.min(os.clock() - startedAt, seconds)
		local share = elapsed / math.max(seconds, 0.01)
		local at = origin
			+ velocity * elapsed
			+ path(elapsed)
			-- Out of the ring it was in, then out to its side and back in again.
			+ (from - origin) * (1 - share) ^ 2
			+ side * math.sin(math.pi * share ^ 0.8)
		if share < 1 then
			local before = flying.part.Position
			place(
				flying,
				if (at - before).Magnitude > 0.05
					then CFrame.lookAt(at, at * 2 - before)
					else CFrame.new(at)
			)
			return
		end
		connection:Disconnect()
		place(flying, CFrame.new(at))
		flying.part.Transparency = 1
		flying.halo.Transparency = 1
		Debris:AddItem(flying.part, 0.5)
		burst(character, at)
	end)
end

return StarVisual
