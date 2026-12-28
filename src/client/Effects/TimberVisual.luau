--!strict

-- What goes with a tall building that falls over (TimberRules): its shadow on the ground
-- before it is there, and the crash all along the line. The building itself is moved by
-- CityVisualController.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraShake = require(script.Parent.CameraShake)
local DustPool = require(script.Parent.DustPool)
local Look = require(script.Parent.Parent.Look)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Sfx)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)

local TimberVisual = {}

local STEP, MOST_STEPS = 24, 8
local FAINT, DARK = 0.82, 0.42
local LIFT, EDGE = 1.2, 1.4
local FADE_SECONDS = 0.35
local DUST = Color3.fromRGB(184, 174, 158)
local PUFFS = 6

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { workspace.Terrain }
ground.IgnoreWater = false

local function groundAt(at: Vector3): (Vector3, Vector3)
	local hit = workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -110, 0), ground)
	if hit then
		return hit.Position, hit.Normal
	end
	return at, Vector3.yAxis
end

local function strip(parent: Instance, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = parent
	return part
end

-- The dark on the street that says where not to be. It lies along the whole line from the
-- start, and gets black from the foot outwards as the building comes over. A commander sees
-- it with a red edge. `grows` is off with fewer effects: then it is simply there.
function TimberVisual.Shadow(line: TimberRules.Line, seconds: number, grows: boolean)
	local isWarned = PlayerRole.IsHuman(Players.LocalPlayer)
	if not grows and not isWarned then
		return
	end
	local holder = Instance.new("Folder")
	holder.Name = "TimberShadow"
	local steps = math.clamp(math.ceil(line.height / STEP), 2, MOST_STEPS)
	local length = line.height / steps
	local dark = table.create(steps) :: { Part }
	for index = 1, steps do
		local at, normal = groundAt(line.foot + line.way * (index - 0.5) * length)
		local flat = line.way - normal * line.way:Dot(normal)
		local frame = CFrame.lookAlong(at + normal * LIFT, flat.Unit, normal)
		local long = length * 1.04
		dark[index] = strip(
			holder,
			Vector3.new(line.half * 2, 0.2, long),
			frame,
			Color3.new(0.03, 0.03, 0.05)
		)
		if isWarned then
			for _, side in { -1, 1 } do
				local edge = strip(
					holder,
					Vector3.new(EDGE, 0.4, long),
					frame * CFrame.new(side * line.half, 0.1, 0),
					Look.Color.Red
				)
				edge.Material = Enum.Material.Neon
				edge.Transparency = 0.15
			end
		end
	end
	holder.Parent = workspace

	task.spawn(function()
		local elapsed = 0
		while elapsed < seconds do
			local reach = if grows
				then math.sin(TimberRules.Tilt(elapsed / seconds)) * steps
				else steps
			for index, part in dark do
				local share = math.clamp(reach - index + 1.5, 0, 1)
				part.Transparency = FAINT + (DARK - FAINT) * share
			end
			elapsed += RunService.Heartbeat:Wait()
		end
		for _, part in holder:GetChildren() do
			if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
				part:Destroy()
			end
		end
		elapsed = 0
		while elapsed < FADE_SECONDS do
			elapsed += RunService.Heartbeat:Wait()
			for _, part in dark do
				part.Transparency = DARK + (1 - DARK) * math.min(1, elapsed / FADE_SECONDS)
			end
		end
		holder:Destroy()
	end)
end

-- The one who knocked it down looks on from far behind their kaiju, where a thump that goes by
-- the distance to the view is next to nothing.
local function thump(line: TimberRules.Line, middle: Vector3)
	local player = Players.LocalPlayer
	local character = player.Character
	if
		character
		and PlayerRole.IsKaiju(player)
		and (character:GetPivot().Position - line.foot).Magnitude < TimberRules.FeltFrom
	then
		CameraShake.Add(TimberRules.Thump(line.height))
	else
		CameraShake.AddAt(middle, 0.5 + line.height / 260, 620)
	end
end

-- Where the roof comes down: a column of dust, and more of it out to both sides, so that it
-- shows over and round a kaiju that stands in front of it.
local function crash(line: TimberRules.Line)
	local plume, roll = TimberRules.Plume, TimberRules.Roll
	local tip = (groundAt(line.foot + line.way * line.height * 0.92)) + Vector3.new(0, 4, 0)
	DustPool.Burst(CFrame.new(tip), {
		count = 14,
		size = plume.size,
		speed = plume.speed,
		lifetime = plume.lifetime,
		color = DUST,
		area = Vector3.new(line.half, 2, line.half),
		spread = 14,
	})
	local side = Vector3.new(-line.way.Z, 0, line.way.X)
	for _, sign in { -1, 1 } do
		local out = (side * sign + Vector3.new(0, 0.3, 0)).Unit
		DustPool.Burst(CFrame.fromMatrix(tip + side * sign * line.half, line.way, out), {
			count = 9,
			size = roll.size,
			speed = roll.speed,
			lifetime = roll.lifetime,
			color = DUST,
			area = Vector3.new(line.half, 2, 6),
			spread = 16,
		})
	end
end

-- It is down: a thump, and dust and bits of wall from one end to the other.
function TimberVisual.Land(line: TimberRules.Line, isFar: boolean, isDusty: boolean)
	local middle = line.foot + line.way * line.height / 2
	thump(line, middle)
	if isFar then
		DustPool.Burst(CFrame.new(middle + Vector3.new(0, 6, 0)), {
			count = 9,
			size = 40,
			speed = 30,
			lifetime = 4,
			color = DUST,
			area = Vector3.new(line.half, 4, line.half),
		})
		return
	end
	Sfx.Play("TimberLand", middle)
	local puffs = if isDusty then PUFFS else 3
	for index = 1, puffs do
		local at = line.foot + line.way * line.height * (index - 0.5) / puffs
		DustPool.Burst(CFrame.lookAlong((groundAt(at)) + Vector3.new(0, 4, 0), line.way), {
			count = if isDusty then 13 else 6,
			size = math.clamp(line.half * 1.1, 14, 40),
			speed = 40,
			lifetime = 4.6,
			color = DUST,
			area = Vector3.new(line.half * 2, 2, line.height / puffs),
		})
	end
	if isDusty then
		crash(line)
	end
end

return table.freeze(TimberVisual)
