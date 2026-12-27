--!strict

-- What compare.luau tries: a name, and for each change the module, what it says now and what
-- it should say instead. These ask what a fair game of one against one would take.
return {
	{ name = "as it is", changes = {} },
	{
		name = "the kaiju has a third less health against one commander",
		changes = {
			{ "Config", "KaijuHealthBase = 10500", "KaijuHealthBase = 7000" },
			{ "Config", "KaijuHealthPerExtraCity = 3000", "KaijuHealthPerExtraCity = 4200" },
		},
	},
	{
		name = "and it grows up half as fast",
		changes = {
			{ "Config", "KaijuHealthBase = 10500", "KaijuHealthBase = 7000" },
			{ "Config", "KaijuHealthPerExtraCity = 3000", "KaijuHealthPerExtraCity = 4200" },
			{ "EconomyContract", "{ 140, 240, 380 }", "{ 280, 240, 380 }" },
		},
	},
	{
		name = "and one core feels a quarter of a blow",
		changes = {
			{ "Config", "KaijuHealthBase = 10500", "KaijuHealthBase = 7000" },
			{ "Config", "KaijuHealthPerExtraCity = 3000", "KaijuHealthPerExtraCity = 4200" },
			{ "EconomyContract", "{ 140, 240, 380 }", "{ 280, 240, 380 }" },
			{ "CoreShield", "{ 0.32, 0.55", "{ 0.26, 0.51" },
		},
	},
}
