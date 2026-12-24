--!strict

-- Where a tank's turret and barrel sit when it points along `direction`. The
-- server fires from here and clients draw it, so the two always agree.
local VehicleAim = {}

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
