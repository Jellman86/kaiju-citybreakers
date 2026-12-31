--!strict

local CityCoreContract = {}

CityCoreContract.Tag = "CityCore"

CityCoreContract.Attribute = table.freeze({
	CityId = "CityId",
	DisplayName = "CityDisplayName",
	CoreId = "CoreId",
	OwnerUserId = "OwnerUserId",
	CorePerk = "CorePerk",
	MaxHealth = "MaxHealth",
	CurrentHealth = "CurrentHealth",
	CoreState = "CoreState",
	LinkedStructureId = "LinkedStructureId",
})

CityCoreContract.State = table.freeze({
	Intact = "Intact",
	Damaged = "Damaged",
	Destroyed = "Destroyed",
})

CityCoreContract.Perk = table.freeze({
	TurretOvercharge = "TurretOvercharge",
	EconomyBoost = "EconomyBoost",
	AirSortieBoost = "AirSortieBoost",
	AegisShield = "AegisShield",
})

-- What each city's core does for its defenders, in words a player can use.
CityCoreContract.PerkLabel = table.freeze({
	[CityCoreContract.Perk.TurretOvercharge] = "While it stands, guns fire 20% faster",
	[CityCoreContract.Perk.EconomyBoost] = "While it stands, cities pay 35% more points",
	[CityCoreContract.Perk.AirSortieBoost] = "While it stands, vehicles are 25% tougher and free ones return 2x faster",
	[CityCoreContract.Perk.AegisShield] = "While it stands, cities heal a bit when hit",
} :: { [string]: string })

-- The same on a small card.
CityCoreContract.PerkShort = table.freeze({
	[CityCoreContract.Perk.TurretOvercharge] = "All guns fire 20% faster",
	[CityCoreContract.Perk.EconomyBoost] = "All cities earn 35% more points",
	[CityCoreContract.Perk.AirSortieBoost] = "All vehicles are 25% tougher",
	[CityCoreContract.Perk.AegisShield] = "All cities heal a bit when hit",
} :: { [string]: string })

CityCoreContract.ToughVehicles = 1.25

export type CityDefinition = {
	cityId: string,
	-- The id of its map.
	map: string,
	displayName: string,
	coreId: string,
	coreDisplayName: string,
	perk: string,
	fallbackStructureId: string,
}

CityCoreContract.CityOrder = table.freeze({
	table.freeze({
		cityId = "ArcPowerPlant",
		map = "island",
		displayName = "Arc Power Plant",
		coreId = "arc_grid_reactor",
		coreDisplayName = "Grid Reactor Core",
		perk = CityCoreContract.Perk.TurretOvercharge,
		fallbackStructureId = "core_ArcPowerPlant",
	}),
	table.freeze({
		cityId = "CentralCity",
		map = "island",
		displayName = "Central City",
		coreId = "central_command_spire",
		coreDisplayName = "Command Spire",
		perk = CityCoreContract.Perk.EconomyBoost,
		fallbackStructureId = "core_CentralCity",
	}),
	table.freeze({
		cityId = "AzureHarbour",
		map = "island",
		displayName = "Azure Harbour",
		coreId = "azure_aero_hangar",
		coreDisplayName = "Aero-Naval Hangar",
		perk = CityCoreContract.Perk.AirSortieBoost,
		fallbackStructureId = "core_AzureHarbour",
	}),
	table.freeze({
		cityId = "TitanFortress",
		map = "island",
		displayName = "Titan Fortress",
		coreId = "titan_aegis_pylon",
		coreDisplayName = "Aegis Shield Pylon",
		perk = CityCoreContract.Perk.AegisShield,
		fallbackStructureId = "core_TitanFortress",
	}),
	table.freeze({
		cityId = "PearlHaven",
		map = "deep",
		displayName = "Pearl Haven",
		coreId = "pearl_light",
		coreDisplayName = "Pearl Light",
		perk = CityCoreContract.Perk.EconomyBoost,
		fallbackStructureId = "core_PearlHaven",
	}),
	table.freeze({
		cityId = "VentWorks",
		map = "deep",
		displayName = "Vent Works",
		coreId = "vent_heart",
		coreDisplayName = "Heat Engine",
		perk = CityCoreContract.Perk.TurretOvercharge,
		fallbackStructureId = "core_VentWorks",
	}),
	table.freeze({
		cityId = "LanternBay",
		map = "deep",
		displayName = "Lantern Bay",
		coreId = "lantern_dock",
		coreDisplayName = "Lantern Dock",
		perk = CityCoreContract.Perk.AirSortieBoost,
		fallbackStructureId = "core_LanternBay",
	}),
	table.freeze({
		cityId = "FortFathom",
		map = "deep",
		displayName = "Fort Fathom",
		coreId = "fathom_shield",
		coreDisplayName = "Pressure Shield",
		perk = CityCoreContract.Perk.AegisShield,
		fallbackStructureId = "core_FortFathom",
	}),
	table.freeze({
		cityId = "MoonGardens",
		map = "moon",
		displayName = "Moon Gardens",
		coreId = "moon_air",
		coreDisplayName = "Moon Tree",
		perk = CityCoreContract.Perk.EconomyBoost,
		fallbackStructureId = "core_MoonGardens",
	}),
	table.freeze({
		cityId = "DeepDig",
		map = "moon",
		displayName = "Deep Dig",
		coreId = "moon_drill",
		coreDisplayName = "Giant Drill",
		perk = CityCoreContract.Perk.TurretOvercharge,
		fallbackStructureId = "core_DeepDig",
	}),
	table.freeze({
		cityId = "RocketPort",
		map = "moon",
		displayName = "Rocket Port",
		coreId = "moon_rocket",
		coreDisplayName = "Great Rocket",
		perk = CityCoreContract.Perk.AirSortieBoost,
		fallbackStructureId = "core_RocketPort",
	}),
	table.freeze({
		cityId = "EchoStation",
		map = "moon",
		displayName = "Echo Station",
		coreId = "moon_ear",
		coreDisplayName = "Star Listener",
		perk = CityCoreContract.Perk.AegisShield,
		fallbackStructureId = "core_EchoStation",
	}),
} :: { CityDefinition })

function CityCoreContract.CitiesOf(mapId: string): { CityDefinition }
	local found = {}
	for _, definition in CityCoreContract.CityOrder do
		if definition.map == mapId then
			table.insert(found, definition)
		end
	end
	return found
end

function CityCoreContract.GetDefinition(cityId: string): CityDefinition?
	for _, definition in CityCoreContract.CityOrder do
		if definition.cityId == cityId then
			return definition
		end
	end
	return nil
end

function CityCoreContract.IsState(value: any): boolean
	return value == CityCoreContract.State.Intact
		or value == CityCoreContract.State.Damaged
		or value == CityCoreContract.State.Destroyed
end

function CityCoreContract.IsPerk(value: any): boolean
	return value == CityCoreContract.Perk.TurretOvercharge
		or value == CityCoreContract.Perk.EconomyBoost
		or value == CityCoreContract.Perk.AirSortieBoost
		or value == CityCoreContract.Perk.AegisShield
end

return table.freeze(CityCoreContract)
