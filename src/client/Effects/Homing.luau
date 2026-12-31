--!strict

-- How something thrown bends after what the sights had hold of, on this screen. The
-- server works out the same for where it lands (LockRules.Follow).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LockRules = require(ReplicatedStorage.Shared.LockRules)

local Homing = {}

-- Asked for every frame of the flight: how far off its curve it is by now. A target that
-- is gone leaves it flying on as it was.
export type Path = (elapsed: number) -> Vector3

function Homing.After(
	lock: Model?,
	lead: Vector3?,
	landing: Vector3,
	seconds: number,
	weapon: LockRules.Weapon
): Path
	local most = LockRules.Weapons[weapon].bend
	local off = Vector3.zero
	return function(elapsed)
		if lock and lead and lock.Parent and seconds > 0 then
			off = LockRules.Follow(
				landing,
				lead,
				lock:GetPivot().Position,
				seconds - elapsed,
				elapsed / seconds,
				most
			)
		end
		return off
	end
end

return table.freeze(Homing)
