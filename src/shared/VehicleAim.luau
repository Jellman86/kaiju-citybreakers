--!strict

-- Where a tank's turret and barrel sit when it points along `direction`. The
-- server fires from here and clients draw it, so the two always agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShellArc = require(ReplicatedStorage.Shared.ShellArc)

local VehicleAim = {}

-- Which way a tank's barrel points to drop a shell on `target`: a touch above it.
function VehicleAim.Direction(seat: Vector3, target: Vector3): Vector3
	return ShellArc.Shoot(seat, target, Config.Factories.TankProjectileSpeed).Unit
end

function VehicleAim.Pose(
	seat: Vector3,
	turretSize: Vector3,
	barrelSize: Vector3,
	direction: Vector3
): (CFrame, CFrame)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local turret = if flat.Magnitude > 0.01
		then CFrame.lookAt(seat, seat + flat)
		else CFrame.new(seat)
	local reach = barrelSize.Z * 0.5 + turretSize.Z * 0.5 - (turretSize.Z * 0.12 + 1.2)
	local middle = seat + direction * reach
	return turret, CFrame.lookAt(middle, middle + direction)
end

return table.freeze(VehicleAim)
