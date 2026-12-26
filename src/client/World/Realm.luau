--!strict

-- Which of the maps the camera is over. They stand far apart in one world, so
-- anything that only belongs to one of them is put away while the other is watched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local Realm = {}

local changed = Instance.new("BindableEvent")
local current: WorldPlan.Region = WorldPlan.Island

function Realm.Get(): WorldPlan.Region
	return current
end

function Realm.IsDeep(): boolean
	return current == WorldPlan.Deep
end

function Realm.IsMoon(): boolean
	return current == WorldPlan.Moon
end

function Realm.Has(position: Vector3): boolean
	return WorldPlan.RegionAt(position.X) == current
end

-- Calls back now, and again whenever the camera goes to the other map.
function Realm.Observe(callback: (region: WorldPlan.Region) -> ()): RBXScriptConnection
	local connection = changed.Event:Connect(function()
		callback(current)
	end)
	callback(current)
	return connection
end

RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if camera then
		local region = WorldPlan.RegionAt(camera.CFrame.X)
		if region ~= current then
			current = region
			changed:Fire()
		end
	end
end)

return table.freeze(Realm)
