--!strict

-- What bombers drop, a submarine launches and a warship fires, from leaving it to landing.
-- The server settles where each one lands and says so; a torpedo is on its way before that,
-- and goes for the kaiju until it knows. One that the kaiju hits goes back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local DustPool = require(script.Parent.DustPool)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Sfx)
local ShoveRules = require(ReplicatedStorage.Shared.ShoveRules)
local TorpedoVisual = require(script.Parent.TorpedoVisual)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local StrikeShots = {}

-- On its way back, from where the kaiju hit it.
-- `isLast` is more than the submarine can take.
type Back = { from: Vector3, goal: () -> Vector3, age: number, isLast: boolean }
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
	torpedo: TorpedoVisual.Torpedo?,
	back: Back?,
	mark: BasePart?,
	folder: Instance,
	-- The glass it has yet to come through, if the kaiju is in a city that has any.
	dome: FloodRules.Dome?,
}

local rgb = Color3.fromRGB
local RED = rgb(255, 64, 92)
local BOLT = rgb(255, 214, 150)
-- A torpedo coasts out of its tube before its screw bites.
local COAST_SECONDS = 0.45
local COAST_SHARE = 0.05
-- It goes for the middle of the kaiju and not for its feet.
local MIDDLE = Vector3.new(0, 46, 0)
-- How long it takes to come round to where it will land.
local COME_ROUND = 0.45
local BOLT_SIZE = Vector3.new(7, 7, 64)
local GLASS = rgb(196, 236, 255)
local SURGE = rgb(214, 242, 250)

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
		torpedo = nil,
		back = nil,
		mark = nil,
		folder = folder,
		dome = domeOver(aim),
	}
	if kind == "Bombers" then
		shot.body = PropPieces.Place("Bomb", start, folder, 1.5)
	elseif kind == "Submarine" then
		shot.torpedo = TorpedoVisual.Launch(start)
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
	if shot.kind ~= "Bombers" then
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

-- How far along its way it is: pushed out slowly, then faster and faster.
local function flyTorpedo(shot: Shot, torpedo: TorpedoVisual.Torpedo, now: number, dt: number)
	local flight = shot.landsAt - shot.leavesAt
	local age = now - shot.leavesAt
	local u = if age < COAST_SECONDS
		then COAST_SHARE * math.sqrt(math.max(0, age) / COAST_SECONDS)
		else COAST_SHARE + (1 - COAST_SHARE) * math.clamp(
			(age - COAST_SECONDS) / (flight - COAST_SECONDS),
			0,
			1
		) ^ 1.4
	local start = shot.start.Position
	local goal = shot.aim + MIDDLE
	local home = (start - goal) * Vector3.new(1, 0, 1)
	local back = if home.Magnitude > 1 then home.Unit else Vector3.xAxis
	-- Out of its tube, down, and then level: it comes at the kaiju, not on top of it.
	TorpedoVisual.Follow(
		torpedo,
		between(
			start,
			start + shot.start.LookVector * 90 - Vector3.new(0, 30, 0),
			goal + back * 190 + Vector3.new(0, 26, 0),
			goal,
			u
		),
		dt
	)
end

-- Knocked away, it goes head over heels back to where it came from. True once it is there.
local function flyBack(torpedo: TorpedoVisual.Torpedo, back: Back, dt: number): boolean
	back.age += dt
	local u = math.clamp(back.age / AirstrikeRules.Bat.BackSeconds, 0, 1)
	local goal = back.goal()
	local middle = back.from:Lerp(goal, 0.45) + Vector3.new(0, 60, 0)
	local v = 1 - u
	TorpedoVisual.Follow(
		torpedo,
		back.from * (v * v) + middle * (2 * u * v) + goal * (u * u),
		dt,
		back.age * 11
	)
	return u >= 1
end

-- What a torpedo does where it goes off: a ball of fire, two rings of water, and everything
-- on the street on its way out of there.
local function boom(at: Vector3, foot: Vector3, radius: number)
	CombatVisuals.Explosion(at, radius * 1.5)
	TorpedoVisual.Blast(at, ShoveRules.Radius("Torpedo") * 0.8)
	CombatVisuals.Shockring(foot + Vector3.new(0, 3, 0), ShoveRules.Radius("Torpedo"), SURGE)
	task.delay(
		0.08,
		CombatVisuals.Shockring,
		foot + Vector3.new(0, 18, 0),
		ShoveRules.Radius("Torpedo") * 0.8,
		GLASS
	)
	Sfx.Play("Splash", at, 1.2)
	CameraShake.AddAt(at, 0.8, 900)
	DustPool.Burst(CFrame.new(foot + Vector3.new(0, 4, 0)), {
		count = 26,
		size = 22,
		speed = 92,
		lifetime = 1.5,
		color = SURGE,
		area = Vector3.new(20, 4, 20),
		spread = 60,
		opacity = 0.55,
	})
end

-- The kaiju has knocked it away. `goal` says where the submarine is, for one that goes back
-- there; whatever fell goes off in the air. True if there is nothing left of it.
function StrikeShots.Bat(shot: Shot, goal: () -> Vector3, isLast: boolean): boolean
	local torpedo, body = shot.torpedo, shot.body
	if shot.mark then
		shot.mark:Destroy()
		shot.mark = nil
	end
	if torpedo then
		local at = torpedo.position
		shot.back = { from = at, goal = goal, age = 0, isLast = isLast }
		CombatVisuals.Flash(at, BOLT, 26)
		CombatVisuals.Shockring(at, 46, BOLT)
		CombatVisuals.Sparks(at, BOLT, 40, 130)
		Sfx.Play("SmashFinish", at)
		CameraShake.AddAt(at, 0.7, 500)
		return false
	end
	if body then
		CombatVisuals.Explosion(body.Position, AirstrikeRules.Volley[shot.kind].radius * 0.8)
	end
	return true
end

-- Moves it on. `kaiju` is where that is now. True once it has landed.
function StrikeShots.Step(shot: Shot, now: number, dt: number, kaiju: Vector3): boolean
	local lands = shot.lands
	local torpedo, body = shot.torpedo, shot.body
	if shot.back and torpedo then
		return flyBack(torpedo, shot.back, dt)
	end
	if now >= shot.landsAt then
		if lands then
			local radius = AirstrikeRules.Volley[shot.kind].radius
			if shot.kind == "Warship" then
				CombatVisuals.Explosion(lands + Vector3.new(0, 8, 0), radius * 1.8)
				CombatVisuals.Shockring(lands + Vector3.new(0, 3, 0), radius * 2.4, BOLT)
				CameraShake.AddAt(lands, 0.45, 700)
			elseif torpedo then
				boom(torpedo.position, lands, radius)
			else
				CombatVisuals.Explosion(lands + Vector3.new(0, 5, 0), radius * 1.5)
			end
		end
		return true
	end
	if lands then
		-- Straight there for what falls; a torpedo comes round to it.
		shot.aim = if torpedo
			then shot.aim:Lerp(lands, math.clamp((now - shot.settledAt) / COME_ROUND, 0, 1))
			else lands
	elseif torpedo then
		shot.aim = shot.aim:Lerp(kaiju, math.min(1, dt * 6))
	end
	local u = math.clamp((now - shot.leavesAt) / (shot.landsAt - shot.leavesAt), 0, 1)
	if torpedo then
		flyTorpedo(shot, torpedo, now, dt)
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
	local at = if torpedo then torpedo.position elseif body then body.Position else nil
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
	if shot.torpedo then
		TorpedoVisual.Release(shot.torpedo)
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
