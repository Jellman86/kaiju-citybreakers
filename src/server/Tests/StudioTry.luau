--!strict

-- Shortcuts for trying things out in Studio, which is the only place this is loaded. In a
-- play test, from the command bar on the server's side:
--   game.ServerStorage.StudioTry:Invoke("grow")  food for the next evolution
--   game.ServerStorage.StudioTry:Invoke("tall")  puts your kaiju beside a tall building that
--     one smash brings down, with a gun behind it if there is one
--   game.ServerStorage.StudioTry:Invoke("core")  puts it at the nearest core, with the
--     power station gone and a fifth of the core left, so that its heart can be torn out
--   game.ServerStorage.StudioTry:Invoke("last")  the same, with every other city down
--   game.ServerStorage.StudioTry:Invoke("stand")  every city but the furthest one down, and
--     your kaiju left where it is: LAST STAND! comes five seconds later. In a round with one
--     city its shield goes instead, and it comes after seven
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Links = {
	cityCoreService: any,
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

local function breakDown(links: Links, structure: Model)
	links.destructionService:Damage(links.kaijuService:GetKaijuPlayer(), structure, 1e6, {
		attackType = "Smash",
		position = structure:GetPivot().Position,
	})
end

local function dropShield(links: Links, core: Model)
	for _, structure in CollectionService:GetTagged(DestructibleContract.Tag) do
		local id = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
		if
			structure:IsA("Model")
			and type(id) == "string"
			and string.sub(id, 1, 6) == "power_"
			and structure:GetAttribute("HomeCityId") == core:GetAttribute("HomeCityId")
		then
			breakDown(links, structure)
		end
	end
end

local function nearlyBroken(links: Links, kaiju: Model, isLast: boolean): string
	if GameMode.IsRuin() then
		return "There are no cores in Total Destruction."
	elseif CoreShield.IsYoung(KaijuGrowth.Level(kaiju)) then
		return 'It has to evolve first: "grow", and pick something.'
	end
	local from = kaiju:GetPivot().Position
	local cores = {} :: { Model }
	for _, core in CollectionService:GetTagged(CityCoreContract.Tag) do
		local state = core:GetAttribute(CityCoreContract.Attribute.CoreState)
		if core:IsA("Model") and state ~= nil and state ~= CityCoreContract.State.Destroyed then
			table.insert(cores, core)
		end
	end
	table.sort(cores, function(a, b)
		return (a:GetPivot().Position - from).Magnitude < (b:GetPivot().Position - from).Magnitude
	end)
	local core = cores[1]
	if not core then
		return "No core is standing."
	end
	if isLast then
		for index = 2, #cores do
			dropShield(links, cores[index])
			breakDown(links, cores[index])
		end
	end
	dropShield(links, core)
	local attribute = DestructibleContract.Attribute
	local most = core:GetAttribute(attribute.MaxHealth)
	if type(most) ~= "number" then
		return "That core has no health."
	end
	-- Twice, because a city may mend itself a little when it is hit.
	for _ = 1, 2 do
		core:SetAttribute(attribute.CurrentHealth, most * HeartRules.Share * 0.95)
		links.destructionService:Damage(nil, core, 0.01, {
			attackType = "Smash",
			position = core:GetPivot().Position,
		})
	end
	local _, size = core:GetBoundingBox()
	local base = core:GetPivot().Position
	standBefore(kaiju, base, base + core:GetPivot().LookVector, math.max(size.X, size.Z) / 2 + 18)
	return "RIP IT OUT!"
end

-- Everything that is still up in a city that has to come down whole.
local function flatten(links: Links, cityId: any)
	for _, structure in CollectionService:GetTagged(DestructibleContract.Tag) do
		if structure:IsA("Model") and structure:GetAttribute("HomeCityId") == cityId then
			breakDown(links, structure)
		end
	end
end

-- A round with one city: its shield goes, or in Total Destruction two thirds of all of it.
local function onlyCity(links: Links, core: Model): string
	if links.cityCoreService:GetActiveCityCount() ~= 1 then
		return "Only one city is left already."
	elseif not GameMode.IsRuin() then
		dropShield(links, core)
		return "The shield is down. LAST STAND! in seven seconds."
	end
	local cityId = core:GetAttribute("HomeCityId")
	for _, structure in CollectionService:GetTagged(DestructibleContract.Tag) do
		links.cityCoreService:SyncCoreHealth()
		if links.cityCoreService:IsLaidOpen(cityId, LastStandRules.RuinLeft) then
			break
		elseif structure:IsA("Model") and structure:GetAttribute("HomeCityId") == cityId then
			breakDown(links, structure)
		end
	end
	return "A third of the city is left. LAST STAND! in seven seconds."
end

local function lastStand(links: Links, kaiju: Model): string
	if CoreShield.IsYoung(KaijuGrowth.Level(kaiju)) then
		return 'It has to evolve first: "grow", and pick something.'
	end
	local from = kaiju:GetPivot().Position
	local cores = {} :: { Model }
	for _, core in CollectionService:GetTagged(CityCoreContract.Tag) do
		local state = core:GetAttribute(CityCoreContract.Attribute.CoreState)
		if core:IsA("Model") and state ~= nil and state ~= CityCoreContract.State.Destroyed then
			table.insert(cores, core)
		end
	end
	if #cores == 0 then
		return "No city is standing."
	elseif #cores == 1 then
		return onlyCity(links, cores[1])
	end
	table.sort(cores, function(a, b)
		return (a:GetPivot().Position - from).Magnitude > (b:GetPivot().Position - from).Magnitude
	end)
	for index = 2, #cores do
		if GameMode.IsRuin() then
			flatten(links, cores[index]:GetAttribute("HomeCityId"))
		else
			dropShield(links, cores[index])
			breakDown(links, cores[index])
		end
	end
	return "LAST STAND! in five seconds."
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
		elseif what == "core" or what == "last" then
			return nearlyBroken(links, kaiju, what == "last")
		elseif what == "stand" then
			return lastStand(links, kaiju)
		end
		return `There is no "{what}".`
	end
	try.Parent = ServerStorage
end

return StudioTry
