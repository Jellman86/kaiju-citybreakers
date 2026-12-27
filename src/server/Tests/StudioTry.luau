--!strict

-- Shortcuts for trying things out in Studio, which is the only place this is loaded. In a
-- play test, from the command bar on the server's side:
--   game.ServerStorage.StudioTry:Invoke("grow")  food for the next evolution
--   game.ServerStorage.StudioTry:Invoke("tall")  puts your kaiju beside a tall building that
--     one smash brings down, with a gun behind it if there is one
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Links = {
	kaijuService: any,
	economyService: any,
	destructionService: any,
}

local StudioTry = {}

local FLAT = Vector3.new(1, 0, 1)

local function healthOf(structure: Instance): number
	local health = structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
	return if type(health) == "number" then health else 0
end

-- `beyond` is on the other side of it from the kaiju.
local function standBefore(kaiju: Model, base: Vector3, beyond: Vector3, room: number)
	local way = (beyond - base) * FLAT
	local at = base - (if way.Magnitude > 1 then way.Unit else Vector3.zAxis) * room
	local height = kaiju:GetPivot().Position.Y
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local ground = workspace:Raycast(at + Vector3.new(0, 300, 0), Vector3.new(0, -800, 0), params)
	local eye = Vector3.new(at.X, (if ground then ground.Position.Y else height) + 60, at.Z)
	kaiju:PivotTo(CFrame.lookAt(eye, Vector3.new(base.X, eye.Y, base.Z)))
end

local function tall(links: Links, kaiju: Model): string
	local plans = {} :: { [string]: WorldPlan.BuildingPlan }
	for _, plan in WorldPlan.Get().buildings do
		if TimberRules.IsTall(plan.size) and RampageRules.GivesWay(plan.id) then
			plans[plan.id] = plan
		end
	end
	local from = kaiju:GetPivot().Position
	local best: Model?, bestPlan: WorldPlan.BuildingPlan?, victim: Vector3? = nil, nil, nil
	local nearest = math.huge
	for _, structure in CollectionService:GetTagged(DestructibleContract.Tag) do
		local id = structure:GetAttribute(CityState.BlueprintAttribute)
		local plan = if type(id) == "string" then plans[id] else nil
		if not plan or not structure:IsA("Model") or healthOf(structure) <= 0 then
			continue
		end
		local base = plan.cframe.Position
		local away = ((base - from) * FLAT).Magnitude
		local under: Vector3? = nil
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			local health = turret:GetAttribute(TurretContract.Attribute.Health)
			if turret:IsA("Model") and type(health) == "number" and health > 0 then
				local at = turret:GetPivot().Position
				local line = TimberRules.Line(
					plan.cframe,
					plan.size,
					TimberRules.Way(base, at, Vector3.zAxis)
				)
				if TimberRules.Along(line, at) then
					under = at
					break
				end
			end
		end
		-- One with nothing under it will do if there is no other.
		local score = away + (if under then 0 else 100000)
		if score < nearest then
			best, bestPlan, victim, nearest = structure, plan, under, score
		end
	end
	if not best or not bestPlan then
		return "There is no tall building left."
	end
	local base = bestPlan.cframe.Position
	local reach = math.max(bestPlan.size.X, bestPlan.size.Z) / 2
	standBefore(kaiju, base, victim or base + bestPlan.cframe.LookVector, reach + 24)
	links.destructionService:Damage(nil, best, healthOf(best) - 1, {
		attackType = "Smash",
		position = base,
	})
	return if victim
		then "Smash it: there is a gun behind it."
		else "Smash it. No gun stands within reach of a tall building."
end

function StudioTry.Start(links: Links)
	local try = Instance.new("BindableFunction")
	try.Name = "StudioTry"
	try.OnInvoke = function(what: any): string
		local kaiju = KaijuLocator.Character()
		if what == "grow" then
			links.economyService:AwardBioEnergy(
				links.kaijuService:GetKaijuPlayer(),
				EconomyContract.EvolutionThresholds[#EconomyContract.EvolutionThresholds],
				"Food"
			)
			return "Fed."
		elseif not kaiju then
			return "There is no kaiju."
		elseif what == "tall" then
			return tall(links, kaiju)
		end
		return `There is no "{what}".`
	end
	try.Parent = ServerStorage
end

return StudioTry
