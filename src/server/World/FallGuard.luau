--!strict

-- Nobody should lose a round to a hole in the map. This remembers where each body
-- last stood on solid ground, and puts it back there if the ground under it ever
-- turns out to be missing: a player's own device can let them through land that it
-- has not loaded yet. The server always has the whole island, so it can tell.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local StreamHold = require(script.Parent.StreamHold)

local CHECK_SECONDS = 0.2
-- Nothing on the island has this much air under it and still counts as over land.
local PROBE_DEPTH = 1600
-- A body this close to what is under it is standing, not falling past.
local STANDING_GAP = 14

local FallGuard = {}

type Watch = { character: Model, safe: CFrame? }

local watched = {} :: { [any]: Watch }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function check(key: any, character: Model, player: Player?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not humanoid
		or humanoid.Health <= 0
		or humanoid.SeatPart
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
	then
		return
	end
	local watch = watched[key]
	if not watch or watch.character ~= character then
		watch = { character = character, safe = nil }
		watched[key] = watch
	end
	params.FilterDescendantsInstances = { character }
	local below = workspace:Raycast(root.Position, Vector3.new(0, -PROBE_DEPTH, 0), params)
	if below then
		local feet = humanoid.HipHeight + root.Size.Y / 2
		if
			below.Distance < feet + STANDING_GAP
			and humanoid.FloorMaterial ~= Enum.Material.Air
			and below.Normal.Y > 0.6
		then
			watch.safe = CFrame.new(below.Position + Vector3.new(0, feet + 1, 0))
				* root.CFrame.Rotation
		end
		return
	end
	local safe = watch.safe
	if not safe then
		return
	end
	warn(`[FallGuard] {character.Name} left the map at {root.Position}; put back`)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = safe
	if player then
		StreamHold.Begin(player, character, root)
	end
end

function FallGuard.Start(): () -> ()
	local running = true
	task.spawn(function()
		while running do
			task.wait(CHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				if character then
					check(player, character, player)
				end
			end
			local ai = KaijuLocator.Ai()
			if ai then
				check(KaijuLocator.Tag, ai, nil)
			end
		end
	end)
	local connection = Players.PlayerRemoving:Connect(function(player)
		watched[player] = nil
	end)
	return function()
		running = false
		connection:Disconnect()
		table.clear(watched)
	end
end

return table.freeze(FallGuard)
