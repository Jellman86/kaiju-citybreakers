--!strict

-- Turns a stick or a thumb into steering. On a keyboard W is forward and A and D
-- turn, as in any car. On a stick the vehicle goes wherever the stick is pushed on
-- the screen, so nobody has to work out which way the hull is facing first.
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.InputKind)
local WalkControls = require(script.Parent.WalkControls)

local Driving = {}

local DEAD_ZONE = 0.14
local HORIZONTAL = Vector3.new(1, 0, 1)
local FULL_STEER = math.rad(26)
-- Pulled this far back it reverses, if it has wheels, and it takes less to keep reversing.
local START_REVERSE = math.rad(128)
local KEEP_REVERSE = math.rad(92)

local function clean(value: Vector2): Vector2
	local size = value.Magnitude
	if size < DEAD_ZONE then
		return Vector2.zero
	end
	return value / size * math.min(1, (size - DEAD_ZONE) / (0.95 - DEAD_ZONE))
end

-- Whether it is being driven like a racing game, by the triggers, where the stick
-- turns the wheels and not the way to go.
local racing = false

function Driving.SetRacing(value: boolean)
	racing = value
end

function Driving.TurnsWithWheel(): boolean
	return racing or InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
end

-- Right and forward, each from -1 to 1. Roblox passes its thumbstick and WASD on to
-- a vehicle seat, but only if the seat was there in the instant the player sat down.
-- Often it was not, and then the vehicle stood still for the whole ride. So the stick
-- itself is asked, and the seat only if that cannot be done.
function Driving.Stick(pad: any, seat: VehicleSeat?): Vector2
	if InputKind.Get() == Enum.PreferredInput.Gamepad then
		local value = if pad then pad:Value("drive") else nil
		return if typeof(value) == "Vector2" then clean(value) else Vector2.zero
	end
	local walking = WalkControls.Stick()
	if walking then
		return clean(walking)
	end
	return if seat then clean(Vector2.new(seat.SteerFloat, seat.ThrottleFloat)) else Vector2.zero
end

-- Where the stick points in the world, going by the camera.
function Driving.World(stick: Vector2): Vector3
	local camera = Workspace.CurrentCamera
	if not camera or stick == Vector2.zero then
		return Vector3.zero
	end
	local look = camera.CFrame.LookVector * HORIZONTAL
	look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
	return look * stick.Y + look:Cross(Vector3.yAxis) * stick.X
end

-- Whether the stick is pulled towards the player, so that what they fly is coming round
-- to face the view. A view that turned with it would send it round for ever.
local pulledBack = false

function Driving.ComesTowards(): boolean
	return pulledBack
end

-- Throttle, steer, and whether it is reversing, for something that faces `facing` and is
-- wanted to go along `wanted`. What cannot reverse comes round instead: nobody flies
-- backwards by accident. `least` is how much of the push it keeps while it comes round:
-- something on wheels has to roll to turn.
function Driving.Towards(
	wanted: Vector3,
	facing: Vector3,
	wasReversing: boolean,
	canReverse: boolean,
	least: number?
): (number, number, boolean)
	local size = wanted.Magnitude
	if size < 0.01 then
		return 0, 0, false
	end
	local look = facing * HORIZONTAL
	look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
	local right = look:Cross(Vector3.yAxis)
	local angle = math.atan2(wanted:Dot(right), wanted:Dot(look))
	local reversing = canReverse
		and math.abs(angle) > (if wasReversing then KEEP_REVERSE else START_REVERSE)
	if reversing then
		-- Bring the tail round to where the stick points.
		angle = (angle + math.pi * 2) % (math.pi * 2) - math.pi
	end
	-- Backing up, wheels steer the other way.
	local steer = math.clamp(angle / FULL_STEER, -1, 1) * (if reversing then -1 else 1)
	local throttle = size * math.max(least or 0.2, math.cos(angle))
	return if reversing then -throttle else throttle, steer, reversing
end

-- The same, from a stick or the keys.
function Driving.Steer(
	stick: Vector2,
	facing: Vector3,
	wasReversing: boolean,
	canReverse: boolean,
	least: number?
): (number, number, boolean)
	if InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse then
		pulledBack = false
		return stick.Y, stick.X, false
	end
	pulledBack = stick.Y < -0.3
	return Driving.Towards(Driving.World(stick), facing, wasReversing, canReverse, least)
end

return table.freeze(Driving)
