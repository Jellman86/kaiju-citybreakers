--!strict

-- What a kaiju's roar does to everything round it (RoarRules), whether a player or the
-- computer lets it out. CombatService says when there is one; this remembers whether it comes
-- after something to be proud of.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)

export type Links = {
	roundService: any,
	kaijuService: any,
	combatService: any,
	rampageService: any,
	factoryService: any,
	enemyService: any,
	broodService: any,
}

local RoarService = {}
RoarService.__index = RoarService

function RoarService.new(links: Links)
	return setmetatable({
		_links = links,
		_beatenAt = -math.huge,
		_connection = nil :: RBXScriptConnection?,
	}, RoarService)
end

-- A building, a commander or a core has gone down, and it was the kaiju's doing.
function RoarService:NoteBeaten()
	self._beatenAt = os.clock()
end

-- Says whether a commander who went down was the kaiju's.
function RoarService:NoteCommander(character: Model): boolean
	local struckAt = character:GetAttribute(RampageRules.StruckAttribute)
	if type(struckAt) ~= "number" then
		return false
	end
	local isIts =
		RampageRules.IsTrophy(Config.Rampage.Trophy, workspace:GetServerTimeNow() - struckAt, 0)
	if isIts then
		self:NoteBeaten()
	end
	return isIts
end

-- Everything there is to feel of it. Says whether it was a victory roar.
function RoarService:Roar(character: Model, root: BasePart): boolean
	local links = self._links
	local at = root.Position
	links.factoryService:Flinch(at, RoarRules.Reach, RoarRules.FlinchSeconds)
	links.enemyService:Flinch(character, root, RoarRules.Reach, RoarRules.FlinchSeconds)
	links.broodService:Hurry(at, RoarRules.PackReach, RoarRules.PackSeconds)
	links.roundService:RecordFeat(links.kaijuService:GetKaijuPlayer(), "Roars")
	if not RoarRules.IsVictory(self._beatenAt, os.clock()) then
		return false
	end
	-- One roar for each.
	self._beatenAt = -math.huge
	links.rampageService:NoteVictoryRoar()
	return true
end

function RoarService:Clear()
	self._beatenAt = -math.huge
end

function RoarService:_try(how: any)
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character and root and root:IsA("BasePart") then
		if how == RoarRules.Victory then
			self:NoteBeaten()
		end
		self._links.combatService:Bellow(self._links.kaijuService:GetKaijuPlayer(), character, root)
	end
end

function RoarService:Start()
	if RunService:IsStudio() then
		self._connection = ServerStorage:GetAttributeChangedSignal(RoarRules.TryAttribute)
			:Connect(function()
				local how = ServerStorage:GetAttribute(RoarRules.TryAttribute)
				if how then
					ServerStorage:SetAttribute(RoarRules.TryAttribute, nil)
					self:_try(how)
				end
			end)
	end
end

function RoarService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

return RoarService
