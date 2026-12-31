--!strict

-- Where the reaction thrusters of the moon's vehicles are, marked on the vehicle's root
-- so that every client can puff gas from the right corner (Effects/ThrusterPuffs).
local ThrusterMarks = {}

-- One corner of each, measured from the vehicle's foot. The others mirror it.
local CORNERS = table.freeze({
	MoonRover = { across = 3.2, high = 2.5, front = -1.9, back = 1.8 },
	Hopper = { across = 7.6, high = 6.7, front = -3.9, back = 6.4 },
	TetherShip = { across = 7.7, high = 6.5, front = -0.6, back = 7.4 },
	MoonDrone = { across = 4.1, high = 1, front = -3.5, back = 3.5 },
})

function ThrusterMarks.Add(root: BasePart, prop: string, foot: CFrame, scale: number)
	local corner = CORNERS[prop]
	assert(corner, `{prop} has no thrusters`)
	for side = -1, 1, 2 do
		for _, along in { corner.front, corner.back } do
			local mark = Instance.new("Attachment")
			mark.Name = "Thruster"
			mark.CFrame = foot
				* CFrame.new(Vector3.new(side * corner.across, corner.high, along) * scale)
			mark.Parent = root
		end
	end
end

return table.freeze(ThrusterMarks)
