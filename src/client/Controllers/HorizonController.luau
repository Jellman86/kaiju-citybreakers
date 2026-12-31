--!strict

-- The sea and the islands around the map, the land too far off to be drawn, plus the
-- ReducedEffects gate for bloom.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FarLand = require(script.Parent.Parent.World.FarLand)
local Realm = require(script.Parent.Parent.World.Realm)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local HorizonController = {}
HorizonController.__index = HorizonController

-- As far as anybody can see from a mountain. A part is never wider than 2048 studs, but the
-- mesh inside it can be, and one that is round has no corners to stand on the horizon.
local SEA_WIDTH, SEA_SCALE = 2048, 18
local SEA_LEVEL = -1.6
local CITY_SECONDS = 0.7

function HorizonController.new()
	return setmetatable({
		_folder = nil :: Folder?,
		_far = {} :: { Folder },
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

	-- The sea runs under the island too, so land that has not streamed in yet
	-- reads as water rather than a hole.
	local water = Instance.new("Part")
	water.Name = "OpenSea"
	water.Shape = Enum.PartType.Cylinder
	water.Size = Vector3.new(1, SEA_WIDTH, SEA_WIDTH)
	water.CFrame = CFrame.new(0, SEA_LEVEL, 0) * CFrame.Angles(0, 0, math.pi / 2)
	water.Reflectance = 0.06
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Cylinder
	round.Scale = Vector3.new(1, SEA_SCALE, SEA_SCALE)
	round.Parent = water
	scenery(water, Color3.fromRGB(24, 80, 102), Enum.Material.SmoothPlastic, folder)

	local built = {} :: { [WorldPlan.Region]: Folder }
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			local isIsland = region == WorldPlan.Island
			folder.Parent = if isIsland then workspace else nil
			-- Nothing is seen that far off under the sea.
			if region ~= WorldPlan.Deep and not built[region] then
				local far = Instance.new("Folder")
				far.Name = "LocalFarLand"
				table.insert(self._far, far)
				built[region] = far
				FarLand.Build(region, far)
			end
			for owner, far in built do
				far.Parent = if owner == region then workspace else nil
			end
		end)
	)
	local clock = 0
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			clock += dt
			local camera = workspace.CurrentCamera
			if clock > CITY_SECONDS and camera and Realm.Get() ~= WorldPlan.Deep then
				clock = 0
				FarLand.Step(camera.CFrame.Position)
			end
		end)
	)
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
	for _, far in self._far do
		far:Destroy()
	end
	table.clear(self._far)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return HorizonController
