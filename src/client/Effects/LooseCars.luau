--!strict

-- Moves the cars of a broken dome (DomeDebris): out through the hole and away on the moon,
-- up to the glass in The Deep. They are scenery and this device's own.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DomeDebris = require(ReplicatedStorage.Shared.DomeDebris)
local DustPool = require(script.Parent.DustPool)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)

type Thrown = {
	part: MeshPart,
	turn: CFrame,
	flight: DomeDebris.Flight,
	axis: Vector3,
	spin: number,
	at: number,
	ends: number,
	-- Where it comes down, or nothing if it never does.
	ground: Vector3?,
	landed: (place: Vector3?) -> (),
}

type Floating = {
	part: MeshPart,
	dome: FloodRules.Dome,
	startedAt: number,
	position: Vector3,
	turn: CFrame,
	-- From how it lay to how it floats.
	eased: number,
	yaw: number,
	drift: number,
	lean: number,
	phase: number,
	-- It slides up the glass until it is this near the middle.
	nearest: number,
}

local LooseCars = {}

-- An iPad can move this many at once without noticing.
local MOST_THROWN = 80
local MOST_FLOATING = 110
local FLOAT_SPEED = 62
local SLIDE_SPEED = 9
-- One that has come to rest under the glass only bobs. From this far away nobody can tell
-- that it does so on every fourth frame, and there may be a hundred.
local FAR = 340
local FAR_FRAMES = 4
local DUST = Color3.fromRGB(196, 196, 204)

local random = Random.new()
local thrown = {} :: { Thrown }
local floating = {} :: { Floating }
local frame = 0
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true

-- How far over the street it has to go to miss the buildings, tried from low to high.
local BENDS = { 26, 70, 130 }

local function isClear(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, wallParams) == nil
end

-- Says whether there was room for one more.
function LooseCars.Throw(
	part: MeshPart,
	dome: FloodRules.Dome,
	breach: Vector3,
	landed: (place: Vector3?) -> ()
): boolean
	if #thrown >= MOST_THROWN then
		return false
	end
	local from = part.Position
	local hole, out =
		DomeDebris.Hole(dome, breach, random:NextNumber(-1, 1), random:NextNumber() ^ 1.4)
	local isLost = random:NextNumber() < DomeDebris.LostShare
	local flight: DomeDebris.Flight
	for _, bend in BENDS do
		flight = DomeDebris.Fly(dome, from, hole, out, bend, workspace.Gravity, isLost)
		local over = from + Vector3.new(0, 4, 0)
		local half = DomeDebris.At(flight, flight.reach * 0.74)
		if isClear(over, half) and isClear(half, hole) then
			break
		end
	end
	local ground: Vector3? = nil
	local ends = flight.reach + DomeDebris.LostSeconds
	if not isLost then
		local rest = part.Size.Y / 2
		local lands = DomeDebris.Lands(flight, dome.center.Y + rest)
		local place = DomeDebris.At(flight, lands)
		-- The land out there is not flat. Where none has arrived on this device it is gone
		-- for good, like the others.
		local floor =
			workspace:Raycast(place + Vector3.new(0, 160, 0), Vector3.new(0, -420, 0), wallParams)
		if floor then
			lands = DomeDebris.Lands(flight, floor.Position.Y + rest)
			local there = DomeDebris.At(flight, lands)
			ground = Vector3.new(there.X, floor.Position.Y + rest, there.Z)
			ends = lands
		end
	end
	table.insert(thrown, {
		part = part,
		turn = part.CFrame.Rotation,
		flight = flight,
		axis = random:NextUnitVector(),
		spin = random:NextNumber(2.4, 7),
		at = 0,
		ends = ends,
		ground = ground,
		landed = landed,
	})
	return true
end

-- `startedAt` is when the glass broke, by the server's clock.
function LooseCars.Float(part: MeshPart, dome: FloodRules.Dome, startedAt: number)
	if #floating >= MOST_FLOATING then
		-- One more or less is not missed.
		part:Destroy()
		return
	end
	local position = part.Position
	local seconds = workspace:GetServerTimeNow() - startedAt
	local away = ((position - dome.center) * Vector3.new(1, 0, 1)).Magnitude
	local entry: Floating = {
		part = part,
		dome = dome,
		startedAt = startedAt,
		position = position,
		turn = part.CFrame.Rotation,
		eased = 0,
		yaw = random:NextNumber(0, math.pi * 2),
		drift = random:NextNumber(-0.12, 0.12),
		lean = if random:NextNumber() < 0.3 then math.pi else random:NextNumber(-0.5, 0.5),
		phase = random:NextNumber(0, math.pi * 2),
		nearest = away * random:NextNumber(0.5, 0.8),
	}
	-- Somebody who comes along later finds it where it would be by now.
	if seconds > FloodRules.FillSeconds * 2 then
		local flat = (position - dome.center) * Vector3.new(1, 0, 1)
		local there = dome.center + flat * (entry.nearest / math.max(away, 1))
		entry.position =
			Vector3.new(there.X, (DomeDebris.Float(dome, there, seconds, part.Size.Y / 2)), there.Z)
		entry.eased = 1
	end
	table.insert(floating, entry)
end

local function stepThrown(dt: number, parts: { BasePart }, frames: { CFrame }): { Thrown }
	local done = {}
	for index = #thrown, 1, -1 do
		local car = thrown[index]
		if not car.part.Parent then
			table.remove(thrown, index)
			continue
		end
		car.at = math.min(car.at + dt, car.ends)
		-- It turns over faster and faster on the way out.
		local turned = car.spin * car.at * math.min(1, car.at / car.flight.reach)
		table.insert(parts, car.part)
		table.insert(
			frames,
			CFrame.new(DomeDebris.At(car.flight, car.at))
				* CFrame.fromAxisAngle(car.axis, turned)
				* car.turn
		)
		if car.at >= car.ends then
			table.remove(thrown, index)
			table.insert(done, car)
		end
	end
	return done
end

local function land(car: Thrown)
	local ground = car.ground
	if not ground then
		car.landed(nil)
		return
	end
	local draw = random:NextNumber()
	local roll = if draw < 0.35 then 0 elseif draw < 0.75 then math.pi else math.pi / 2
	local size = car.part.Size
	local low = if roll == math.pi / 2 then (size.X - size.Y) / 2 else 0
	car.part.CFrame = CFrame.new(ground + Vector3.new(0, low - 0.6, 0))
		* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
		* CFrame.Angles(random:NextNumber(-0.14, 0.14), 0, roll + random:NextNumber(-0.1, 0.1))
	DustPool.Burst(CFrame.new(ground), {
		count = 7,
		size = 9,
		speed = 34,
		lifetime = 1.6,
		color = DUST,
		area = Vector3.new(10, 2, 10),
		opacity = 0.6,
	})
	car.landed(ground)
end

local function stepFloating(dt: number, now: number, parts: { BasePart }, frames: { CFrame })
	frame += 1
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for index = #floating, 1, -1 do
		local car = floating[index]
		if
			car.eased == 1
			and (index + frame) % FAR_FRAMES ~= 0
			and (car.position - eye).Magnitude > FAR
		then
			continue
		end
		if not car.part.Parent then
			table.remove(floating, index)
			continue
		end
		local deep = car.part.Size.Y / 2
		local seconds = workspace:GetServerTimeNow() - car.startedAt
		local wanted, isAtGlass = DomeDebris.Float(car.dome, car.position, seconds, deep)
		local rise = wanted - car.position.Y
		local step = math.clamp(rise, -FLOAT_SPEED * dt, FLOAT_SPEED * dt)
		local x, z = car.position.X, car.position.Z
		if isAtGlass and math.abs(rise) < 6 then
			local toMiddle = (car.dome.center - car.position) * Vector3.new(1, 0, 1)
			local left = toMiddle.Magnitude - car.nearest
			if left > 0.5 then
				local slide = toMiddle.Unit * math.min(left * 0.5, SLIDE_SPEED) * dt
				x += slide.X
				z += slide.Z
			end
		end
		car.position = Vector3.new(x, car.position.Y + step, z)
		car.eased = math.min(1, car.eased + dt / 2.5)
		local sway = now * 0.9 + car.phase
		local bob = math.sin(sway * 1.3) * 0.9 * car.eased
		local float = CFrame.Angles(0, car.yaw + car.drift * now, 0)
			* CFrame.Angles(
				0.16 * math.sin(sway),
				0,
				car.lean + 0.2 * math.sin(sway * 0.8 + car.phase)
			)
		local ease = car.eased * car.eased * (3 - 2 * car.eased)
		table.insert(parts, car.part)
		table.insert(frames, CFrame.new(x, car.position.Y + bob, z) * car.turn:Lerp(float, ease))
	end
end

function LooseCars.Step(dt: number)
	if #thrown == 0 and #floating == 0 then
		return
	end
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	local done = stepThrown(dt, parts, frames)
	stepFloating(dt, os.clock(), parts, frames)
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, car in done do
		land(car)
	end
end

function LooseCars.Clear()
	table.clear(thrown)
	table.clear(floating)
end

return LooseCars
