--!strict

-- The units a commander can buy from a captured factory, what each tier of that
-- factory adds, and the one order they all follow. The client uses the same rules
-- to grey out a button that the server uses to refuse a purchase.
-- Every price and number here is provisional until people have played with it.
local UnitContract = {}

UnitContract.RemoteName = "UnitAction"

export type Definition = {
	id: string,
	label: string,
	-- What it is called on the sea floor, when that is something else.
	deepLabel: string?,
	-- And on the moon.
	moonLabel: string?,
	role: string,
	deepRole: string?,
	moonRole: string?,
	archetype: "Tank" | "Helicopter",
	tier: number,
	cost: number,
	-- Most of this kind alive at one factory.
	limit: number,
	health: number,
	speed: number,
	-- How far it can see the kaiju from.
	sight: number,
	range: number,
	damage: number,
	fireInterval: number,
	scale: number,
}

UnitContract.Order = table.freeze({ Defend = "Defend", Strike = "Strike" })
UnitContract.OrderAttribute = "UnitOrder"

UnitContract.Action = table.freeze({
	Buy = "buy",
	Upgrade = "upgrade",
	Order = "order",
	Depot = "depot",
	-- Get into a unit, buying it first if none of that kind is free.
	Ride = "ride",
	Weapon = "weapon",
})

-- One entry per city in ReplicatedStorage, named after the city. The factory
-- itself may be too far away to be streamed to the commander giving the orders.
UnitContract.ShopsName = "FactoryShops"
UnitContract.ShopAttribute = table.freeze({
	Open = "Open",
	Destroyed = "Destroyed",
	Tier = "Tier",
	Units = "Units",
	Position = "Position",
	-- Where to stand to buy things, and to get into them.
	Console = "Console",
	Station = "Station",
	-- Followed by the unit's id.
	CountPrefix = "Count",
	-- The same, but only those a commander could climb into now.
	FreePrefix = "Free",
})

-- Written on each vehicle.
UnitContract.VehicleAttribute = table.freeze({
	Unit = "UnitKind",
	Owner = "UnitOwnerUserId",
})

-- The two consoles in every factory yard. Buying is done standing at one of them,
-- which leaves the city to look after itself for a moment.
UnitContract.ConsoleTag = "FactoryConsole"
UnitContract.ConsolePage = "ConsolePage"
UnitContract.Page = table.freeze({ Units = "Units", Drive = "Drive", Gear = "Gear" })
UnitContract.ConsoleReach = 16
-- The server allows for the player having moved while the request was on its way.
UnitContract.ConsoleGrace = 14

UnitContract.MaxTier = 3
UnitContract.Capacity = table.freeze({ 3, 5, 7 })
UnitContract.UpgradeCost = table.freeze({ [2] = 160, [3] = 280 })
-- What it costs to build units from the ruins of a fallen factory. The kaiju has
-- still taken the tiers, the orders and the time.
UnitContract.DepotCost = 200
UnitContract.DepotSeconds = 8
-- Units built at a tier 3 factory are tougher.
UnitContract.TierHealth = table.freeze({ 1, 1, 1.4 })
-- Points paid to the owner for damage done by a unit nobody is driving. Lower
-- than a commander's own shots, so sending units is help, not a second income.
UnitContract.DamagePointShare = 0.2
-- The share of its damage that a vehicle does to the kaiju, by what the factory had to be to
-- build it, whoever is at the wheel. Against its young each does all of it.
UnitContract.KaijuShare = table.freeze({ 0.62, 0.74, 0.86 })
-- What a gunship's rounds do to the kaiju's walk. Several do not add up.
UnitContract.GunshipSlow = 0.8
UnitContract.GunshipSlowSeconds = 1.4

UnitContract.Units = table.freeze({
	Scout = table.freeze({
		id = "Scout",
		label = "Scout drone",
		deepLabel = "Sea drone",
		role = "Finds the kaiju and follows it",
		archetype = "Helicopter",
		tier = 1,
		cost = 40,
		limit = 2,
		health = 60,
		speed = 78,
		sight = 480,
		range = 0,
		damage = 0,
		fireInterval = 1,
		scale = 1,
	}),
	Tank = table.freeze({
		id = "Tank",
		label = "Tank",
		role = "Guards your city. 3x stronger if you drive it",
		archetype = "Tank",
		tier = 1,
		cost = 90,
		limit = 6,
		health = 180,
		speed = 34,
		sight = 280,
		range = 240,
		damage = 34,
		fireInterval = 2.4,
		scale = 1,
	}),
	Gunship = table.freeze({
		id = "Gunship",
		label = "Gunship",
		deepLabel = "Attack sub",
		role = "Slows the kaiju. You can fly it",
		deepRole = "Slows the kaiju. You can drive it",
		moonLabel = "Tether gunship",
		moonRole = "Its cable stops the kaiju leaping",
		archetype = "Helicopter",
		tier = 2,
		cost = 130,
		limit = 3,
		health = 100,
		speed = 56,
		sight = 320,
		range = 210,
		damage = 4,
		fireInterval = 0.42,
		scale = 1,
	}),
	SiegeTank = table.freeze({
		id = "SiegeTank",
		label = "Siege tank",
		role = "Slow and tough. 3x stronger if you drive it",
		archetype = "Tank",
		tier = 3,
		cost = 210,
		limit = 1,
		health = 420,
		speed = 26,
		sight = 320,
		range = 300,
		damage = 100,
		fireInterval = 4.5,
		scale = 1.35,
	}),
} :: { [string]: Definition })

-- What a commander can get into themselves, in the order the station lists them.
UnitContract.Rides = table.freeze({ "Tank", "Gunship", "SiegeTank" })

UnitContract.Shelf = table.freeze({ "Scout", "Tank", "Gunship", "SiegeTank" })

function UnitContract.Get(id: any): Definition?
	if type(id) ~= "string" then
		return nil
	end
	return (UnitContract.Units :: { [string]: Definition })[id]
end

-- What one shot of this vehicle is worth against the kaiju.
function UnitContract.KaijuDamage(unit: Definition): number
	return unit.damage * (UnitContract.KaijuShare[unit.tier] or 1)
end

export type FactoryState = {
	tier: number,
	units: number,
	-- How many of the kind being asked about.
	ofKind: number,
}

-- What a unit is called and what it is for depend on the map (MapRoster).
function UnitContract.Role(unit: Definition, mapId: string): string
	local own = if mapId == "deep"
		then unit.deepRole
		elseif mapId == "moon" then unit.moonRole
		else nil
	return own or unit.role
end

function UnitContract.Label(unit: Definition, mapId: string): string
	local own = if mapId == "deep"
		then unit.deepLabel
		elseif mapId == "moon" then unit.moonLabel
		else nil
	return own or unit.label
end

-- Why this unit cannot be bought now, or nil when it can.
function UnitContract.BuyProblem(unit: Definition, factory: FactoryState, points: number): string?
	if factory.tier < unit.tier then
		return `NEEDS TIER {unit.tier}`
	elseif factory.ofKind >= unit.limit then
		return if unit.limit == 1 then "ALREADY OUT" else `LIMIT {unit.limit}`
	elseif factory.units >= UnitContract.Capacity[factory.tier] then
		return "FACTORY FULL"
	elseif points < unit.cost then
		return `NEED {unit.cost - points} MORE`
	end
	return nil
end

function UnitContract.UpgradeProblem(tier: number, points: number): string?
	local cost = UnitContract.UpgradeCost[tier + 1]
	if not cost then
		return "TOP TIER"
	elseif points < cost then
		return `NEED {cost - points} MORE`
	end
	return nil
end

function UnitContract.DepotProblem(points: number): string?
	return if points < UnitContract.DepotCost
		then `NEED {UnitContract.DepotCost - points} MORE`
		else nil
end

return table.freeze(UnitContract)
