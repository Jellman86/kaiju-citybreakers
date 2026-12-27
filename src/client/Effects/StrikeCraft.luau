--!strict

-- What comes when a commander's laser has been on the kaiju long enough, as a player sees
-- it: three bombers that fly over, a submarine that glides in out of the dark and stops a
-- long way off, or a warship high over the moon that turns its guns down. Where each is at
-- any moment follows from the clock alone (AirstrikeRules), so everybody sees the same.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local DustPool = require(script.Parent.DustPool)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Sfx)

local StrikeCraft = {}

-- `seconds` is counted from the first shot, and is negative until then. `point` is where
-- the kaiju is.
export type Craft = {
	Step: (seconds: number, point: Vector3, dt: number) -> (),
	-- Where a shot starts, and which way it looks.
	Muzzle: (index: number) -> CFrame,
	Fired: (index: number) -> (),
	-- It has been sent away without firing.
	TurnAway: (seconds: number) -> (),
	Middle: () -> Vector3,
	Destroy: () -> (),
}

local rgb = Color3.fromRGB
local RED = rgb(255, 64, 92)
local LAMP = rgb(255, 222, 156)
local FLAME = rgb(255, 184, 104)
local FLAT = Vector3.new(1, 0, 1)

-- The same numbers as in assets/blender/props/strike.py, with its up and back as the game
-- has them.
local TUBES = {} :: { Vector3 }
for _, along in { 12, 0, -12, -24 } do
	table.insert(TUBES, Vector3.new(4.6, 21.4, -along))
	table.insert(TUBES, Vector3.new(-4.6, 21.4, -along))
end
local MOUNTS = {
	Vector3.new(0, -25, -152),
	Vector3.new(0, -25, -84),
	Vector3.new(0, -25, -16),
	Vector3.new(0, -25, 52),
}
local BARREL = 77
local GUN_SCALE = 1.3
local SCREW = Vector3.new(0, 0, 146)
local SCREW_SCALE = 2.2

local function trail(
	body: BasePart,
	at: Vector3,
	width: number,
	seconds: number,
	color: Color3
): Trail
	local inner = Instance.new("Attachment")
	inner.Position = at - Vector3.new(width / 2, 0, 0)
	local outer = Instance.new("Attachment")
	outer.Position = at + Vector3.new(width / 2, 0, 0)
	inner.Parent = body
	outer.Parent = body
	local made = Instance.new("Trail")
	made.Attachment0 = inner
	made.Attachment1 = outer
	made.Lifetime = seconds
	made.FaceCamera = true
	made.LightInfluence = 0.6
	made.Color = ColorSequence.new(color)
	made.Transparency = NumberSequence.new(0.35, 1)
	made.Parent = body
	return made
end

-- Bombers -------------------------------------------------------------------

local function bombers(folder: Instance, start: Vector3, heading: Vector3): Craft
	local flight = AirstrikeRules.Volley.Bombers.flight
	local planes = {} :: { { model: Model, body: MeshPart, lit: MeshPart } }
	local point, middle = start, start
	local away: number? = nil
	for index = 1, AirstrikeRules.Planes do
		local model = Instance.new("Model")
		model.Name = `Bomber{index}`
		local body, lit = PropPieces.PlaceLit("Bomber", CFrame.new(start), model, RED)
		for _, side in { -1, 1 } do
			local tip = Vector3.new(side * (body.Size.X * 0.4 + 0.8), 0, 0)
			trail(body, tip, 1.6, 1.3, rgb(240, 246, 252))
		end
		model.Parent = folder
		planes[index] = { model = model, body = body, lit = lit }
	end
	return {
		Step = function(seconds, now, _)
			point = now
			-- Done, or sent away, they pull up and bank off to one side.
			local turned = math.clamp(seconds - (away or flight + 1.5), 0, 6)
			for index, plane in planes do
				local place = AirstrikeRules.Plane(index, point, heading, seconds - flight)
					+ Vector3.new(0, turned * turned * 9, 0)
					+ heading:Cross(Vector3.yAxis) * turned * turned * 14
				local sway = math.sin(seconds * 1.7 + index * 2) * 0.03
				local bank = sway - math.min(turned * 0.2, 0.7)
				local frame = CFrame.lookAlong(place, heading)
					* CFrame.Angles(math.min(turned * 0.09, 0.4), 0, bank)
				plane.body:PivotTo(frame)
				plane.lit:PivotTo(frame)
				if index == 2 then
					middle = place
				end
			end
		end,
		Muzzle = function(index)
			local plane = (index - 1) % AirstrikeRules.Planes + 1
			local _, leaves = AirstrikeRules.Shot("Bombers", index, heading)
			return CFrame.lookAlong(
				AirstrikeRules.Plane(plane, point, heading, leaves - flight),
				heading
			)
		end,
		Fired = function() end,
		TurnAway = function(seconds)
			away = seconds
		end,
		Middle = function()
			return middle
		end,
		Destroy = function()
			for _, plane in planes do
				plane.model:Destroy()
			end
		end,
	}
end

-- Ships ---------------------------------------------------------------------

-- How a ship lies: on its way along its course, leaning a little, and swinging away from
-- the kaiju as it leaves. `lean` tips its keel towards the kaiju.
local function lie(
	kind: AirstrikeRules.Kind,
	station: Vector3,
	course: Vector3,
	point: Vector3,
	seconds: number,
	away: number?,
	lean: number
): CFrame
	local outward = (station - point) * FLAT
	outward = if outward.Magnitude > 1 then outward.Unit else course:Cross(Vector3.yAxis)
	local along = AirstrikeRules.Along(kind, seconds, away)
	-- It turns as it gathers way, not on the spot.
	local swing = math.clamp(math.max(0, along) / 900, 0, 0.7)
	local place = station + course * along + outward * math.max(0, along) * swing * 0.6
	local ahead = (course + outward * swing).Unit
	local up = Vector3.yAxis * math.cos(lean + swing * 0.3) + outward * math.sin(lean + swing * 0.3)
	return CFrame.lookAlong(place, ahead, up)
end

local PING_SECONDS = 1.7

local function submarine(folder: Instance, station: Vector3, course: Vector3): Craft
	local model = Instance.new("Model")
	model.Name = "StrikeSub"
	local frame = CFrame.lookAlong(station, course)
	local body, lit = PropPieces.PlaceLit("StrikeSub", frame, model, LAMP)
	local screw = PropPieces.Place("SeaScrew", frame, model, SCREW_SCALE)
	local pivot = body.PivotOffset
	-- Two lamps on its sail that look for the kaiju.
	local lamps = {} :: { { from: Attachment, to: Attachment } }
	for _, side in { -1, 1 } do
		local from = Instance.new("Attachment")
		from.CFrame = pivot * CFrame.new(side * 4.6, 19.4, -73)
		from.Parent = body
		local to = Instance.new("Attachment")
		to.Parent = body
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = to
		beam.Width0 = 4
		beam.Width1 = 58
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Segments = 1
		beam.Color = ColorSequence.new(LAMP)
		beam.Transparency = NumberSequence.new(0.62, 1)
		beam.Parent = body
		table.insert(lamps, { from = from, to = to })
	end
	-- What its screw leaves behind it.
	local stern = Instance.new("Attachment")
	stern.CFrame = pivot * CFrame.new(SCREW) * CFrame.Angles(-math.pi / 2, 0, 0)
	stern.Parent = body
	local wake = Instance.new("ParticleEmitter")
	wake.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wake.Color = ColorSequence.new(rgb(226, 244, 250))
	wake.Size = NumberSequence.new(7, 26)
	wake.Transparency = NumberSequence.new(0.7, 1)
	wake.Lifetime = NumberRange.new(1.6, 2.4)
	wake.Rate = 16
	wake.Speed = NumberRange.new(14, 30)
	wake.SpreadAngle = Vector2.new(16, 16)
	wake.LightInfluence = 0.5
	wake.Parent = stern
	model.Parent = folder

	local away: number? = nil
	local turned = 0
	local nextPing = -math.huge
	return {
		Step = function(seconds, point, dt)
			local rock = math.sin(seconds * 0.9)
			frame = lie("Submarine", station, course, point, seconds, away, rock * 0.02)
				+ Vector3.new(0, rock * 1.6, 0)
			body:PivotTo(frame)
			lit:PivotTo(frame)
			turned += dt * (if seconds > 0 or away then 14 else 7)
			screw:PivotTo(
				frame
					* CFrame.new(SCREW)
					* CFrame.Angles(math.pi / 2, 0, 0)
					* CFrame.Angles(0, turned, 0)
			)
			for _, lamp in lamps do
				local from = lamp.from.WorldPosition
				local look = point - from
				lamp.to.WorldPosition = from
					+ (if look.Magnitude > 1 then look.Unit else course) * 260
			end
			if seconds < -0.6 and not away and seconds >= nextPing then
				nextPing = seconds + PING_SECONDS
				Sfx.Play("Sonar", frame.Position)
			end
		end,
		Muzzle = function(index)
			local tube = TUBES[(index - 1) % #TUBES + 1]
			return frame * CFrame.new(tube) * CFrame.Angles(math.pi / 2, 0, 0)
		end,
		Fired = function(index)
			local tube = frame * CFrame.new(TUBES[(index - 1) % #TUBES + 1])
			Sfx.Play("SiloPop", tube.Position)
			DustPool.Burst(tube, {
				count = 7,
				size = 13,
				speed = 40,
				lifetime = 1.3,
				color = rgb(232, 246, 250),
				area = Vector3.one * 3,
				spread = 20,
				opacity = 0.6,
			})
		end,
		TurnAway = function(seconds)
			away = seconds
		end,
		Middle = function()
			return frame.Position
		end,
		Destroy = function()
			model:Destroy()
		end,
	}
end

-- What comes out of a gun with the shot: a glow, and a tongue of fire down the barrel.
local function blast(gun: BasePart): () -> ()
	local at = Instance.new("Attachment")
	at.CFrame = gun.PivotOffset
		* CFrame.new(0, 0, -BARREL * GUN_SCALE)
		* CFrame.Angles(-math.pi / 2, 0, 0)
	at.Parent = gun
	local function fire(size: NumberSequence, seconds: number, speed: number): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		emitter.Color = ColorSequence.new(rgb(255, 246, 224), FLAME)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Brightness = 3
		emitter.Size = size
		emitter.Transparency = NumberSequence.new(0.1, 1)
		emitter.Lifetime = NumberRange.new(seconds * 0.7, seconds)
		emitter.Speed = NumberRange.new(speed * 0.3, speed)
		emitter.SpreadAngle = Vector2.new(9, 9)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Enabled = false
		emitter.Parent = at
		return emitter
	end
	local glow = fire(NumberSequence.new(120, 40), 0.35, 4)
	local tongue = fire(NumberSequence.new(46, 8), 0.4, 420)
	return function()
		glow:Emit(3)
		tongue:Emit(14)
	end
end

local AIM_SECONDS = 2.4
-- How far the belly of the warship is turned towards the kaiju.
local LEAN = math.rad(24)

local function warship(folder: Instance, station: Vector3, course: Vector3): Craft
	local model = Instance.new("Model")
	model.Name = "OrbitShip"
	local frame = CFrame.lookAlong(station, course)
	local body, lit = PropPieces.PlaceLit("OrbitShip", frame, model, LAMP)
	local guns =
		{} :: { { body: MeshPart, lit: MeshPart, blast: () -> (), kick: number, look: Vector3 } }
	for index in MOUNTS do
		local gun, coil = PropPieces.PlaceLit("OrbitGun", frame, model, FLAME, GUN_SCALE)
		guns[index] = { body = gun, lit = coil, blast = blast(gun), kick = 0, look = course }
	end
	local burns = {} :: { Trail }
	local pivot = body.PivotOffset
	for _, x in { -18, 18 } do
		for _, y in { -9, 11 } do
			local at = pivot * Vector3.new(x, y, 222)
			local burn = trail(body, at, 15, 0.7, FLAME)
			burn.LightEmission = 1
			burn.LightInfluence = 0
			burn.Transparency = NumberSequence.new(0.15, 1)
			table.insert(burns, burn)
		end
	end
	model.Parent = folder

	local away: number? = nil
	local shots = AirstrikeRules.Volley.Warship.shots
	local _, last = AirstrikeRules.Shot("Warship", shots, course)
	local function gunFrame(index: number): CFrame
		local gun = guns[index]
		local joint = frame * MOUNTS[index]
		return CFrame.lookAlong(joint, gun.look, frame.LookVector) * CFrame.new(0, 0, gun.kick)
	end
	return {
		Step = function(seconds, point, dt)
			frame = lie("Warship", station, course, point, seconds, away, LEAN)
			body:PivotTo(frame)
			lit:PivotTo(frame)
			-- The guns swing down as it comes to a stop, and back up before it goes.
			local done = away or last + 0.35
			local down = math.clamp((seconds + AIM_SECONDS + 0.6) / AIM_SECONDS, 0, 1)
				* (1 - math.clamp((seconds - done) / 1.2, 0, 1))
			down = down * down * (3 - 2 * down)
			for index, gun in guns do
				local joint = frame * MOUNTS[index]
				local toKaiju = point - joint
				local aim = if toKaiju.Magnitude > 1 then toKaiju.Unit else -Vector3.yAxis
				gun.look = frame.LookVector:Lerp(aim, down).Unit
				gun.kick *= math.exp(-5 * dt)
				local at = gunFrame(index)
				gun.body:PivotTo(at)
				gun.lit:PivotTo(at)
				-- The coils run hot in the second before it fires.
				local _, leaves = AirstrikeRules.Shot("Warship", index, course)
				local heat = math.clamp(1 - math.abs(leaves - seconds) / 0.8, 0, 1)
				gun.lit.Color = FLAME:Lerp(Color3.new(1, 1, 1), heat)
				gun.lit.Transparency = 0.55 * (1 - heat)
			end
			local moving = math.abs(
				AirstrikeRules.Along("Warship", seconds + 0.05, away)
					- AirstrikeRules.Along("Warship", seconds - 0.05, away)
			) > 6
			for _, burn in burns do
				burn.Enabled = moving
			end
		end,
		Muzzle = function(index)
			return gunFrame((index - 1) % #guns + 1) * CFrame.new(0, 0, -BARREL * GUN_SCALE)
		end,
		Fired = function(index)
			local which = (index - 1) % #guns + 1
			guns[which].kick = 16
			guns[which].blast()
			Sfx.Play("OrbitCannon", guns[which].body.Position)
		end,
		TurnAway = function(seconds)
			away = seconds
		end,
		Middle = function()
			return frame.Position
		end,
		Destroy = function()
			model:Destroy()
		end,
	}
end

local PARTS: { [AirstrikeRules.Kind]: { string } } = {
	Bombers = { "Bomber" },
	Submarine = { "StrikeSub", "SeaScrew" },
	Warship = { "OrbitShip", "OrbitGun" },
}
local warmed = {} :: { [AirstrikeRules.Kind]: boolean }

-- Fetches what one looks like ahead of time, or it turns up bare and is painted as it
-- leaves.
function StrikeCraft.Warm(kind: AirstrikeRules.Kind)
	if warmed[kind] then
		return
	end
	warmed[kind] = true
	task.spawn(function()
		local parts = {}
		for _, name in PARTS[kind] do
			table.insert(parts, PropPieces.Place(name, CFrame.identity, nil))
		end
		ContentProvider:PreloadAsync(parts)
	end)
end

function StrikeCraft.New(
	kind: AirstrikeRules.Kind,
	folder: Instance,
	point: Vector3,
	heading: Vector3,
	station: Vector3?,
	course: Vector3?
): Craft
	if kind ~= "Bombers" and station and course then
		return (if kind == "Submarine" then submarine else warship)(folder, station, course)
	end
	return bombers(folder, point, heading)
end

return table.freeze(StrikeCraft)
