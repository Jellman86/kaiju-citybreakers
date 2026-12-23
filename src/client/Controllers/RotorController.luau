--!strict

-- Spins helicopter rotors locally so the server never replicates blade motion.
local RunService = game:GetService("RunService")

local RotorController = {}

local FOLDERS = { "MobilityVehicles", "RuntimeReinforcements" }
local SPEED = 26

local offsets = setmetatable({}, { __mode = "k" }) :: any
local angle = 0

function RotorController.Start()
	RunService.RenderStepped:Connect(function(dt)
		angle = (angle + dt * SPEED) % (math.pi * 2)
		for _, name in FOLDERS do
			local folder = workspace:FindFirstChild(name, true)
			if not folder then
				continue
			end
			for _, vehicle in folder:GetChildren() do
				local root = vehicle:FindFirstChild("VehicleRoot")
				if not root or not root:IsA("BasePart") then
					continue
				end
				for _, part in vehicle:GetChildren() do
					if part:IsA("BasePart") and part.Name == "Rotor" then
						local offset = offsets[part]
						if not offset then
							offset = root.CFrame:ToObjectSpace(part.CFrame)
							offsets[part] = offset
						end
						part.CFrame = root.CFrame
							* CFrame.new(offset.Position)
							* CFrame.Angles(0, angle, 0)
							* offset.Rotation
					end
				end
			end
		end
	end)
end

return RotorController
