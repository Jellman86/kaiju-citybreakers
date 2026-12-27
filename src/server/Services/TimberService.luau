--!strict

-- Tall buildings go over away from the kaiju and land on whatever is there (TimberRules).
-- This picks the way as one gives in, waits for it to come down, and has it do its harm.
-- The buildings themselves only fall on the screens of the players (CityVisualController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ATTRIBUTE = TimberRules.Attribute

export type Links = {
	roundService: any,
	kaijuService: any,
	combatService: any,
	broodService: any,
	powerService: any,
}

local TimberService = {}
TimberService.__index = TimberService

function TimberService.new(links: Links)
	return setmetatable({
		_links = links,
		-- Counts rounds, so that nothing lands in the one after.
		_round = 0,
		_falling = 0,
		-- Only the ones tall enough, by the id of their plan.
		_tall = nil :: { [string]: WorldPlan.BuildingPlan }?,
	}, TimberService)
end

function TimberService:_plan(structure: Model): WorldPlan.BuildingPlan?
	local tall = self._tall
	if not tall then
		tall = {}
		for _, plan in WorldPlan.Get().buildings do
			if TimberRules.IsTall(plan.size) and RampageRules.GivesWay(plan.id) then
				tall[plan.id] = plan
			end
		end
		self._tall = tall
	end
	local id = structure:GetAttribute(CityState.BlueprintAttribute)
	return if type(id) == "string" then (tall :: any)[id] else nil
end

-- Asked just before something comes down: the way it goes over, or nothing if it is to go
-- straight down.
function TimberService:Fell(structure: Model, player: Player?): Vector3?
	local links = self._links
	local plan = self:_plan(structure)
	if
		not plan
		or self._falling >= TimberRules.MostAtOnce
		or links.roundService:GetPhase() ~= "Active"
		or links.combatService:IsNobodys()
		-- What its young gnaw through is not knocked over by anybody.
		or links.broodService:IsBiting()
		or (player and not PlayerRole.IsKaiju(player))
	then
		return nil
	end
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return nil
	end
	local stands = kaiju:GetPivot()
	local way = TimberRules.Way(stands.Position, plan.cframe.Position, stands.LookVector)
	local line = TimberRules.Line(plan.cframe, plan.size, way)
	local round = self._round
	self._falling += 1
	task.delay(TimberRules.Seconds(plan.size.Y), function()
		if round ~= self._round then
			return
		end
		self._falling -= 1
		if links.roundService:GetPhase() == "Active" then
			self:_land(line)
		end
	end)
	return way
end

function TimberService:_land(line: TimberRules.Line)
	local links = self._links
	local player: Player? = links.kaijuService:GetKaijuPlayer()
	links.powerService:Quietly(function()
		-- In Total Destruction a house that falls hurts the ones beside it already
		-- (CityRuin), and doing it twice would flatten a city for half the work.
		local crushed = links.combatService:Crush(player, line, GameMode.IsRuin())
		local what, number = TimberRules.Best(crushed)
		if player and player.Parent and number > 0 then
			player:SetAttribute(ATTRIBUTE.What, what)
			player:SetAttribute(ATTRIBUTE.Number, number)
			local count = player:GetAttribute(ATTRIBUTE.Count)
			player:SetAttribute(ATTRIBUTE.Count, (if type(count) == "number" then count else 0) + 1)
		end
	end)
end

-- Nothing that is still on its way down does any harm.
function TimberService:Clear()
	self._round += 1
	self._falling = 0
end

return TimberService
