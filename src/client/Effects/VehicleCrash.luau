--!strict

-- The end of a vehicle. Whatever was flying drops out of the sky spinning, trailing
-- fire, and blows up where it hits; whatever was on wheels or tracks is thrown over
-- by the blast and burns where it lands. The server leaves the model in the world
-- for a while and takes no more interest in it, so all of this is only drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.CombatVisuals)
local EngineRules = require(ReplicatedStorage.Shared.EngineRules)
local Sfx = require(script.Parent.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STEEL = Color3.fromRGB(88, 92, 98)

local GRAVITY = 74
-- Water holds a sinking submarine up.
local DEEP_GRAVITY = 26
local BLAST_GRAVITY = 110
-- Anything steeper than this it slides down instead of coming to rest on it, how near its
-- middle gets, and how much of its way sideways is left after that.
local STEEP, WALL_ROOM, AFTER_WALL = 0.5, 7, 0.3
local SINK_SECONDS = 0.8

type Chunk = {
	parts: { BasePart },
	offsets: { CFrame },
	frame: CFrame,
	velocity: Vector3,
	-- Radians a second about its own axes.
	spin: Vector3,
	-- How far its middle is from the ground once it lies there.
	clearance: number,
	landed: boolean,
	-- Has run into a wall on its way down.
	hasStruck: boolean,
	onLand: ((Vector3) -> ())?,
}

local VehicleCrash = {}

local function burn(parent: BasePart, size: number)
	local spot = Instance.new("Attachment")
	spot.Name = "CrashFire"
	spot.Parent = parent
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = FIRE
	fire.LightEmission = 0.9
	fire.LightInfluence = 0
	fire.Brightness = 2
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 90, 30))
	fire.Size = NumberSequence.new(size, size * 0.3)
	fire.Transparency = NumberSequence.new(0.1, 1)
	fire.Lifetime = NumberRange.new(0.35, 0.6)
	fire.Speed = NumberRange.new(5, 9)
	fire.SpreadAngle = Vector2.new(35, 35)
	fire.Rotation = NumberRange.new(0, 360)
	fire.Rate = 42
	fire.Parent = spot
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(46, 44, 46))
	smoke.Size = NumberSequence.new(size * 0.8, size * 2.6)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1.6, 2.4)
	smoke.Speed = NumberRange.new(4, 8)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Acceleration = Vector3.new(1, 5, 0)
	smoke.Rate = 22
	smoke.Parent = spot
end

local function hasEmitters(model: Model): boolean
	return model:FindFirstChild("CrashFire", true) ~= nil
end

local function quench(model: Model)
	for _, instance in model:GetDescendants() do
		if
			instance:IsA("ParticleEmitter")
			and instance.Parent
			and instance.Parent.Name == "CrashFire"
		then
			instance.Enabled = false
		end
	end
end

local function chunkOf(parts: { BasePart }, frame: CFrame, clearance: number): Chunk
	local offsets = {}
	for index, part in parts do
		offsets[index] = frame:ToObjectSpace(part.CFrame)
	end
	return {
		parts = parts,
		offsets = offsets,
		frame = frame,
		velocity = Vector3.zero,
		spin = Vector3.zero,
		clearance = clearance,
		landed = false,
		hasStruck = false,
		onLand = nil,
	}
end

-- `velocity` is how it was moving when it was hit.
function VehicleCrash.Begin(model: Model, velocity: Vector3, flies: boolean)
	local root = model.PrimaryPart
	if not root or hasEmitters(model) then
		return
	end
	local random = Random.new()
	local hull, loose = {} :: { BasePart }, {} :: { { BasePart } }
	local gun = {} :: { BasePart }
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			-- Whoever flew it looked down through the blades.
			part.LocalTransparencyModifier = 0
			if part.Name == "Turret" or part.Name == VehicleContract.Authoring.BarrelName then
				table.insert(gun, part)
			elseif part.Name == "Rotor" and flies then
				table.insert(loose, { part })
			else
				table.insert(hull, part)
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.IgnoreWater = true

	local start = root.CFrame
	-- 1 is a tank; the blast should look as big as the thing that made it.
	local size = model:GetExtentsSize()
	local scale = math.clamp(math.max(size.X, size.Z) / 24, 0.7, 1.7)
	local body = chunkOf(hull, start, 2.6 * scale)
	local chunks = { body }
	local isDeep = WorldPlan.IsDeep(start.X)
	local gravity = (if not flies then BLAST_GRAVITY elseif isDeep then DEEP_GRAVITY else GRAVITY)
		* MoonRules.PullAt(start.Position)

	local function blowUp(at: Vector3)
		CombatVisuals.Explosion(at, 24 * scale)
		CombatVisuals.Scrap(at, 10, 60, 2.6, STEEL)
		task.delay(0.24, function()
			CombatVisuals.Explosion(at + Vector3.new(4, 4, -3), 15 * scale)
		end)
	end

	if flies then
		-- Hit in the air: a burst, then down it goes, nose first and spinning.
		CombatVisuals.Explosion(start.Position, 11 * scale)
		body.velocity = velocity * Vector3.new(0.8, 0.3, 0.8) + Vector3.new(0, 10, 0)
		body.spin = Vector3.new(-0.35, if random:NextNumber() < 0.5 then -4.6 else 4.6, 0.5)
		-- The blades stay on until it hits, and then go their own way.
		for _, parts in loose do
			table.move(parts, 1, #parts, #body.parts + 1, body.parts)
			for _, part in parts do
				table.insert(body.offsets, start:ToObjectSpace(part.CFrame))
			end
		end
		body.onLand = function(at)
			blowUp(at)
			for _, parts in loose do
				for _, part in parts do
					local index = table.find(body.parts, part)
					if index then
						table.remove(body.parts, index)
						table.remove(body.offsets, index)
					end
				end
				local blades = chunkOf(parts, parts[1].CFrame, 1)
				local heading = random:NextNumber(0, math.pi * 2)
				blades.velocity = Vector3.new(math.cos(heading) * 46, 52, math.sin(heading) * 46)
				blades.spin = Vector3.new(1.4, 15, 0.8)
				table.insert(chunks, blades)
			end
		end
	else
		blowUp(start.Position)
		body.velocity = velocity * 0.5 + Vector3.new(0, 34, 0)
		body.spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1.5, 1.5), 2.6)
		body.onLand = function(at)
			CombatVisuals.Explosion(at, 10 * scale)
		end
		if #gun > 0 then
			-- The turret goes up like a bottle top.
			local top = chunkOf(gun, gun[1].CFrame, 1.4 * scale)
			local heading = random:NextNumber(0, math.pi * 2)
			top.velocity = Vector3.new(math.cos(heading) * 22, 74, math.sin(heading) * 22)
			top.spin = Vector3.new(4.2, 1.5, 3.4)
			table.insert(chunks, top)
		end
	end
	burn(root, 5 * scale)
	local name = EngineRules.SoundOf({
		archetype = VehicleContract.Archetype.Helicopter,
		unit = nil,
		map = if WorldPlan.IsDeep(start.X)
			then "deep"
			elseif WorldPlan.IsMoon(start.X) then "moon"
			else "",
	})
	local falling = if flies then Sfx.Loop(name, start.Position) else nil

	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(frameTime)
		local dt = math.min(frameTime, 1 / 15)
		elapsed += dt
		if not model:IsDescendantOf(Workspace) then
			connection:Disconnect()
			if falling then
				falling:Stop()
			end
			return
		end
		local parts, frames = {} :: { BasePart }, {} :: { CFrame }
		-- It is taken away soon, so let it sink out of sight rather than vanish.
		local sunk = math.max(0, elapsed - (VehicleContract.WreckSeconds - SINK_SECONDS - 0.4))
		if sunk > 0 then
			quench(model)
		end
		for _, chunk in table.clone(chunks) do
			if not chunk.landed then
				chunk.velocity -= Vector3.new(0, gravity * dt, 0)
				local from = chunk.frame.Position
				-- Off the side of a house, and on down: it does not stick to it.
				local flat = chunk.velocity * Vector3.new(1, 0, 1)
				if flat.Magnitude > 1 then
					local way = flat.Unit
					local wall = Workspace:Raycast(
						from - way * WALL_ROOM,
						way * (WALL_ROOM * (1 + scale) + flat.Magnitude * dt),
						params
					)
					if wall and math.abs(wall.Normal.Y) < STEEP then
						local out = (wall.Normal * Vector3.new(1, 0, 1)).Unit
						local back = math.max(0, -flat:Dot(out))
						flat = (flat + out * back * 1.4) * AFTER_WALL
						chunk.velocity = Vector3.new(flat.X, math.min(chunk.velocity.Y, 0), flat.Z)
						if not chunk.hasStruck and chunk == body then
							CombatVisuals.Explosion(wall.Position, 13 * scale)
							CombatVisuals.Scrap(wall.Position, 6, 40, 2.2, STEEL)
						end
						chunk.hasStruck = true
					end
				end
				local step = chunk.velocity * dt
				local below = Workspace:Raycast(
					from + Vector3.new(0, 2, 0),
					Vector3.new(step.X, step.Y - chunk.clearance - 2, step.Z),
					params
				)
				local turned =
					CFrame.Angles(chunk.spin.X * dt, chunk.spin.Y * dt, chunk.spin.Z * dt)
				chunk.frame = (chunk.frame * turned).Rotation + from + step
				if below and below.Normal.Y < STEEP then
					below = nil
				end
				-- Far off there may be no ground to hit yet.
				local floor = WorldPlan.BaseHeight(from.X, from.Z)
				-- From as high as a plane may go on The Moon it never gets there, so it goes up
				-- in the air at the end.
				local isLate = sunk > 0
				if isLate or (chunk.velocity.Y < 0 and (below or from.Y < floor)) then
					chunk.landed = true
					local at = if below
						then below.Position
						elseif isLate and from.Y > floor then from
						else Vector3.new(from.X, floor, from.Z)
					chunk.frame = chunk.frame.Rotation + at + Vector3.new(0, chunk.clearance, 0)
					if chunk == body and falling then
						falling:Stop()
						falling = nil
					end
					if chunk.onLand then
						chunk.onLand(at)
					end
				end
			end
			for index, part in chunk.parts do
				table.insert(parts, part)
				table.insert(
					frames,
					(chunk.frame - Vector3.new(0, sunk * 9 * scale, 0)) * chunk.offsets[index]
				)
			end
		end
		if falling then
			falling:MoveTo(body.frame.Position)
			falling:SetPitch(1.35 + 0.25 * math.sin(elapsed * 20))
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return VehicleCrash
