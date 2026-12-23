--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local Types = require(ReplicatedStorage.Shared.Types)

type CoreSnapshot = Types.CoreSnapshot
type DestructionState = Types.DestructionState
type CoreDestroyedCallback = (cityId: string, killerPlayer: Player?) -> ()
type CoreChangedCallback = () -> ()

type CoreRecord = {
	cityId: string,
	displayName: string,
	coreId: string,
	coreDisplayName: string,
	perk: string,
	ownerUserId: number,
	state: string,
	health: number,
	maxHealth: number,
	linkedStructure: Model?,
	linkedStructureId: string?,
	beacon: Part?,
	active: boolean,
}

local CityCoreService = {}
CityCoreService.__index = CityCoreService

local function findStructureById(structureId: string): Model?
	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		if
			instance:IsA("Model")
			and instance:GetAttribute(DestructibleContract.Attribute.StructureId) == structureId
		then
			return instance
		end
	end
	return nil
end

local function createBeacon(parent: Instance, position: Vector3, cityName: string): Part
	local beacon = Instance.new("Part")
	beacon.Name = `CityCoreBeacon_{cityName}`
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Size = Vector3.new(
		Config.CityCore.BeaconHeight,
		Config.CityCore.BeaconRadius,
		Config.CityCore.BeaconRadius
	)
	beacon.CFrame = CFrame.new(position + Vector3.new(0, Config.CityCore.BeaconHeight * 0.5, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	beacon.Color = Color3.fromRGB(64, 198, 255)
	beacon.Material = Enum.Material.Neon
	beacon.Transparency = 0.68
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanTouch = false
	beacon.CanQuery = false
	beacon.CastShadow = false
	beacon.Parent = parent

	local gui = Instance.new("BillboardGui")
	gui.Name = "CoreMarker"
	gui.Size = UDim2.fromOffset(180, 44)
	gui.StudsOffset = Vector3.new(0, Config.CityCore.BeaconHeight * 0.45, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 4000
	gui.Parent = beacon

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 15
	label.TextColor3 = Color3.fromRGB(130, 232, 255)
	label.Text = `CORE: {string.upper(cityName)}`
	label.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label

	return beacon
end

function CityCoreService.new(
	onCoreDestroyed: CoreDestroyedCallback,
	onCoreChanged: CoreChangedCallback
)
	local self = setmetatable({}, CityCoreService)
	self._onCoreDestroyed = onCoreDestroyed
	self._onCoreChanged = onCoreChanged
	self._cores = {} :: { [string]: CoreRecord }
	self._activeCityIds = {} :: { string }
	self._beaconFolder = nil :: Folder?
	self._isSoloAiCity = false
	return self
end

function CityCoreService:_clearBeacons()
	for _, record in self._cores do
		if record.beacon then
			record.beacon:Destroy()
			record.beacon = nil
		end
	end
	if self._beaconFolder then
		self._beaconFolder:Destroy()
		self._beaconFolder = nil
	end
end

function CityCoreService:_ensureBeaconFolder(): Folder
	if self._beaconFolder and self._beaconFolder.Parent then
		return self._beaconFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "CityCoreBeacons"
	folder.Parent = workspace
	self._beaconFolder = folder
	return folder
end

function CityCoreService:_syncStructureAttributes(record: CoreRecord)
	local structure = record.linkedStructure
	if not structure then
		return
	end
	structure:SetAttribute(CityCoreContract.Attribute.CityId, record.cityId)
	structure:SetAttribute(CityCoreContract.Attribute.DisplayName, record.displayName)
	structure:SetAttribute(CityCoreContract.Attribute.CoreId, record.coreId)
	structure:SetAttribute(CityCoreContract.Attribute.OwnerUserId, record.ownerUserId)
	structure:SetAttribute(CityCoreContract.Attribute.CorePerk, record.perk)
	structure:SetAttribute(CityCoreContract.Attribute.CoreState, record.state)
end

function CityCoreService:_updateBeacon(record: CoreRecord)
	local beacon = record.beacon
	if not beacon then
		return
	end
	if record.state == CityCoreContract.State.Destroyed then
		beacon.Color = Color3.fromRGB(235, 72, 62)
		beacon.Transparency = 0.92
		local marker = beacon:FindFirstChild("CoreMarker")
		if marker and marker:IsA("BillboardGui") then
			marker.Enabled = false
		end
	elseif record.state == CityCoreContract.State.Damaged then
		beacon.Color = Color3.fromRGB(255, 178, 56)
		beacon.Transparency = 0.56
	else
		beacon.Color = Color3.fromRGB(64, 198, 255)
		beacon.Transparency = 0.68
	end
end

function CityCoreService:ResetForRound(defenders: { Player }): { [string]: string }
	self:_clearBeacons()
	table.clear(self._cores)
	table.clear(self._activeCityIds)

	local assignedCities = {} :: { [string]: string }
	-- M1 vertical slice activates one city deterministically (Arc Power Plant),
	-- supporting solo Kaiju vs AI city (0 defenders) or host/guest testing in
	-- one city until M7 expands the full 4-city world.
	local activeCount = math.max(Config.Round.SoloAiCityCount, 1)
	self._isSoloAiCity = #defenders == 0

	for index = 1, activeCount do
		local def = CityCoreContract.CityOrder[index]
		if not def then
			break
		end
		local linked = findStructureById(def.fallbackStructureId)
		local ownerUserId = 0
		if defenders[index] then
			ownerUserId = defenders[index].UserId
		end
		local maxHealth = Config.CityCore.DefaultMaxHealth
		if linked then
			local attrMax = linked:GetAttribute(DestructibleContract.Attribute.MaxHealth)
			if type(attrMax) == "number" and attrMax > 0 then
				maxHealth = attrMax
			end
		end
		local record: CoreRecord = {
			cityId = def.cityId,
			displayName = def.displayName,
			coreId = def.coreId,
			coreDisplayName = def.coreDisplayName,
			perk = def.perk,
			ownerUserId = ownerUserId,
			state = CityCoreContract.State.Intact,
			health = maxHealth,
			maxHealth = maxHealth,
			linkedStructure = linked,
			linkedStructureId = if linked then def.fallbackStructureId else nil,
			beacon = nil,
			active = true,
		}
		if linked then
			record.beacon = createBeacon(
				self:_ensureBeaconFolder(),
				linked:GetPivot().Position,
				def.coreDisplayName
			)
		end
		self._cores[def.cityId] = record
		table.insert(self._activeCityIds, def.cityId)
		self:_syncStructureAttributes(record)
		self:_updateBeacon(record)
	end

	-- Map every defender to an active city (in M1 single-city mode, extra
	-- defenders share city #1 cleanly for host/guest testing).
	if #self._activeCityIds > 0 then
		for index, defender in defenders do
			local cityId = self._activeCityIds[math.min(index, #self._activeCityIds)]
			assignedCities[tostring(defender.UserId)] = cityId
		end
	end

	self._onCoreChanged()
	return assignedCities
end

function CityCoreService:HandleStructureState(
	player: Player?,
	structure: Model,
	newState: DestructionState
)
	local structureId = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
	if type(structureId) ~= "string" then
		return
	end
	for _, record in self._cores do
		if record.active and record.linkedStructureId == structureId then
			local currentHealth =
				structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
			if type(currentHealth) == "number" then
				record.health = math.max(0, currentHealth)
			end
			if newState == "Collapsed" and record.state ~= CityCoreContract.State.Destroyed then
				record.health = 0
				record.state = CityCoreContract.State.Destroyed
				self:_syncStructureAttributes(record)
				self:_updateBeacon(record)
				self._onCoreDestroyed(record.cityId, player)
				self._onCoreChanged()
			elseif newState == "Damaged" and record.state == CityCoreContract.State.Intact then
				record.state = CityCoreContract.State.Damaged
				self:_syncStructureAttributes(record)
				self:_updateBeacon(record)
				self._onCoreChanged()
			end
			return
		end
	end
end

function CityCoreService:SyncCoreHealth()
	local changed = false
	for _, record in self._cores do
		if
			record.active
			and record.linkedStructure
			and record.state ~= CityCoreContract.State.Destroyed
		then
			local current =
				record.linkedStructure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
			if type(current) == "number" and current ~= record.health then
				record.health = math.max(0, current)
				changed = true
			end
		end
	end
	if changed then
		self._onCoreChanged()
	end
end

function CityCoreService:HandleDefenderRemoved(player: Player)
	for _, record in self._cores do
		if record.ownerUserId == player.UserId then
			record.ownerUserId = 0
			self:_syncStructureAttributes(record)
		end
	end
	self._onCoreChanged()
end

function CityCoreService:IsSoloAiCity(): boolean
	return self._isSoloAiCity
end

function CityCoreService:GetActiveCityCount(): number
	return #self._activeCityIds
end

function CityCoreService:GetAliveCoreCount(): number
	local count = 0
	for _, record in self._cores do
		if record.active and record.state ~= CityCoreContract.State.Destroyed then
			count += 1
		end
	end
	return count
end

function CityCoreService:AreAllCoresDestroyed(): boolean
	if #self._activeCityIds == 0 then
		return false
	end
	return self:GetAliveCoreCount() == 0
end

function CityCoreService:GetSnapshots(): { CoreSnapshot }
	local snapshots = {} :: { CoreSnapshot }
	for _, cityId in self._activeCityIds do
		local record = self._cores[cityId]
		if record then
			table.insert(snapshots, {
				cityId = record.cityId,
				displayName = record.displayName,
				coreId = record.coreId,
				coreDisplayName = record.coreDisplayName,
				perk = record.perk,
				ownerUserId = record.ownerUserId,
				state = record.state,
				health = record.health,
				maxHealth = record.maxHealth,
				position = if record.linkedStructure
					then record.linkedStructure:GetPivot().Position
					else nil,
			})
		end
	end
	return snapshots
end

function CityCoreService:Start()
	-- Cores activate explicitly at round start via ResetForRound.
end

function CityCoreService:Stop()
	self:_clearBeacons()
	table.clear(self._cores)
	table.clear(self._activeCityIds)
end

return CityCoreService
