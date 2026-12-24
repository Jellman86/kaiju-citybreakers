--!strict

-- Sea and distant islands around the playable terrain, plus the ReducedEffects
-- gate for bloom. Parts are limited to 2048 studs a side, so the ocean is tiled.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Realm = require(script.Parent.Parent.World.Realm)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local HorizonController = {}
HorizonController.__index = HorizonController

local TILE = 2048
local RINGS = 4

function HorizonController.new()
	return setmetatable({
		_folder = nil :: Folder?,
		_connections = {} :: { RBXScriptConnection },
	}, HorizonController)
end

local function applyEffects()
	local reduced = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	for _, effect in Lighting:GetChildren() do
		if
			effect:IsA("BloomEffect")
			or effect:IsA("SunRaysEffect")
			or effect:IsA("DepthOfFieldEffect")
		then
			effect.Enabled = not reduced
		end
	end
end

local function scenery(part: BasePart, color: Color3, material: Enum.Material, parent: Instance)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = material
	part.Parent = parent
end

function HorizonController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalHorizon"
	self._folder = folder
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			folder.Parent = if region == WorldPlan.Island then workspace else nil
		end)
	)

	-- The sea runs under the island too, so land that has not streamed in yet
	-- reads as water rather than a hole.
	for tileX = -RINGS, RINGS do
		for tileZ = -RINGS, RINGS do
			local water = Instance.new("Part")
			water.Name = "OpenSea"
			water.Size = Vector3.new(TILE, 1, TILE)
			water.Position = Vector3.new(tileX * TILE, -1.6, tileZ * TILE)
			water.Reflectance = 0.06
			scenery(water, Color3.fromRGB(24, 80, 102), Enum.Material.SmoothPlastic, folder)
		end
	end

	local random = Random.new(WorldPlan.Seed)
	for index = 1, 26 do
		local angle = index / 26 * math.pi * 2 + random:NextNumber(-0.1, 0.1)
		local distance = random:NextNumber(6000, 8600)
		local base = Vector3.new(math.cos(angle) * distance, -20, math.sin(angle) * distance)
		for _ = 1, random:NextInteger(2, 4) do
			local peak = Instance.new("Part")
			peak.Name = "FarIsland"
			peak.Shape = Enum.PartType.Ball
			local width = random:NextNumber(420, 1100)
			peak.Size = Vector3.one * width
			peak.Position = base
				+ Vector3.new(
					random:NextNumber(-500, 500),
					-width * random:NextNumber(0.34, 0.42),
					random:NextNumber(-500, 500)
				)
			scenery(peak, Color3.fromRGB(70, 92, 88), Enum.Material.Slate, folder)
		end
	end

	table.insert(
		self._connections,
		Players.LocalPlayer:GetAttributeChangedSignal("ReducedEffects"):Connect(applyEffects)
	)
	table.insert(
		self._connections,
		Lighting.ChildAdded:Connect(function()
			task.defer(applyEffects)
		end)
	)
	applyEffects()
end

function HorizonController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return HorizonController
