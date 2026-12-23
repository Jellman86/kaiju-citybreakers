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
	[CityCoreContract.Perk.EconomyBoost] = "While it stands, you earn 35% more points",
	[CityCoreContract.Perk.AirSortieBoost] = "While it stands, lost vehicles return twice as fast",
	[CityCoreContract.Perk.AegisShield] = "While it stands, cores patch themselves up",
} :: { [string]: string })

export type CityDefinition = {
	cityId: string,
	displayName: string,
	coreId: string,
	coreDisplayName: string,
	perk: string,
	fallbackStructureId: string,
}

CityCoreContract.CityOrder = table.freeze({
	table.freeze({
		cityId = "ArcPowerPlant",
		displayName = "Arc Power Plant",
		coreId = "arc_grid_reactor",
		coreDisplayName = "Grid Reactor Core",
		perk = CityCoreContract.Perk.TurretOvercharge,
		fallbackStructureId = "core_ArcPowerPlant",
	}),
	table.freeze({
		cityId = "CentralCity",
		displayName = "Central City",
		coreId = "central_command_spire",
		coreDisplayName = "Command Spire",
		perk = CityCoreContract.Perk.EconomyBoost,
		fallbackStructureId = "core_CentralCity",
	}),
	table.freeze({
		cityId = "AzureHarbour",
		displayName = "Azure Harbour",
		coreId = "azure_aero_hangar",
		coreDisplayName = "Aero-Naval Hangar",
		perk = CityCoreContract.Perk.AirSortieBoost,
		fallbackStructureId = "core_AzureHarbour",
	}),
	table.freeze({
		cityId = "TitanFortress",
		displayName = "Titan Fortress",
		coreId = "titan_aegis_pylon",
		coreDisplayName = "Aegis Shield Pylon",
		perk = CityCoreContract.Perk.AegisShield,
		fallbackStructureId = "core_TitanFortress",
	}),
} :: { CityDefinition })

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
