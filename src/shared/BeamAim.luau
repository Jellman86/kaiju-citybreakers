--!strict

-- How Brontide's beam swings. The server and the player who fires it both run
-- this, so what the player sees and what gets burned stay together. The beam is
-- heavy: it chases the sights at a steady rate instead of jumping to them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LockRules = require(ReplicatedStorage.Shared.LockRules)

local BeamAim = {}

local MAX_SIDE = math.rad(80)
local MIN_PITCH = math.rad(-86)
local MAX_PITCH = math.rad(86)

-- Where the beam leaves the body.
function BeamAim.Mouth(character: Model): Vector3?
	local shell = character:FindFirstChild(KaijuRoster.ShellName)
	local muzzle = shell and shell:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("BasePart") then
		return muzzle.Position
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local scale = KaijuForm.Of(character).scale
		return head.Position
			+ Vector3.new(0, Config.Combat.BeamMouthVerticalOffset * scale, 0)
			+ head.CFrame.LookVector * Config.Combat.BeamMouthForwardOffset * scale
	end
	return nil
end

-- About as high up as its mouth, whichever way its head is turned.
function BeamAim.Throat(character: Model, root: BasePart): Vector3
	local height = Config.Combat.BeamOriginHeight * KaijuForm.Of(character).scale
	return root.Position + Vector3.new(0, height, 0)
end

-- A direction the neck can manage from the way the body is facing.
function BeamAim.Within(rootFrame: CFrame, direction: Vector3): Vector3
	local look = rootFrame.LookVector
	local heading = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z))
	local wanted = heading:VectorToObjectSpace(direction)
	local yaw = math.clamp(math.atan2(-wanted.X, -wanted.Z), -MAX_SIDE, MAX_SIDE)
	local pitch = math.clamp(math.asin(math.clamp(wanted.Y, -1, 1)), MIN_PITCH, MAX_PITCH)
	return heading:VectorToWorldSpace(
		(CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)).LookVector
	)
end

-- Turns `current` towards `wanted` by what the beam can swing in `seconds`. It follows
-- something it is locked on to more slowly than it does the player's own sights.
function BeamAim.Swing(
	current: Vector3,
	wanted: Vector3,
	seconds: number,
	isLocked: boolean?
): Vector3
	local angle = math.acos(math.clamp(current:Dot(wanted), -1, 1))
	local rate = if isLocked
		then LockRules.BeamChaseDegrees
		else Config.Combat.BeamSwingDegreesPerSecond
	local limit = math.rad(rate) * seconds
	if angle <= limit or angle < 1e-4 then
		return wanted
	end
	local axis = current:Cross(wanted)
	if axis.Magnitude < 1e-5 then
		axis = Vector3.yAxis
	end
	return (CFrame.fromAxisAngle(axis.Unit, limit) * current).Unit
end

return table.freeze(BeamAim)
