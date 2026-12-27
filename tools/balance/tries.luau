--!strict

-- What compare.luau tries: a name, and for each change the module, what it says now and what
-- it should say instead. These ask what each part of the cities' help is worth (CityHelp).
return {
	{ name = "as it is", changes = {} },
	{
		name = "the kaiju is no tougher for it",
		changes = {
			{ "CityHelp", "KaijuHealth = 1.7", "KaijuHealth = 1" },
			{ "CityHelp", "KaijuHealth = 1.15", "KaijuHealth = 1" },
		},
	},
	{
		name = "power stations and cores are no harder to break",
		changes = {
			{ "CityHelp", "Armour = 0.5", "Armour = 1" },
			{ "CityHelp", "Armour = 0.85", "Armour = 1" },
		},
	},
	{
		-- What Total Destruction gets, as far as this can say anything about that.
		name = "units and crews, and nothing else",
		changes = {
			{ "CityHelp", "KaijuHealth = 1.7", "KaijuHealth = 1" },
			{ "CityHelp", "KaijuHealth = 1.15", "KaijuHealth = 1" },
			{ "CityHelp", "Armour = 0.5", "Armour = 1" },
			{ "CityHelp", "Armour = 0.85", "Armour = 1" },
		},
	},
	{
		name = "no units and no crews",
		changes = {
			{ "CityHelp", "UnitSeconds = 30", "UnitSeconds = 9999" },
			{ "CityHelp", "UnitSeconds = 50", "UnitSeconds = 9999" },
			{ "CityHelp", "GunSeconds = 25", "GunSeconds = 9999" },
			{ "CityHelp", "GunSeconds = 45", "GunSeconds = 9999" },
			{ "CityHelp", "PlateSeconds = 5", "PlateSeconds = 9999" },
			{ "CityHelp", "PlateSeconds = 10", "PlateSeconds = 9999" },
		},
	},
}
