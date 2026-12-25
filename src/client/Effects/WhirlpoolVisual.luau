--!strict

-- Maelgrim's whirlpool as everybody sees it: a ring on the ground while it gathers,
-- ribbons of water winding in and up around loose rock, and the burst that throws
-- it all out again. If the player looking is a commander on foot inside it, this
-- also drags them along.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local Whirlpool = require(ReplicatedStorage.Shared.Whirlpool)

type Ribbon = {
	part: BasePart,
	trail: Trail?,
	-- Where it is on its way in: 0 at the rim, 1 in the middle.
	along: number,
	turn: number,
	speed: number,
	spin: Vector3,
}

local WhirlpoolVisual = {}

local combat = Config.Combat
-- Tall enough to stand over the kaiju that made it, who is usually looking at it
-- from right behind its own back.
local WAIST_HEIGHT = 46
local WAIST_RADIUS = 9
local SPOUT_HEIGHT = 170
local SPOUT_RADIUS = 36
-- How much of a ribbon's way is on the ground, coming in to the middle.
local INWARD_SHARE = 0.55
-- assets/sky/sea_sky.py
local STREAKS = "rbxassetid://111704995833487"
local WHITE = Color3.new(1, 1, 1)
local SAND = Color3.fromRGB(150, 140, 116)
local FADE_SECONDS = 0.45
local localPlayer = Players.LocalPlayer

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude

local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function ribbon(folder: Folder, accent: Color3, index: number, count: number): Ribbon
	local width = 4 + index % 3 * 3.5
	local part = piece("Ribbon", Vector3.one * 0.2, accent, Enum.Material.Neon)
	part.Transparency = 1
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, width / 2, 0)
	bottom.Position = Vector3.new(0, -width / 2, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color =
		ColorSequence.new(accent:Lerp(WHITE, if index % 2 == 0 then 0.75 else 0.2), accent)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Pointed at the front, thinning out behind.
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.18, 1),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	trail.LightEmission = 0.7
	trail.LightInfluence = 0.2
	trail.Lifetime = 0.95
	trail.MinLength = 0.6
	for _, child in { top, bottom, trail } :: { Instance } do
		child.Parent = part
	end
	part.Parent = folder
	return {
		part = part,
		trail = trail,
		along = index / count,
		turn = index * 2.399,
		speed = 0.55 + index % 4 * 0.08,
		spin = Vector3.zero,
	}
end

local function rock(folder: Folder, index: number, count: number): Ribbon
	local size = 2 + index * 1.7 % 3
	local part = piece("Rock", Vector3.new(size, size * 0.8, size * 1.2), SAND, Enum.Material.Slate)
	part.Parent = folder
	return {
		part = part,
		trail = nil,
		along = index / count,
		turn = index * 1.7,
		speed = 0.4,
		spin = Vector3.new(index, index * 2, 1) * 0.7,
	}
end

local function funnel(center: Vector3, along: number, turn: number): Vector3
	local radius, height
	if along < INWARD_SHARE then
		local t = along / INWARD_SHARE
		radius = WAIST_RADIUS + (combat.WhirlpoolRadius * 0.92 - WAIST_RADIUS) * (1 - t) ^ 1.3
		height = 2.5 + (WAIST_HEIGHT - 2.5) * t ^ 2.2
	else
		local t = (along - INWARD_SHARE) / (1 - INWARD_SHARE)
		radius = WAIST_RADIUS + (SPOUT_RADIUS - WAIST_RADIUS) * t ^ 1.6
		height = WAIST_HEIGHT + (SPOUT_HEIGHT - WAIST_HEIGHT) * t
	end
	return center + Vector3.new(math.cos(turn) * radius, height, math.sin(turn) * radius)
end

-- The body of the spout: water seen through water, always rising.
local function column(folder: Folder, center: Vector3, accent: Color3): { Beam }
	local anchor = piece("Column", Vector3.one, accent, Enum.Material.Neon)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(center)
	local beams = {} :: { Beam }
	-- From, to, width there, width here, how fast it climbs.
	for _, shape in
		{
			{ 0, WAIST_HEIGHT, 74, 22, 0.9 },
			{ WAIST_HEIGHT, SPOUT_HEIGHT, 22, 84, 1.4 },
		}
	do
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Position = Vector3.new(0, shape[1], 0)
		high.Position = Vector3.new(0, shape[2], 0)
		low.Parent, high.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.Width0, beam.Width1 = shape[3], shape[4]
		beam.Texture = STREAKS
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = shape[5]
		beam.Color = ColorSequence.new(accent:Lerp(WHITE, 0.35))
		beam.LightEmission = 0.6
		beam.LightInfluence = 0.2
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = anchor
		table.insert(beams, beam)
	end
	anchor.Parent = folder
	return beams
end

-- Fades in at the top and bottom of the whole column, not at the waist.
local function showColumn(beams: { Beam }, strength: number)
	local clear = 1 - 0.95 * strength
	beams[1].Transparency = NumberSequence.new(1 - 0.6 * strength, clear)
	beams[2].Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear),
		NumberSequenceKeypoint.new(0.6, 1 - 0.8 * strength),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Moves a commander on foot towards the middle, and stops them at walls.
local function drag(center: Vector3, dt: number)
	if localPlayer:GetAttribute(PlayerRole.Attribute) ~= PlayerRole.Human then
		return
	end
	if not VehicleContract.IsOnFoot(localPlayer) then
		return
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
		or not humanoid
		or humanoid.Health <= 0
	then
		return
	end
	local step = Whirlpool.Pull(center, root.Position) * dt
	if step.Magnitude < 1e-3 then
		return
	end
	wallParams.FilterDescendantsInstances = { character }
	if workspace:Raycast(root.Position, step.Unit * (step.Magnitude + 1.6), wallParams) then
		return
	end
	root.CFrame += step
end

local function burst(center: Vector3, accent: Color3, reduced: boolean)
	Sfx.Play("WhirlpoolBurst", center)
	CameraShake.AddAt(center, 0.9, 560)
	CombatVisuals.Flash(center + Vector3.new(0, 10, 0), accent:Lerp(WHITE, 0.6), 20)
	CombatVisuals.Shockring(center + Vector3.new(0, 2, 0), combat.WhirlpoolRadius, accent)
	CombatVisuals.Sparks(center + Vector3.new(0, 14, 0), accent, 36, 70)
	-- A spout of water, then sand all round it.
	DustPool.Burst(CFrame.new(center) * CFrame.Angles(math.rad(90), 0, 0), {
		count = if reduced then 10 else 24,
		size = 15,
		speed = 96,
		lifetime = 1.2,
		color = accent:Lerp(WHITE, 0.55),
		area = Vector3.new(14, 14, 2),
		spread = 24,
		opacity = 0.6,
	})
	DustPool.Burst(CFrame.new(center + Vector3.new(0, 3, 0)), {
		count = if reduced then 8 else 18,
		size = 18,
		speed = 52,
		lifetime = 1.5,
		color = SAND,
		area = Vector3.new(50, 3, 50),
		spread = 85,
		opacity = 0.45,
	})
end

-- `character` is the kaiju: if it falls or the round ends before the burst, the
-- water just drops and lets go.
function WhirlpoolVisual.Play(character: Model, center: Vector3)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local accent = form.accent
	local reduced = localPlayer:GetAttribute("ReducedEffects") == true
	local windup, seconds = combat.WhirlpoolWindupSeconds, combat.WhirlpoolSeconds
	local folder = Instance.new("Folder")
	folder.Name = "Whirlpool"
	folder.Parent = workspace

	local across = combat.WhirlpoolRadius * 2
	local disc = piece("Reach", Vector3.new(0.5, across, across), accent, Enum.Material.Neon)
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = CFrame.new(center + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	disc.Transparency = 1
	disc.Parent = folder
	TweenService:Create(disc, TweenInfo.new(windup), { Transparency = 0.84 }):Play()
	-- How far the burst will reach.
	local inner = disc:Clone()
	local hurts = combat.WhirlpoolBurstRadius * 2
	inner.Size = Vector3.new(0.6, hurts, hurts)
	inner.Parent = folder
	TweenService:Create(
		inner,
		TweenInfo.new(windup + seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Transparency = 0.55 }
	):Play()
	Sfx.Play("WhirlpoolStart", center)

	local ribbons = {} :: { Ribbon }
	local count = if reduced then 14 else 30 + 7 * level
	for index = 1, count do
		table.insert(ribbons, ribbon(folder, accent, index, count))
	end
	for index = 1, if reduced then 4 else 9 do
		table.insert(ribbons, rock(folder, index, 9))
	end

	local beams = column(folder, center, accent)

	local startedAt = os.clock()
	local dustAt, hasBurst, shown = 0, false, -1
	local function isOver(): boolean
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		return not humanoid
			or humanoid.Health <= 0
			or not character:IsDescendantOf(workspace)
			or localPlayer:GetAttribute("RoundActive") ~= true
	end
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function(dt)
		local elapsed = os.clock() - startedAt - windup
		local over = isOver()
		if over or elapsed >= seconds then
			if not hasBurst then
				hasBurst = true
				if not over then
					burst(center, accent, reduced)
					-- More spouts round the first one, the further it has come.
					for index = 1, if reduced then 0 else level * 2 do
						local heading = index / (level * 2) * math.pi * 2
						CombatVisuals.Surge(
							character,
							center
								+ Vector3.new(math.cos(heading), 0, math.sin(heading))
									* combat.WhirlpoolBurstRadius
									* 0.8,
							60 + 30 * level,
							5 + level * 1.5
						)
					end
				end
				for _, flat in { disc, inner } do
					TweenService:Create(flat, TweenInfo.new(0.2), { Transparency = 1 }):Play()
				end
				showColumn(beams, 0)
				for _, each in ribbons do
					if not each.trail then
						each.part.Transparency = 1
					end
				end
				connection:Disconnect()
				Debris:AddItem(folder, FADE_SECONDS + 0.4)
			end
			return
		end
		local strength = math.clamp(elapsed / 0.8, 0, 1)
		if strength ~= shown then
			shown = strength
			showColumn(beams, strength)
		end
		for _, each in ribbons do
			-- Quick over the ground, slow up the spout, so that it winds round it.
			local pace = if each.along < INWARD_SHARE then 0.6 + each.along else 0.55
			each.along += each.speed * dt * pace
			if each.along >= 1 then
				each.along = 0
				if each.trail then
					-- Without this it would draw a line straight across to the rim.
					each.trail:Clear()
				end
			end
			each.turn += dt * (1.6 + 6.2 * each.along) * (0.5 + 0.5 * strength)
			local at = funnel(center, each.along * (0.4 + 0.6 * strength), each.turn)
			if each.trail then
				each.part.CFrame = CFrame.new(at)
			else
				local spun = each.spin * elapsed * 3
				each.part.CFrame = CFrame.new(at) * CFrame.Angles(spun.X, spun.Y, spun.Z)
			end
		end
		if elapsed > 0 then
			drag(center, dt)
			if elapsed - dustAt > 0.22 then
				dustAt = elapsed
				DustPool.Burst(CFrame.new(center + Vector3.new(0, 2, 0)), {
					count = if reduced then 2 else 5,
					size = 13,
					speed = 14,
					lifetime = 0.9,
					color = accent:Lerp(SAND, 0.6),
					area = Vector3.new(66, 2, 66),
					spread = 40,
					opacity = 0.35,
				})
			end
		end
	end)
end

return table.freeze(WhirlpoolVisual)
