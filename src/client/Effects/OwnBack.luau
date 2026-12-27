--!strict

-- A player looks at their kaiju from behind, and everything that has grown on its back is
-- between them and whatever is close in front of it. So on their screen alone a piece fades
-- out while they are aiming through it, and comes back as soon as they are not. The rest
-- stays whole: having all of that on its back is what evolving is for.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)

-- What GrowthRig names everything it adds.
local GROWN = "Growth_"
-- Rock shows that it is still there. Light shows through too well for that, and goes.
local CLEAR = 0.8
local CLEAR_LIGHT = 1
local SECONDS = 0.14
-- As far as anybody aims, and how much further than its own edge a piece is in the way.
local REACH = 420
local MARGIN = 2

local OwnBack = {}

-- Whether the line from `from` along `line` passes through the box a part fills.
function OwnBack.IsInWay(part: BasePart, from: Vector3, line: Vector3): boolean
	local start = part.CFrame:PointToObjectSpace(from)
	local along = part.CFrame:VectorToObjectSpace(line)
	local half = part.Size / 2 + Vector3.one * MARGIN
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local at, step, reach = (start :: any)[axis], (along :: any)[axis], (half :: any)[axis]
		if math.abs(step) < 1e-4 then
			if math.abs(at) > reach then
				return false
			end
		else
			local a, b = (-reach - at) / step, (reach - at) / step
			enter = math.max(enter, math.min(a, b))
			leave = math.min(leave, math.max(a, b))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

function OwnBack.Start()
	local faded = setmetatable({}, { __mode = "k" }) :: { [BasePart]: number }
	RunService:BindToRenderStep("OwnBack", Enum.RenderPriority.Last.Value, function(dt)
		local character = Players.LocalPlayer.Character
		local shell = if character then character:FindFirstChild(KaijuRoster.ShellName) else nil
		local camera = workspace.CurrentCamera
		if not shell or not camera then
			return
		end
		local from, line = camera.CFrame.Position, camera.CFrame.LookVector * REACH
		local step = math.min(1, dt / SECONDS)
		for _, part in shell:GetChildren() do
			if not part:IsA("BasePart") or string.sub(part.Name, 1, #GROWN) ~= GROWN then
				continue
			end
			local wanted = if not OwnBack.IsInWay(part, from, line)
				then 0
				elseif part.Material == Enum.Material.Neon then CLEAR_LIGHT
				else CLEAR
			local now = faded[part] or 0
			now += (wanted - now) * step
			if math.abs(wanted - now) < 0.01 then
				now = wanted
			end
			faded[part] = now
			part.LocalTransparencyModifier = now
		end
	end)
end

return table.freeze(OwnBack)
