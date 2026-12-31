--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local GunBody = require(script.Parent.Parent.World.GunBody)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local TurretPlacementService = {}
TurretPlacementService.__index = TurretPlacementService

local isFiniteVector3 = MathValidation.IsFiniteVector3

local function findAncestorDestructibleId(instance: Instance?): string?
	local current = instance
	while current and current ~= workspace do
		if current:IsA("Model") then
			if CollectionService:HasTag(current, DestructibleContract.Tag) then
				local structureId = current:GetAttribute(DestructibleContract.Attribute.StructureId)
				return if type(structureId) == "string" and structureId ~= ""
					then structureId
					else nil
			elseif CollectionService:HasTag(current, ModularDestructibleContract.Tag) then
				local modularId = current:GetAttribute(ModularDestructibleContract.Attribute.Id)
				return if type(modularId) == "string" and modularId ~= "" then modularId else nil
			end
		end
		current = current.Parent
	end
	return nil
end

function TurretPlacementService.new(
	turretActionRemote: RemoteEvent,
	roundService: any,
	economyService: any,
	turretService: any
)
	local self = setmetatable({}, TurretPlacementService)
	self._turretActionRemote = turretActionRemote
	self._roundService = roundService
	self._economyService = economyService
	self._turretService = turretService
	self._mineService = nil :: any
	self._runtimeFolder = nil :: Folder?
	self._sequence = 0
	self._connection = nil :: RBXScriptConnection?
	self._playerRemovingConn = nil :: RBXScriptConnection?
	self._rateLimiter = RateLimiter.new()
	return self
end

-- Mines come out of the same tray and are asked for in the same way.
function TurretPlacementService:SetMineService(mineService: any)
	self._mineService = mineService
end

function TurretPlacementService:_ensureRuntimeFolder(): Folder
	if self._runtimeFolder and self._runtimeFolder.Parent then
		return self._runtimeFolder
	end
	local existing = workspace:FindFirstChild("RuntimePlacedTurrets")
	if existing and existing:IsA("Folder") then
		self._runtimeFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "RuntimePlacedTurrets"
	folder.Parent = workspace
	self._runtimeFolder = folder
	return folder
end

function TurretPlacementService:_handlePlace(player: Player, payload: any)
	if
		self._roundService:GetPhase() ~= "Active"
		or not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
	then
		return
	end
	local archetype = payload.archetype
	local requestedPos = payload.position
	if archetype == MineRules.Archetype then
		if self._mineService then
			self._mineService:Place(player, requestedPos)
		end
		return
	end
	if not TurretDefinitions.Get(archetype) or not isFiniteVector3(requestedPos) then
		return
	end
	local cost = EconomyContract.GetPlacementCost(archetype)
	if not cost then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (requestedPos - root.Position).Magnitude > EconomyContract.MaxPlacementDistance + 8
	then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit =
		workspace:Raycast(requestedPos + Vector3.new(0, 14, 0), Vector3.new(0, -32, 0), params)
	if
		not hit
		or TurretPlacementRules.Problem(player, character, hit, { character } :: { Instance })
	then
		return
	end

	local supportStructureId = findAncestorDestructibleId(hit.Instance)
	if not self._economyService:TrySpend(player, cost) then
		return
	end

	self._sequence += 1
	local turretId = `placed_{string.lower(archetype)}_{self._sequence}`
	local gun = GunBody.New(archetype)
	gun.Name = `Placed_{archetype}_{self._sequence}`
	-- Stand it on the ground, facing the way its commander is looking.
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
	local position = hit.Position + Vector3.new(0, GunShape.PivotHeight, 0)
	gun:PivotTo(CFrame.lookAt(position, position + look))
	gun:SetAttribute(TurretContract.Attribute.Id, turretId)
	gun:SetAttribute(TurretContract.Attribute.OwnerTeam, PlayerRole.Human)
	gun:SetAttribute(TurretContract.Attribute.CaptureState, TurretContract.State.Owned)
	gun:SetAttribute(TurretContract.Attribute.CaptureTeam, PlayerRole.Human)
	gun:SetAttribute(TurretContract.Attribute.CaptureProgress, 1)
	gun:SetAttribute(TurretContract.Attribute.OwnerUserId, player.UserId)
	gun:SetAttribute(TurretContract.Attribute.Tier, 1)
	gun:SetAttribute(TurretContract.Attribute.IsRuntimePlaced, true)
	gun:SetAttribute(TurretContract.Attribute.SupportStructureId, supportStructureId or "")
	gun:SetAttribute(TurretContract.Attribute.PilotUserId, 0)
	gun.Parent = self:_ensureRuntimeFolder()
	CollectionService:AddTag(gun, TurretContract.Tag)
	self._roundService:RecordFeat(player, "Built")
end

function TurretPlacementService:_handleUpgrade(player: Player, payload: any)
	if self._roundService:GetPhase() ~= "Active" or not PlayerRole.IsHuman(player) then
		return
	end
	local turretId = payload.turretId
	if type(turretId) ~= "string" or turretId == "" or #turretId > 128 then
		return
	end
	self._turretService:TryUpgrade(turretId, player, self._economyService)
end

function TurretPlacementService:_handleTakeDown(player: Player, payload: any)
	local turretId = payload.turretId
	if
		self._roundService:GetPhase() ~= "Active"
		or not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
		or type(turretId) ~= "string"
		or #turretId > 128
	then
		return
	end
	self._turretService:TryTakeDown(turretId, player, self._economyService)
end

function TurretPlacementService:Start()
	self._connection = self._turretActionRemote.OnServerEvent:Connect(function(player, payload)
		if type(payload) ~= "table" or type(payload.action) ~= "string" then
			return
		end
		local action = payload.action
		if action == "place" then
			if self._rateLimiter:Allow(player, "place", 0.25) then
				self:_handlePlace(player, payload)
			end
		elseif action == "takeDown" then
			if self._rateLimiter:Allow(player, "takeDown", 0.25) then
				self:_handleTakeDown(player, payload)
			end
		elseif action == "upgrade" then
			if self._rateLimiter:Allow(player, "upgrade", 0.25) then
				self:_handleUpgrade(player, payload)
			end
		elseif action == "pilotAim" then
			if self._rateLimiter:Allow(player, "pilotAim", 0.06) then
				self._turretService:HandlePilotControl(player, payload)
			end
		elseif action == "pilotFire" then
			if self._rateLimiter:Allow(player, "pilotFire", 0.06) then
				self._turretService:HandlePilotControl(player, payload)
			end
		elseif action == "pilotExit" then
			if self._rateLimiter:Allow(player, "pilotExit", 0.15) then
				self._turretService:HandlePilotControl(player, payload)
			end
		end
	end)
	self._playerRemovingConn = Players.PlayerRemoving:Connect(function(player)
		self._rateLimiter:ClearPlayer(player)
	end)
end

function TurretPlacementService:ClearRuntimeTurrets()
	for _, tagged in CollectionService:GetTagged(TurretContract.Tag) do
		if
			tagged:IsA("Model")
			and tagged:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) == true
		then
			tagged:Destroy()
		end
	end
	if self._runtimeFolder then
		self._runtimeFolder:ClearAllChildren()
	end
end

function TurretPlacementService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._playerRemovingConn then
		self._playerRemovingConn:Disconnect()
		self._playerRemovingConn = nil
	end
	self._rateLimiter:ClearAll()
	if self._runtimeFolder then
		self._runtimeFolder:Destroy()
		self._runtimeFolder = nil
	end
end

return TurretPlacementService
