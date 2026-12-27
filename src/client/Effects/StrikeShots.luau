--!strict

-- What bombers drop, a submarine launches and a warship fires, from leaving it to landing.
-- The server settles where each one lands and says so; a missile is on its way before
-- that, and goes for the kaiju until it knows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local MissileVisual = require(script.Parent.MissileVisual)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local StrikeShots = {}

export type Shot = {
	kind: AirstrikeRules.Kind,
	start: CFrame,
	-- Server times.
	leavesAt: number,
	landsAt: number,
	-- Where it is going, and whether that is settled.
	aim: Vector3,
	lands: Vector3?,
	settledAt: number,
	body: BasePart?,
	missile: MissileVisual.Missile?,
	mark: BasePart?,
	folder: Instance,
	-- The glass it has yet to come through, if the kaiju is in a city that has any.
	dome: FloodRules.Dome?,
}

local rgb = Color3.fromRGB
local RED = rgb(255, 64, 92)
local TEAM = rgb(220, 154, 34)
local BOLT = rgb(255, 214, 150)
local MISSILE_SIZE = 2.4
-- A missile coasts out of its hatch before its motor lights.
local COAST_SECONDS = 0.5
local COAST_SHARE = 0.035
-- How high it climbs over the submarine, and from how high it dives.
local CLIMB, DIVE = 170, 230
-- How long a missile takes to come round to where it will land.
local COME_ROUND = 0.45
local BOLT_SIZE = Vector3.new(7, 7, 64)
local GLASS = rgb(196, 236, 255)

local function scenery(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	return part
end

-- A bolt of white-hot metal with a streak behind it.
local function bolt(folder: Instance, start: CFrame): BasePart
	local part = scenery("OrbitBolt", BOLT_SIZE, BOLT)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	local light = Instance.new("PointLight")
	light.Color = BOLT
	light.Range = 60
	light.Brightness = 4
	light.Shadows = false
	light.Parent = part
	for _, turn in { 0, math.pi / 2 } do
		local side = CFrame.Angles(0, 0, turn)
		local left, right = Instance.new("Attachment"), Instance.new("Attachment")
		left.Position = side * Vector3.new(-3.4, 0, 20)
		right.Position = side * Vector3.new(3.4, 0, 20)
		left.Parent = part
		right.Parent = part
		local streak = Instance.new("Trail")
		streak.Attachment0 = left
		streak.Attachment1 = right
		streak.FaceCamera = turn == 0
		streak.Lifetime = 0.5
		streak.LightEmission = 1
		streak.LightInfluence = 0
		streak.Color = ColorSequence.new(BOLT, rgb(255, 120, 60))
		streak.Transparency = NumberSequence.new(0.1, 1)
		streak.WidthScale = NumberSequence.new(1, 0.2)
		streak.Parent = part
	end
	part.CFrame = start
	part.Parent = folder
	return part
end

local function domeOver(aim: Vector3): FloodRules.Dome?
	local region = WorldPlan.RegionAt(aim.X).id
	if region == WorldPlan.Island.id then
		return nil
	end
	for _, city in WorldPlan.CitiesOf(region) do
		local dome = WorldPlan.DomeOf(city)
		if FloodRules.IsInside(dome, aim) then
			return dome
		end
	end
	return nil
end

function StrikeShots.New(
	kind: AirstrikeRules.Kind,
	folder: Instance,
	start: CFrame,
	leavesAt: number,
	aim: Vector3
): Shot
	local shot: Shot = {
		kind = kind,
		start = start,
		leavesAt = leavesAt,
		landsAt = leavesAt + AirstrikeRules.Volley[kind].flight,
		aim = aim,
		lands = nil,
		settledAt = 0,
		body = nil,
		missile = nil,
		mark = nil,
		folder = folder,
		dome = domeOver(aim),
	}
	if kind == "Bombers" then
		shot.body = PropPieces.Place("Bomb", start, folder, 1.5)
	elseif kind == "Submarine" then
		shot.missile =
			MissileVisual.Launch(start.Position, start.LookVector * 30, TEAM, true, MISSILE_SIZE)
	else
		shot.body = bolt(folder, start)
	end
	return shot
end

-- Where it will land is known now: it is marked on the ground.
function StrikeShots.Settle(shot: Shot, lands: Vector3, now: number)
	shot.lands = lands
	shot.settledAt = now
	local radius = AirstrikeRules.Volley[shot.kind].radius
	if shot.kind == "Warship" then
		CombatVisuals.DangerRing(
			lands + Vector3.new(0, 3, 0),
			radius,
			math.max(0.1, shot.landsAt - now)
		)
		return
	end
	local mark = scenery("BombMark", Vector3.new(0.4, radius * 2, radius * 2), RED)
	mark.Shape = Enum.PartType.Cylinder
	mark.Transparency = 0.8
	mark.CFrame = CFrame.new(lands + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	mark.Parent = shot.folder
	shot.mark = mark
end

local function between(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: number): Vector3
	local v = 1 - u
	return a * (v * v * v) + b * (3 * v * v * u) + c * (3 * v * u * u) + d * (u * u * u)
end

local function flyBomb(shot: Shot, body: BasePart, u: number)
	-- It keeps the speed of the plane along the ground and falls faster and faster.
	local start = shot.start.Position
	local across = shot.aim - start
	local position = start + Vector3.new(across.X * u, across.Y * u * u, across.Z * u)
	local along = Vector3.new(across.X, across.Y * 2 * u - 1, across.Z)
	body:PivotTo(CFrame.lookAlong(position, along))
	body.LocalTransparencyModifier = if u <= 0 then 1 else 0
end

local function flyMissile(shot: Shot, missile: MissileVisual.Missile, now: number, dt: number)
	local flight = shot.landsAt - shot.leavesAt
	local age = now - shot.leavesAt
	local lit = age >= COAST_SECONDS
	-- Pushed out slowly, then faster and faster.
	local u = if lit
		then COAST_SHARE + (1 - COAST_SHARE) * math.clamp(
			(age - COAST_SECONDS) / (flight - COAST_SECONDS),
			0,
			1
		) ^ 1.5
		else COAST_SHARE * math.sqrt(math.max(0, age) / COAST_SECONDS)
	local start = shot.start.Position
	local home = (start - shot.aim) * Vector3.new(1, 0, 1)
	local back = if home.Magnitude > 1 then home.Unit else Vector3.xAxis
	local top = math.max(start.Y, shot.aim.Y)
	local position = between(
		start,
		Vector3.new(start.X, top + CLIMB, start.Z) - back * 60,
		Vector3.new(shot.aim.X, top + DIVE, shot.aim.Z) + back * 40,
		shot.aim,
		u
	)
	MissileVisual.Follow(missile, position, lit, dt)
end

-- Moves it on. `kaiju` is where that is now. True once it has landed.
function StrikeShots.Step(shot: Shot, now: number, dt: number, kaiju: Vector3): boolean
	local lands = shot.lands
	if now >= shot.landsAt then
		if lands then
			local radius = AirstrikeRules.Volley[shot.kind].radius
			if shot.kind == "Warship" then
				CombatVisuals.Explosion(lands + Vector3.new(0, 8, 0), radius * 1.8)
				CombatVisuals.Shockring(lands + Vector3.new(0, 3, 0), radius * 2.4, BOLT)
				CameraShake.AddAt(lands, 0.45, 700)
			else
				CombatVisuals.Explosion(lands + Vector3.new(0, 5, 0), radius * 1.5)
			end
		end
		return true
	end
	if lands then
		-- Straight there for what falls; a missile comes round to it.
		shot.aim = if shot.missile
			then shot.aim:Lerp(lands, math.clamp((now - shot.settledAt) / COME_ROUND, 0, 1))
			else lands
	elseif shot.missile then
		shot.aim = shot.aim:Lerp(kaiju, math.min(1, dt * 6))
	end
	local u = math.clamp((now - shot.leavesAt) / (shot.landsAt - shot.leavesAt), 0, 1)
	local missile, body = shot.missile, shot.body
	if missile then
		flyMissile(shot, missile, now, dt)
	elseif body and shot.kind == "Bombers" then
		flyBomb(shot, body, u)
	elseif body then
		local start = shot.start.Position
		local way = shot.aim - start
		if way.Magnitude > 1 then
			body.CFrame = CFrame.lookAlong(start + way * u, way)
		end
	end
	local dome = shot.dome
	local at = if missile then missile.position elseif body then body.Position else nil
	if dome and at and FloodRules.IsInside(dome, at) then
		shot.dome = nil
		CombatVisuals.Sparks(at, GLASS, 30, 90)
	end
	local mark = shot.mark
	if mark then
		local volley = AirstrikeRules.Volley[shot.kind]
		local close = math.clamp(1 - (shot.landsAt - now) / volley.warning, 0, 1)
		mark.Transparency = 0.86 - 0.34 * close
	end
	return false
end

function StrikeShots.Remove(shot: Shot)
	if shot.body then
		shot.body:Destroy()
	end
	if shot.missile then
		MissileVisual.Release(shot.missile)
	end
	if shot.mark then
		shot.mark:Destroy()
	end
end

-- One whistle for each row of bombs, over as the row lands.
local WHISTLE_SECONDS = 1.4
function StrikeShots.Whistle(shot: Shot, lands: Vector3)
	local wait = shot.landsAt - WHISTLE_SECONDS - workspace:GetServerTimeNow()
	task.delay(math.max(0, wait), Sfx.Play, "BombFall", lands)
end

return table.freeze(StrikeShots)
