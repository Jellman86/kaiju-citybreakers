--!strict

-- Draws what is different about each round (RoundTwist) and does the parts of it that are
-- nobody else's work: the start that HEAD START gives, and the rocks of METEOR SHOWER.
-- The rest asks RoundTwist for itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ROCK = RoundTwist.Rock
local STEP_SECONDS = 0.5
local TRIES = 16
local FLAT = Vector3.new(1, 0, 1)
-- From above anything there is, to below the lowest valley.
local ABOVE = Vector3.new(0, 500, 0)
local DOWN = Vector3.new(0, -1100, 0)

export type Links = {
	roundService: any,
	economyService: any,
	kaijuService: any,
	combatService: any,
	cityCoreService: any,
	supplyDropService: any,
}

local TwistService = {}
TwistService.__index = TwistService

function TwistService.new(links: Links)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = false
	return setmetatable({
		_links = links,
		_running = false,
		_random = Random.new(),
		_params = params,
		_drawn = {} :: { [string]: number },
		_last = nil :: string?,
		-- Of the round that is being got ready, in case it is drawn again.
		_round = 0,
		_before = nil :: string?,
		_hasGiven = false,
		_nextRockAt = 0,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, TwistService)
end

-- Before a round, with everybody who is in it. Somebody leaving can have it drawn again,
-- and then only what no longer fits is changed.
function TwistService:Draw(round: number, map: string, players: { Player })
	local veterans = 0
	for _, player in players do
		if self._links.roundService:HasPlayed(player) then
			veterans += 1
		end
	end
	if round == self._round then
		local twist = RoundTwist.InPlay()
		if twist then
			self._drawn[twist.id] = math.max(0, (self._drawn[twist.id] or 0) - 1)
		end
		self._last = self._before
	end
	self._round, self._before = round, self._last
	local twist: RoundTwist.Twist? = nil
	if ReplicatedStorage:GetAttribute(RoundTwist.OffAttribute) ~= true then
		twist = RoundTwist.Draw({
			map = map,
			players = #players,
			veterans = veterans,
			last = self._last,
			drawn = self._drawn,
			pick = function(count)
				return self._random:NextInteger(1, count)
			end,
		})
	end
	if twist then
		self._drawn[twist.id] = (self._drawn[twist.id] or 0) + 1
		self._last = twist.id
	end
	RoundTwist.SetInPlay(twist)
end

function TwistService:_giveHeadStart()
	local links = self._links
	links.economyService:AwardBioEnergy(
		links.kaijuService:GetKaijuPlayer(),
		EconomyContract.EvolutionThresholds[1],
		"Food"
	)
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			links.economyService:AwardPoints(player, RoundTwist.StartPoints)
		end
	end
end

local function rootOf(character: Model?): BasePart?
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

function TwistService:_isClear(at: Vector3): boolean
	for _, core in self._links.cityCoreService:GetSnapshots() do
		local power = core.power
		if
			((core.position - at) * FLAT).Magnitude < ROCK.clearOfCore
			or (power and ((power.position - at) * FLAT).Magnitude < ROCK.clearOfCore)
		then
			return false
		end
	end
	return true
end

-- Somewhere near them that can be walked to: on a street in a city, and on dry ground.
function TwistService:_findSpot(near: Vector3): Vector3?
	for _ = 1, TRIES do
		local angle = self._random:NextNumber(0, math.pi * 2)
		local away = self._random:NextNumber(ROCK.nearest, ROCK.furthest)
		local at = near + Vector3.new(math.cos(angle), 0, math.sin(angle)) * away
		local city = WorldPlan.CityAt(at)
		if city then
			-- Glass overhead.
			if WorldPlan.HasDomes(WorldPlan.RegionAt(at.X)) then
				continue
			end
			local best, nearest = nil :: Vector3?, math.huge
			for _, street in WorldPlan.Get().streets do
				if street.cityId == city.cityId then
					local spot = CarryRules.OnStreet(street, at)
					local distance = ((spot - at) * FLAT).Magnitude
					if distance < nearest then
						best, nearest = spot, distance
					end
				end
			end
			at = best or at
		end
		local hit = Workspace:Raycast(at * FLAT + ABOVE, DOWN, self._params)
		if hit and hit.Material ~= Enum.Material.Water and self:_isClear(hit.Position) then
			return hit.Position
		end
	end
	return nil
end

-- What it does to whatever is there. The kaiju is not spared.
function TwistService:_land(at: Vector3)
	local character = KaijuLocator.Character()
	local root = rootOf(character)
	if not self._running or not character or not root then
		return
	end
	self._links.combatService:Blast(self._links.kaijuService:GetKaijuPlayer(), character, at)
	if ((root.Position - at) * FLAT).Magnitude < ROCK.kaijuRadius then
		local humanoid = character:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid:TakeDamage(ROCK.kaijuDamage)
	end
end

function TwistService:_drop(near: Vector3)
	local supplies = self._links.supplyDropService
	local spot = if supplies:CountRocks() < ROCK.mostAtOnce then self:_findSpot(near) else nil
	if spot then
		supplies:DropRock(spot, function()
			self:_land(spot)
		end)
	end
end

-- One where the kaiju is, and one for a commander who is out there.
function TwistService:_shower()
	local kaiju = rootOf(KaijuLocator.Character())
	if kaiju then
		self:_drop(kaiju.Position)
	end
	local commanders = {} :: { Vector3 }
	for _, player in Players:GetPlayers() do
		local root = if PlayerRole.IsHuman(player) then rootOf(player.Character) else nil
		if root then
			table.insert(commanders, root.Position)
		end
	end
	if #commanders > 0 then
		self:_drop(commanders[self._random:NextInteger(1, #commanders)])
	end
end

function TwistService:_step()
	if RoundTwist.Is(RoundTwist.HeadStart) and not self._hasGiven then
		self._hasGiven = true
		self:_giveHeadStart()
	elseif RoundTwist.Is(RoundTwist.Meteors) and os.clock() >= self._nextRockAt then
		self._nextRockAt = os.clock() + ROCK.everySeconds
		self:_shower()
	end
end

function TwistService:Begin()
	self._running = true
	self._hasGiven = false
	self._nextRockAt = os.clock() + ROCK.firstSeconds
end

function TwistService:Clear()
	self._running = false
	RoundTwist.SetInPlay(nil)
end

function TwistService:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= STEP_SECONDS then
			self._clock = 0
			if self._running and self._links.roundService:GetPhase() == "Active" then
				self:_step()
			end
		end
	end)
end

function TwistService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
end

return TwistService
