--!strict

-- The powers of an evolved kaiju that go off by themselves (EconomyContract.Evolutions):
-- what happens when something it flattened comes down, when it lands from a great height,
-- and when it is nearly beaten. The attacks an evolution changes are in CombatService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local STEP_SECONDS = 0.1
-- Its feet are this near the ground, or it is in the air.
local GROUND_STUDS = 9
local DOWN = Vector3.new(0, -900, 0)

export type Links = {
	roundService: any,
	economyService: any,
	kaijuService: any,
	combatService: any,
}

local PowerService = {}
PowerService.__index = PowerService

function PowerService.new(links: Links)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	return setmetatable({
		_links = links,
		_running = false,
		-- Counts rounds, so that nothing goes off in the one after.
		_round = 0,
		-- How many buildings back the one is that set off what is coming down now.
		_generation = 0,
		-- How many have gone off in the second that began then.
		_blasts = 0,
		_blastsSince = 0,
		_hasHadWind = false,
		_highest = 0,
		_stompedAt = -math.huge,
		_params = params,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, PowerService)
end

function PowerService:_isOn(): boolean
	return self._running == true and self._links.roundService:GetPhase() == "Active"
end

function PowerService:_has(growth: string): boolean
	return self._links.economyService:HasEvolution(growth) == true or RoundTwist.Gives(growth)
end

local function body(): (Model?, Humanoid?, BasePart?)
	local character = KaijuLocator.Character()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, humanoid, root
	end
	return nil, nil, nil
end

-- With several surprises at once a whole street could go off in one frame (RoundTwist).
function PowerService:_mayBlast(): boolean
	local now = os.clock()
	if now - self._blastsSince >= 1 then
		self._blastsSince, self._blasts = now, 0
	end
	self._blasts += 1
	return self._blasts <= RoundTwist.MostBlasts()
end

-- The kaiju, or something of its doing, has brought this down.
function PowerService:NoteCollapse(structure: Model)
	if not self:_isOn() then
		return
	end
	if self:_has(KaijuGrowth.Eater) then
		self._links.kaijuService:HealKaiju(KaijuGrowth.EaterShare)
	end
	local blast = KaijuGrowth.Blast
	local generation = self._generation
	if
		generation >= blast.generations
		or not self:_has(KaijuGrowth.Chain)
		or not RampageRules.GivesWay(
			structure:GetAttribute(DestructibleContract.Attribute.StructureId)
		)
		or not self:_mayBlast()
	then
		return
	end
	local position = structure:GetPivot().Position
	local round = self._round
	task.delay(blast.wait, function()
		local character = body()
		if not character or round ~= self._round or not self:_isOn() then
			return
		end
		self._generation = generation + 1
		local ok, problem = pcall(function()
			self._links.combatService:Blast(
				self._links.kaijuService:GetKaijuPlayer(),
				character,
				position
			)
		end)
		self._generation = 0
		if not ok then
			warn(`[PowerService] {problem}`)
		end
	end)
end

-- Whatever `run` brings down does not go off as well: a street that is crushed all at once
-- would otherwise take the next one with it.
function PowerService:Quietly(run: () -> ())
	local before = self._generation
	self._generation = KaijuGrowth.Blast.generations
	local ok, problem = pcall(run)
	self._generation = before
	if not ok then
		warn(`[PowerService] {problem}`)
	end
end

-- Comes down from as high as only this power takes it, or from as high as a bomb does.
function PowerService:_watchLanding(character: Model, humanoid: Humanoid, root: BasePart)
	self._params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, DOWN, self._params)
	if not hit then
		return
	end
	local height = hit.Distance - root.Size.Y / 2 - humanoid.HipHeight
	if height > GROUND_STUDS then
		self._highest = math.max(self._highest, height)
		return
	end
	local highest = self._highest
	self._highest = 0
	local now = os.clock()
	if
		highest >= KaijuGrowth.Stomp.from
		and now - self._stompedAt >= KaijuGrowth.Stomp.restSeconds
	then
		self._stompedAt = now
		self._links.combatService:Stomp(
			self._links.kaijuService:GetKaijuPlayer(),
			character,
			hit.Position
		)
	end
end

function PowerService:_step()
	local character, humanoid, root = body()
	if not character or not humanoid or not root then
		return
	end
	if self:_has(KaijuGrowth.Meteor) then
		self:_watchLanding(character, humanoid, root)
	end
	if
		not self._hasHadWind
		and humanoid.Health < humanoid.MaxHealth * KaijuGrowth.WindAt
		and self:_has(KaijuGrowth.Wind)
	then
		self._hasHadWind = true
		character:SetAttribute(KaijuGrowth.WindAttribute, workspace:GetServerTimeNow())
		self._links.kaijuService:HealKaiju(KaijuGrowth.WindHeal)
		self._links.kaijuService:Shelter()
		self._links.combatService:SecondWind(
			self._links.kaijuService:GetKaijuPlayer(),
			character,
			root
		)
	end
end

function PowerService:Begin()
	self:Clear()
	self._running = true
end

function PowerService:Clear()
	self._running = false
	self._round += 1
	self._generation = 0
	self._hasHadWind = false
	self._highest = 0
	self._stompedAt = -math.huge
end

function PowerService:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= STEP_SECONDS then
			self._clock = 0
			if self:_isOn() then
				self:_step()
			end
		end
	end)
end

function PowerService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
end

return PowerService
