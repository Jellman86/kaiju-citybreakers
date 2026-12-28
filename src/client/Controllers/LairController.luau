--!strict

-- What makes each kaiju's lair its own. A thunderstorm turns over Storm Peak and
-- never leaves; the old quarry floor splits open when Tecton climbs out of it.
-- All of it is local, and none of it can be touched.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local IslandSky = require(script.Parent.Parent.World.IslandSky)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SkyShaft = require(script.Parent.Parent.World.SkyShaft)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local LairController = {}
LairController.__index = LairController

local PEAK = WorldPlan.Lairs.StormPeak
local QUARRY = WorldPlan.Lairs.Quarry
local RIFT = WorldPlan.Lairs.Rift
local CRATER = WorldPlan.Lairs.GreatCrater
local CLOUD_HEIGHT = 400
local CLOUD_DARK = Color3.fromRGB(50, 52, 72)
local CLOUD_TOP = Color3.fromRGB(84, 88, 110)
local CLOUD_LIT = Color3.fromRGB(196, 186, 236)
local BOLT = Color3.fromRGB(204, 160, 255)
-- Further than this nobody can tell one bolt from the next.
local STORM_RANGE = 3400
local DUST = Color3.fromRGB(184, 160, 124)
local MOON_DUST = Color3.fromRGB(206, 206, 214)
local BEAM_HEIGHT = 900

function LairController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_folder = nil :: Folder?,
		_disc = (nil :: any) :: Part,
		_flash = (nil :: any) :: Part,
		_lit = (nil :: any) :: ParticleEmitter,
		_shower = (nil :: any) :: Part,
		_rain = (nil :: any) :: ParticleEmitter,
		_gloom = (nil :: any) :: ColorCorrectionEffect,
		_slabs = nil :: Model?,
		_random = Random.new(),
		_turn = 0,
		_turnClock = 0,
		_nextStrike = 0,
		_phase = "",
		_connections = {} :: { RBXScriptConnection },
	}, LairController)
end

local function reduced(): boolean
	return Players.LocalPlayer:GetAttribute("ReducedEffects") == true
end

local function numbers(points: { { number } }): NumberSequence
	local keys = {}
	for index, point in points do
		keys[index] = NumberSequenceKeypoint.new(point[1], point[2])
	end
	return NumberSequence.new(keys)
end

local function smoke(parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Speed = NumberRange.new(0)
	emitter.LockedToPart = true
	emitter.Parent = parent
	return emitter
end

local function hidden(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	part.Parent = parent
	return part
end

-- One wide disc of cloud that turns, with an eye in the middle.
function LairController:_gatherClouds(folder: Folder)
	local disc = hidden("StormCloud", Vector3.new(960, 70, 960), folder)
	disc.CFrame = CFrame.new(PEAK.center.X, CLOUD_HEIGHT, PEAK.center.Z)
	local cloud = smoke(disc)
	cloud.Shape = Enum.ParticleEmitterShape.Cylinder
	cloud.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	cloud.ShapePartial = 1
	cloud.Color = ColorSequence.new(CLOUD_TOP, CLOUD_DARK)
	cloud.Size = NumberSequence.new(230, 280)
	cloud.Squash = NumberSequence.new(-0.5)
	cloud.Transparency = numbers({ { 0, 1 }, { 0.2, 0.36 }, { 0.8, 0.36 }, { 1, 1 } })
	cloud.Lifetime = NumberRange.new(14, 20)
	cloud.RotSpeed = NumberRange.new(-5, 5)
	cloud.Rate = if reduced() then 3 else 7
	cloud:Emit(60)
	self._disc = disc

	-- Paler cloud piled on top, where the sun still reaches it.
	local crown = hidden("StormCrown", Vector3.new(700, 40, 700), folder)
	crown.CFrame = CFrame.new(PEAK.center.X, CLOUD_HEIGHT + 120, PEAK.center.Z)
	local pale = cloud:Clone()
	pale.Color = ColorSequence.new(Color3.fromRGB(116, 118, 146), CLOUD_TOP)
	pale.Rate = if reduced() then 1 else 3
	pale.Parent = crown
	pale:Emit(24)

	local flash = hidden("StormFlash", Vector3.new(120, 20, 120), folder)
	local lit = smoke(flash)
	lit.Enabled = false
	lit.LightEmission = 0.8
	lit.Color = ColorSequence.new(CLOUD_LIT)
	lit.Size = NumberSequence.new(150, 220)
	lit.Transparency = numbers({ { 0, 0.35 }, { 0.3, 0.7 }, { 1, 1 } })
	lit.Lifetime = NumberRange.new(0.3, 0.6)
	self._flash = flash
	self._lit = lit

	-- It only rains on whoever is standing under it.
	local shower = hidden("StormRain", Vector3.new(150, 1, 150), folder)
	local rain = Instance.new("ParticleEmitter")
	rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	rain.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Speed = NumberRange.new(130, 160)
	rain.SpreadAngle = Vector2.new(3, 3)
	rain.Lifetime = NumberRange.new(0.8)
	rain.Rate = 260
	rain.Size = NumberSequence.new(1.3)
	rain.Squash = NumberSequence.new(4)
	rain.Color = ColorSequence.new(Color3.fromRGB(176, 190, 220))
	rain.Transparency = NumberSequence.new(0.55)
	rain.LightInfluence = 0.4
	rain.Enabled = false
	rain.Parent = shower
	self._shower = shower
	self._rain = rain

	local gloom = Instance.new("ColorCorrectionEffect")
	gloom.Name = "StormGloom"
	gloom.Enabled = false
	gloom.Parent = Lighting
	self._gloom = gloom
end

-- How far under the storm a place is: 0 outside, 1 on the crater floor.
local function shelter(position: Vector3): number
	local reach = WorldPlan.LairReach(PEAK, position.X, position.Z)
	local under = math.clamp((PEAK.outerRadius - reach) / 320, 0, 1)
	return under * math.clamp((CLOUD_HEIGHT - position.Y) / 60, 0, 1)
end

function LairController:_weather(eye: Vector3, dt: number)
	self._turn += dt * 0.025
	self._disc.CFrame = CFrame.new(PEAK.center.X, CLOUD_HEIGHT, PEAK.center.Z)
		* CFrame.Angles(0, self._turn, 0)
	local under = shelter(eye)
	self._rain.Enabled = under > 0.35 and not reduced()
	if self._rain.Enabled then
		self._shower.CFrame = CFrame.new(eye + Vector3.new(0, 70, 0))
	end
	local gloom = self._gloom
	-- At night it is dark enough in there without the storm's help, so it is lit instead.
	local isNight = IslandSky.IsNight()
	gloom.Enabled = under > 0
	gloom.Brightness = (if isNight then 0.09 else -0.05) * under
	gloom.Saturation = (if isNight then -0.1 else -0.22) * under
	gloom.TintColor = Color3.new(1, 1, 1):Lerp(
		if isNight then Color3.fromRGB(214, 220, 255) else Color3.fromRGB(178, 186, 226),
		under
	)
end

-- One bolt, and the cloud it came from lights up.
function LairController:_strike(target: Vector3?, thickness: number?)
	local ground: Vector3
	if target then
		ground = target
	else
		local angle = self._random:NextNumber(0, math.pi * 2)
		local radius = self._random:NextNumber(PEAK.floorRadius * 0.5, PEAK.rimRadius + 40)
		local x = PEAK.center.X + math.cos(angle) * radius
		local z = PEAK.center.Z + math.sin(angle) * radius
		ground = Vector3.new(x, WorldPlan.BaseHeight(x, z), z)
	end
	local cloud = Vector3.new(ground.X, CLOUD_HEIGHT, ground.Z)
		+ Vector3.new(self._random:NextNumber(-70, 70), 0, self._random:NextNumber(-70, 70))
	self._flash.CFrame = CFrame.new(cloud)
	self._lit:Emit(if reduced() then 2 else 5)
	CombatVisuals.Lightning(cloud, ground, BOLT, thickness or 5)
end

-- Brontide does not walk on: the storm sets it down.
function LairController:_stormArrival(root: BasePart)
	for index = 0, 4 do
		task.delay(index * 0.28, function()
			local angle = index / 5 * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				* (if index == 4 then 0 else 52)
			local at = root.Position + out
			at = Vector3.new(at.X, WorldPlan.BaseHeight(at.X, at.Z), at.Z)
			self:_strike(at, if index == 4 then 10 else 6)
			CameraShake.AddAt(at, 0.45, 400)
			if index == 4 then
				CombatVisuals.Shockring(at + Vector3.new(0, 2, 0), 90, BOLT)
			end
		end)
	end
end

-- Slabs of the quarry floor, tipped up and pushed aside round the hole.
function LairController:_quarryArrival(root: BasePart)
	local center = Vector3.new(root.Position.X, 0, root.Position.Z)
	local floor = WorldPlan.BaseHeight(center.X, center.Z)
	center += Vector3.new(0, floor, 0)
	local model = Instance.new("Model")
	model.Name = "BrokenFloor"
	model.Parent = self._folder
	self._slabs = model
	local count = 9
	for index = 1, count do
		local angle = index / count * math.pi * 2 + self._random:NextNumber(-0.12, 0.12)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = center + out * self._random:NextNumber(42, 50)
		local scale = self._random:NextNumber(0.7, 1.15)
		local up = CFrame.lookAt(at, at + out)
			* CFrame.Angles(math.rad(-self._random:NextNumber(34, 56)), 0, 0)
		local slab = PropPieces.Place("BrokenSlab", up * CFrame.new(0, -30, 0), model, scale)
		local shown = slab.CFrame + up.UpVector * 26
		task.delay(self._random:NextNumber(0, 0.25), function()
			TweenService:Create(
				slab,
				TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ CFrame = shown }
			):Play()
			DustPool.Burst(CFrame.new(at), {
				count = if reduced() then 5 else 12,
				size = 22,
				speed = 46,
				lifetime = 2.2,
				color = DUST,
				area = Vector3.new(14, 2, 14),
				spread = 60,
				opacity = 0.8,
			})
		end)
	end
	CameraShake.AddAt(center, 1, 700)
	CombatVisuals.Shockring(center + Vector3.new(0, 2, 0), 120, KaijuRoster.Get("tecton").accent)
	CombatVisuals.Explosion(center + Vector3.new(0, 4, 0), 26)
end

-- Water comes up out of the rift in five jets, one after another from its left side round
-- behind it to its right. Nothing comes up in front: the opening shot looks into its face,
-- and one white column over all of it hid the head until the shot was nearly over.
function LairController:_riftArrival(root: BasePart)
	local center = Vector3.new(
		root.Position.X,
		WorldPlan.BaseHeight(root.Position.X, root.Position.Z),
		root.Position.Z
	)
	local accent = KaijuRoster.Get("maelgrim").accent
	local count = if reduced() then 7 else 20
	for index = 0, 4 do
		task.delay(index * 0.22, function()
			local out = root.CFrame:VectorToWorldSpace(
				CFrame.Angles(0, math.rad(60 + index * 60), 0).LookVector
			)
			local at = center + Vector3.new(out.X, 0, out.Z).Unit * 62
			DustPool.Burst(CFrame.new(at + Vector3.new(0, 4, 0)), {
				count = count,
				size = 17,
				speed = 120,
				lifetime = 1.7,
				color = accent:Lerp(Color3.new(1, 1, 1), 0.45),
				area = Vector3.new(16, 4, 16),
				spread = 9,
				opacity = 0.5,
				acceleration = Vector3.new(0, -30, 0),
			})
			CombatVisuals.Shockring(
				center + Vector3.new(0, 3 + index * 6, 0),
				70 + index * 26,
				accent
			)
			CameraShake.AddAt(center, 0.4, 600)
		end)
	end
end

-- A shaft of light comes down out of the black, every loose stone on the crater floor
-- lifts, and Perigon is standing there when they drop.
function LairController:_craterArrival(root: BasePart)
	local foot = Vector3.new(
		root.Position.X,
		WorldPlan.BaseHeight(root.Position.X, root.Position.Z),
		root.Position.Z
	)
	local accent = KaijuRoster.Get("perigon").accent
	local calm = reduced()
	local model = Instance.new("Model")
	model.Name = "CraterArrival"
	model.Parent = self._folder
	self._slabs = model
	local shaft = SkyShaft.new("Shaft", model, accent, BEAM_HEIGHT, 210, 330)
	local core = SkyShaft.new("Core", model, Color3.new(1, 1, 1), BEAM_HEIGHT, 84, 150)
	shaft.Place(foot)
	core.Place(foot)
	local light = Instance.new("NumberValue")
	light.Parent = model
	light.Changed:Connect(function(strength: number)
		shaft.Show(strength * 0.55)
		core.Show(strength * 0.7)
	end)
	local stones = {} :: { { part: BasePart, from: CFrame, height: number } }
	local count = if calm then 6 else 16
	for index = 1, count do
		local angle = index * 2.399
		local out = 34 + 66 * index / count
		local x, z = foot.X + math.cos(angle) * out, foot.Z + math.sin(angle) * out
		local frame = CFrame.new(x, WorldPlan.BaseHeight(x, z) - 1, z)
			* CFrame.Angles(0, angle * 3, 0)
		local stone = PropPieces.Place(
			if index % 3 == 0 then "MoonSlab" else "MoonBoulder",
			frame,
			model,
			self._random:NextNumber(0.14, 0.34)
		)
		stone.CanCollide = false
		stone.CanQuery = false
		table.insert(stones, {
			part = stone,
			from = frame,
			height = self._random:NextNumber(16, 46),
		})
	end
	local rise = TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local drop = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(light, TweenInfo.new(0.25), { Value = 1 }):Play()
	for _, stone in stones do
		local up = (stone.from + Vector3.new(0, stone.height, 0))
			* CFrame.Angles(self._random:NextNumber(-1, 1), 0.8, self._random:NextNumber(-1, 1))
		TweenService:Create(stone.part, rise, { CFrame = up }):Play()
	end
	Sfx.Play("LiftUp", foot)
	CameraShake.AddAt(foot, 0.5, 600)
	task.delay(1.6, function()
		if not model.Parent then
			return
		end
		for _, stone in stones do
			TweenService:Create(stone.part, drop, { CFrame = stone.from }):Play()
		end
		TweenService:Create(light, TweenInfo.new(0.6), { Value = 0 }):Play()
		task.wait(drop.Time)
		Sfx.Play("LiftDrop", foot)
		CameraShake.AddAt(foot, 0.9, 800)
		CombatVisuals.Shockring(foot + Vector3.new(0, 3, 0), 130, accent)
		DustPool.Burst(CFrame.new(foot + Vector3.new(0, 2, 0)), {
			count = if calm then 14 else 44,
			size = 26,
			speed = 70,
			lifetime = 3.4,
			color = MOON_DUST,
			area = Vector3.new(110, 2, 110),
			spread = 80,
			opacity = 0.6,
		})
	end)
end

function LairController:_arrive()
	-- The kaiju is moved into its lair just before the round is announced, but its
	-- body can take a moment to reach this client.
	local deadline = os.clock() + 6
	while os.clock() < deadline and self._phase == "Active" do
		local character = KaijuLocator.Character()
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if character and root and root:IsA("BasePart") then
			local lair = WorldPlan.LairAt(root.Position)
			if lair == PEAK then
				self:_stormArrival(root)
				return
			elseif lair == QUARRY then
				self:_quarryArrival(root)
				return
			elseif lair == RIFT then
				self:_riftArrival(root)
				return
			elseif lair == CRATER then
				self:_craterArrival(root)
				return
			end
		end
		task.wait(0.2)
	end
end

function LairController:_onRound(snapshot: any)
	if snapshot.phase == self._phase then
		return
	end
	local previous = self._phase
	self._phase = snapshot.phase
	if snapshot.phase == "Countdown" and self._slabs then
		self._slabs:Destroy()
		self._slabs = nil
	end
	-- Somebody who joins half way through has missed it.
	if snapshot.phase == "Active" and previous ~= "" then
		task.spawn(function()
			self:_arrive()
		end)
	end
end

function LairController:_isStormKaiju(): boolean
	local character = KaijuLocator.Character()
	return character ~= nil and KaijuRoster.Of(character).lair == PEAK.id
end

function LairController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalLairs"
	folder.Parent = workspace
	self._folder = folder
	self:_gatherClouds(folder)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local eye = camera.CFrame.Position
			if (eye - PEAK.center).Magnitude > STORM_RANGE then
				self._gloom.Enabled = false
				return
			end
			self._turnClock += dt
			if self._turnClock > 0.05 then
				self:_weather(eye, self._turnClock)
				self._turnClock = 0
			end
			local now = os.clock()
			if now >= self._nextStrike then
				-- The storm is worse while its own kaiju is out.
				local angry = self._phase == "Active" and self:_isStormKaiju()
				local wait = if angry
					then self._random:NextNumber(1.2, 3.5)
					else self._random:NextNumber(3.5, 8)
				self._nextStrike = now + (if reduced() then wait * 2.5 else wait)
				self:_strike()
			end
		end)
	)
	self._roundController:OnChanged(function(snapshot)
		self:_onRound(snapshot)
	end)
end

function LairController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	if self._gloom then
		self._gloom:Destroy()
	end
end

return LairController
