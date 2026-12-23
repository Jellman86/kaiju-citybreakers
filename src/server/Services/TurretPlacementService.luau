--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local Seating = require(ReplicatedStorage.Shared.World.Seating)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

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

local function isInvalidPlacementSurface(instance: Instance): boolean
	local current: Instance? = instance
	while current and current ~= workspace do
		if current:IsA("Model") then
			if
				current:FindFirstChildOfClass("Humanoid") ~= nil
				or CollectionService:HasTag(current, VehicleContract.Tag)
				or CollectionService:HasTag(current, TurretContract.Tag)
			then
				return true
			end
		end
		current = current.Parent
	end
	return false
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
	self._templates = {} :: { [string]: Model }
	self._runtimeFolder = nil :: Folder?
	self._sequence = 0
	self._connection = nil :: RBXScriptConnection?
	self._playerRemovingConn = nil :: RBXScriptConnection?
	self._rateLimiter = RateLimiter.new()
	return self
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

function TurretPlacementService:_captureTemplates()
	table.clear(self._templates)
	for _, tagged in CollectionService:GetTagged(TurretContract.Tag) do
		if
			tagged:IsA("Model")
			and tagged:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) ~= true
		then
			local archetype = tagged:GetAttribute(TurretContract.Attribute.Archetype)
			if type(archetype) == "string" and not self._templates[archetype] then
				local clone = tagged:Clone()
				CollectionService:RemoveTag(clone, TurretContract.Tag)
				-- Remove runtime prompts from template clone.
				for _, descendant in clone:GetDescendants() do
					if descendant:IsA("ProximityPrompt") then
						descendant:Destroy()
					end
				end
				self._templates[archetype] = clone
			end
		end
	end
end

function TurretPlacementService:_isTooCloseToOtherTurret(position: Vector3): boolean
	for _, tagged in CollectionService:GetTagged(TurretContract.Tag) do
		if tagged:IsA("Model") then
			if
				(tagged:GetPivot().Position - position).Magnitude < EconomyContract.MinTurretSpacing
			then
				return true
			end
		end
	end
	return false
end

function TurretPlacementService:_countOwned(player: Player): number
	local count = 0
	for _, tagged in CollectionService:GetTagged(TurretContract.Tag) do
		if
			tagged:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) == true
			and tagged:GetAttribute(TurretContract.Attribute.OwnerUserId) == player.UserId
			and tagged:GetAttribute(TurretContract.Attribute.CaptureState)
				~= TurretContract.State.Destroyed
		then
			count += 1
		end
	end
	return count
end

function TurretPlacementService:_handlePlace(player: Player, payload: any)
	if self._roundService:GetPhase() ~= "Active" or not PlayerRole.IsHuman(player) then
		return
	end
	local archetype = payload.archetype
	local requestedPos = payload.position
	if not TurretDefinitions.Get(archetype) or not isFiniteVector3(requestedPos) then
		return
	end
	local cost = EconomyContract.GetPlacementCost(archetype)
	if not cost then
		return
	end
	if self._turretService:GetRegisteredCount() >= Config.Turrets.MaximumActive then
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
		or hit.Normal.Y < EconomyContract.MinPlacementNormalY
		or isInvalidPlacementSurface(hit.Instance)
	then
		return
	end
	if self:_isTooCloseToOtherTurret(hit.Position) then
		return
	end
	if self:_countOwned(player) >= Config.Turrets.MaximumPlacedPerPlayer then
		return
	end
	if Config.World.LivingIsland then
		-- Guns belong to the city their commander is assigned to defend.
		local city = WorldPlan.CityAt(hit.Position)
		if not city or city.cityId ~= player:GetAttribute("AssignedCityId") then
			return
		end
	end

	local supportStructureId = findAncestorDestructibleId(hit.Instance)
	local template = self._templates[archetype]
	if not template then
		return
	end
	if not self._economyService:TrySpend(player, cost) then
		return
	end

	self._sequence += 1
	local turretId = `placed_{string.lower(archetype)}_{self._sequence}`
	local clone = template:Clone()
	clone.Name = `Placed_{archetype}_{self._sequence}`
	-- Stand it on the ground, facing the way its commander is looking.
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
	local position = hit.Position + Vector3.new(0, Seating.PivotHeight(clone), 0)
	clone:PivotTo(CFrame.lookAt(position, position - look))
	clone:SetAttribute(TurretContract.Attribute.Id, turretId)
	clone:SetAttribute(TurretContract.Attribute.Archetype, archetype)
	clone:SetAttribute(TurretContract.Attribute.OwnerTeam, PlayerRole.Human)
	clone:SetAttribute(TurretContract.Attribute.CaptureState, TurretContract.State.Owned)
	clone:SetAttribute(TurretContract.Attribute.CaptureTeam, PlayerRole.Human)
	clone:SetAttribute(TurretContract.Attribute.CaptureProgress, 1)
	clone:SetAttribute(TurretContract.Attribute.OwnerUserId, player.UserId)
	clone:SetAttribute(TurretContract.Attribute.Tier, 1)
	clone:SetAttribute(TurretContract.Attribute.IsRuntimePlaced, true)
	clone:SetAttribute(TurretContract.Attribute.SupportStructureId, supportStructureId or "")
	clone:SetAttribute(TurretContract.Attribute.PilotUserId, 0)
	clone.Parent = self:_ensureRuntimeFolder()
	CollectionService:AddTag(clone, TurretContract.Tag)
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

function TurretPlacementService:Start()
	self:_captureTemplates()
	self._connection = self._turretActionRemote.OnServerEvent:Connect(function(player, payload)
		if type(payload) ~= "table" or type(payload.action) ~= "string" then
			return
		end
		local action = payload.action
		if action == "place" then
			if self._rateLimiter:Allow(player, "place", 0.25) then
				self:_handlePlace(player, payload)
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
	for _, template in self._templates do
		template:Destroy()
	end
	table.clear(self._templates)
	if self._runtimeFolder then
		self._runtimeFolder:Destroy()
		self._runtimeFolder = nil
	end
end

return TurretPlacementService
