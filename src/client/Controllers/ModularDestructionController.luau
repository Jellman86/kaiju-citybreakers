--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)

local player = Players.LocalPlayer

local ModularDestructionController = {}
ModularDestructionController.__index = ModularDestructionController

function ModularDestructionController.new(modularEventRemote: RemoteEvent)
	local self = setmetatable({}, ModularDestructionController)
	self._remote = modularEventRemote
	self._connection = nil :: RBXScriptConnection?
	self._activeSlabs = {} :: { Part }
	return self
end

function ModularDestructionController:_spawnSlab(event: any)
	if typeof(event) ~= "table" or typeof(event.position) ~= "Vector3" then
		return
	end
	if player:GetAttribute("ReducedEffects") == true then
		return
	end
	if #self._activeSlabs >= ModularDestructibleContract.MaxClientFallingSlabs then
		local oldest = table.remove(self._activeSlabs, 1)
		if oldest then
			oldest:Destroy()
		end
	end

	local slab = Instance.new("Part")
	slab.Name = "FallingModularSlab"
	slab.Size = if typeof(event.size) == "Vector3"
		then event.size * 0.72
		else Vector3.new(10, 8, 10)
	slab.CFrame = CFrame.new(event.position)
	slab.Color = if typeof(event.color) == "Color3"
		then event.color
		else Color3.fromRGB(90, 102, 118)
	slab.Material = Enum.Material.Concrete
	slab.Anchored = false
	slab.CanCollide = false
	slab.CanTouch = false
	slab.CanQuery = false
	slab.CastShadow = false
	slab.Parent = Workspace
	local impulse = if typeof(event.impulse) == "Vector3"
		then event.impulse
		else Vector3.new(0, 1, 0)
	slab.AssemblyLinearVelocity = impulse * 28 + Vector3.new(0, 10, 0)
	slab.AssemblyAngularVelocity = Vector3.new(1.8, 0.9, -1.4)
	table.insert(self._activeSlabs, slab)

	task.delay(1.8, function()
		if not slab.Parent then
			return
		end
		TweenService:Create(slab, TweenInfo.new(0.8), { Transparency = 1 }):Play()
		task.delay(0.85, function()
			for i, item in self._activeSlabs do
				if item == slab then
					table.remove(self._activeSlabs, i)
					break
				end
			end
			if slab.Parent then
				slab:Destroy()
			end
		end)
	end)
end

function ModularDestructionController:Start()
	self._connection = self._remote.OnClientEvent:Connect(function(event)
		self:_spawnSlab(event)
	end)
end

function ModularDestructionController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for _, slab in self._activeSlabs do
		slab:Destroy()
	end
	table.clear(self._activeSlabs)
end

return ModularDestructionController
