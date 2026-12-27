--!strict

-- Where to draw a real vehicle while a kaiju has hold of it: up off the street and into
-- the fist that this screen shows, along the curve of a throw, and back down if it is
-- let go of. The server only moves it now and then, and to where it thinks the hand is.
-- VehicleMotionController asks for every frame; nothing here runs by itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.CameraShake)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local Fist = require(script.Parent.Fist)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Sfx = require(script.Parent.Sfx)

local GrabVisual = {}

local ATTRIBUTE = GrabRules.Attribute
-- Out of the hand and on to the curve it flies along.
local RELEASE_SECONDS = 0.12
-- From the hand to wherever it was put down.
local DOWN_SECONDS = 0.55
-- The wreck starts a little short of what it hit, or it would be inside it.
local SHORT_SECONDS = 0.07
-- And falls back from there.
local BOUNCE = 26

type Phase = "Held" | "Flown" | "Down"
type Ride = {
	phase: Phase,
	startedAt: number,
	-- Where it was drawn as this began, and where it was last.
	from: CFrame,
	last: CFrame,
	kaiju: Model?,
	-- Its height, and its middle above the point it is moved by.
	tall: number,
	middle: number,
	velocity: Vector3,
	trailAt: number,
}

local rides = setmetatable({} :: { [Model]: Ride }, { __mode = "k" }) :: any

-- Whose fist something is in, or nil when it is free.
function GrabVisual.HolderOf(model: Instance): Model?
	local userId = model:GetAttribute(ATTRIBUTE.HeldBy)
	if type(userId) ~= "number" then
		return nil
	elseif userId == KaijuLocator.AiUserId then
		return (KaijuLocator.Ai())
	end
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.Character else nil
end

local function rootOf(character: Model?): BasePart?
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- Up from where it was to on top of the fist, and there it sways. The hand gets to it
-- first, then brings it up.
function GrabVisual.InHand(
	kaiju: Model,
	from: CFrame,
	elapsed: number,
	tall: number,
	loose: number
): CFrame?
	local root = rootOf(kaiju)
	if not root then
		return nil
	end
	local alpha = math.clamp((elapsed / CarryRules.LiftSeconds - 0.35) / 0.65, 0, 1)
	alpha = alpha * alpha * (3 - 2 * alpha)
	local sway = CFrame.Angles(math.sin(elapsed * 2.6) * loose, 0, math.cos(elapsed * 2.1) * loose)
	-- Out and round the body instead of through it.
	local swing = Vector3.new(0, math.sin(alpha * math.pi) * 6, 0)
	return from:Lerp(Fist.Rest(kaiju, root, tall) * sway, alpha) + swing
end

local function begin(model: Model, phase: Phase, from: CFrame, now: number): Ride
	local before: Ride? = rides[model]
	local tall, middle = 0, 0
	if before then
		tall, middle = before.tall, before.middle
	else
		local frame, size = model:GetBoundingBox()
		tall = size.Y
		middle = model:GetPivot():PointToObjectSpace(frame.Position).Y
	end
	local ride: Ride = {
		phase = phase,
		startedAt = now,
		from = from,
		last = from,
		kaiju = GrabVisual.HolderOf(model) or (if before then before.kaiju else nil),
		tall = tall,
		middle = middle,
		velocity = Vector3.zero,
		trailAt = 0,
	}
	rides[model] = ride
	return ride
end

local function alongThrow(model: Model, ride: Ride, now: number): CFrame
	local from = model:GetAttribute(ATTRIBUTE.FlownFrom)
	local velocity = model:GetAttribute(ATTRIBUTE.FlownVelocity)
	local seconds = model:GetAttribute(ATTRIBUTE.FlownSeconds)
	local at = model:GetAttribute(ATTRIBUTE.FlownAt)
	if
		typeof(from) ~= "Vector3"
		or typeof(velocity) ~= "Vector3"
		or type(seconds) ~= "number"
		or type(at) ~= "number"
	then
		return ride.last
	end
	ride.velocity = velocity
	-- By the server's clock, so that it comes down when the bang does.
	local elapsed =
		math.clamp(Workspace:GetServerTimeNow() - at, 0, math.max(0, seconds - SHORT_SECONDS))
	local place = GrabRules.Along(from, velocity, Config.Combat.BoulderGravity, elapsed)
	local shown = now - ride.startedAt
	place = ride.from.Position:Lerp(place, math.clamp(shown / RELEASE_SECONDS, 0, 1))
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local axis = if flat.Magnitude > 0.1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	if shown >= ride.trailAt then
		ride.trailAt = shown + 0.07
		DustPool.Burst(CFrame.new(place), {
			count = 1,
			size = 8,
			speed = 3,
			lifetime = 0.8,
			color = Color3.fromRGB(84, 82, 84),
			area = Vector3.one * 6,
			spread = 180,
			opacity = 0.45,
		})
	end
	return CFrame.new(place)
		* CFrame.fromAxisAngle(axis, -GrabRules.Tumble("Tank", shown))
		* ride.from.Rotation
end

-- Where to draw it now, and how much that counts against where it would be drawn
-- otherwise: 1 is all of it. Nil when no kaiju has anything to do with it.
function GrabVisual.Step(model: Model, drawn: CFrame, now: number): (CFrame?, number)
	local phase: Phase? = if model:GetAttribute(ATTRIBUTE.FlownFrom) ~= nil
		then "Flown"
		elseif model:GetAttribute(ATTRIBUTE.HeldBy) ~= nil then "Held"
		else nil
	local ride: Ride? = rides[model]
	if not phase then
		if not ride then
			return nil, 0
		end
		local down: Ride = if ride.phase == "Down"
			then ride
			else begin(model, "Down", ride.last, now)
		local alpha = (now - down.startedAt) / DOWN_SECONDS
		if alpha >= 1 then
			rides[model] = nil
			return nil, 0
		end
		return down.from, 1 - alpha * alpha * (3 - 2 * alpha)
	end
	local current: Ride = if ride and ride.phase == phase
		then ride
		else begin(model, phase, if ride then ride.last else drawn, now)
	if phase == "Flown" then
		current.last = alongThrow(model, current, now)
	elseif current.kaiju then
		local frame = GrabVisual.InHand(
			current.kaiju,
			current.from * CFrame.new(0, current.middle, 0),
			now - current.startedAt,
			current.tall,
			0.05
		)
		current.last = if frame then frame * CFrame.new(0, -current.middle, 0) else current.last
	end
	return current.last, 1
end

-- How a vehicle that has just been wrecked moves on from here, if it was thrown there:
-- back off what it hit. Nil for any other.
function GrabVisual.Crash(model: Model): Vector3?
	local ride: Ride? = rides[model]
	rides[model] = nil
	if not ride or ride.velocity == Vector3.zero then
		return nil
	end
	local flat = Vector3.new(ride.velocity.X, 0, ride.velocity.Z)
	return if flat.Magnitude > 0.1 then -flat.Unit * BOUNCE else Vector3.zero
end

-- The blow of something big coming down. The wreck has a bang of its own.
function GrabVisual.Land(character: Model?, target: Vector3)
	local isStrong = KaijuGrowth.Has(character, KaijuGrowth.Arm)
	local splash = GrabRules.Loads.Tank.splash
		* (if isStrong then KaijuGrowth.StrongArm.splash else 1)
	local at = target + Vector3.new(0, 3, 0)
	CombatVisuals.Explosion(at, 30)
	CombatVisuals.Shockring(at, splash, KaijuForm.Of(character).accent)
	CameraShake.AddAt(target, 0.6, 420)
end

-- As the fist closes on it, wherever it was.
function GrabVisual.Take(at: Vector3)
	Sfx.Play("Bump", at)
	Sfx.Play("Heave", at)
	DustPool.Burst(CFrame.new(at), {
		count = 10,
		size = 8,
		speed = 16,
		lifetime = 1.2,
		color = Color3.fromRGB(150, 142, 130),
		area = Vector3.new(10, 1, 10),
		opacity = 0.5,
	})
end

return table.freeze(GrabVisual)
