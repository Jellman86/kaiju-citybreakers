--!strict

-- Stands for what is solid between the streets and the glass on the moon (CoverContract), and
-- takes it away when the kaiju treads on it. The parts are in the group that the walls of
-- small houses are in: people, vehicles, shots and sight stop at them, and a kaiju does not.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CoverContract = require(ReplicatedStorage.Shared.CoverContract)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.1
-- How long working out where they go may hold up everything else at a time.
local SLICE_SECONDS = 0.006

type Standing = { cover: MoonGrounds.Cover, parts: { BasePart }, isDown: boolean }

local MoonCoverService = {}
MoonCoverService.__index = MoonCoverService

function MoonCoverService.new()
	return setmetatable({
		_standing = {} :: { Standing },
		_folder = nil :: Folder?,
		_connection = nil :: RBXScriptConnection?,
		_clock = 0,
	}, MoonCoverService)
end

local function makePart(solid: MoonGrounds.Solid, name: string, parent: Instance): BasePart
	local part: BasePart
	if solid.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local made = Instance.new("Part")
		made.Shape = (Enum.PartType :: any)[solid.shape]
		part = made
	end
	part.Name = name
	part.Size = solid.size
	part.CFrame = solid.frame
	part.Transparency = 1
	part.Anchored = true
	part.CanTouch = false
	part.CastShadow = false
	part.CollisionGroup = PlayerRole.CollisionGroup.HumanScaleGeometry
	part.Parent = parent
	CollectionService:AddTag(part, CoverContract.Tag)
	return part
end

function MoonCoverService:_build(folder: Folder)
	local startedAt = os.clock()
	local function breathe()
		if os.clock() - startedAt > SLICE_SECONDS then
			task.wait()
			startedAt = os.clock()
		end
	end
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		for _, cover in MoonGrounds.CoversOf(city, breathe) do
			local parts = {} :: { BasePart }
			for _, solid in cover.solids do
				table.insert(parts, makePart(solid, cover.id, folder))
			end
			table.insert(self._standing, { cover = cover, parts = parts, isDown = false })
			breathe()
		end
	end
end

function MoonCoverService:_set(standing: Standing, isDown: boolean)
	if standing.isDown == isDown then
		return
	end
	standing.isDown = isDown
	for _, part in standing.parts do
		part.CanCollide = not isDown
		part.CanQuery = not isDown
	end
	if self._folder then
		self._folder:SetAttribute(standing.cover.id, if isDown then true else nil)
	end
end

-- Everything stands again.
function MoonCoverService:Reset()
	for _, standing in self._standing do
		self:_set(standing, false)
	end
end

function MoonCoverService:_step()
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return
	end
	local root, feet = GrabTarget.Root(kaiju)
	if not root or not WorldPlan.IsMoon(feet.X) then
		return
	end
	local scale = KaijuForm.Of(kaiju).scale
	for _, standing in self._standing do
		local cover = standing.cover
		if
			not standing.isDown
			and CoverContract.Treads(feet, scale, cover.at, cover.reach, cover.top)
		then
			self:_set(standing, true)
		end
	end
end

function MoonCoverService:Start()
	if self._connection then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = CoverContract.Folder
	folder.Parent = workspace
	self._folder = folder
	task.spawn(function()
		self:_build(folder)
	end)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= STEP_SECONDS then
			self._clock = 0
			self:_step()
		end
	end)
end

function MoonCoverService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

return MoonCoverService
