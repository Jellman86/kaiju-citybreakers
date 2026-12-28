--!strict

-- What compare.luau tries: a name, and for each change the module, what it says now and what
-- it should say instead. These take away what came with the night of 27 December 2026, one
-- thing at a time, to see who it helps.
return {
	{ name = "as it is", changes = {} },
	{
		name = "nothing eaten while it rests counts",
		changes = {
			{ "EconomyContract", "RestingFoodShare = 0.5", "RestingFoodShare = 0" },
		},
	},
	{
		name = "no heart to tear out",
		changes = { { "HeartRules", "HeartRules.Share = 0.2", "HeartRules.Share = 0" } },
	},
	{
		name = "no goals",
		changes = { { "Config", "FirstAfterSeconds = 60", "FirstAfterSeconds = 9999" } },
	},
	{
		name = "half as much of a sprint",
		changes = { { "KaijuSprint", "Boost = 1.55", "Boost = 1.27" } },
	},
	{
		name = "rams, mines and the jackpot do no harm",
		changes = {
			{ "RamRules", "FreeShare = 0.02", "FreeShare = 0" },
			{ "RamRules", "TiredShare = 0.015", "TiredShare = 0" },
			{ "MineRules", "MineRules.Share = 0.025", "MineRules.Share = 0" },
			{ "JackpotRules", "PurseShare = 0.04", "PurseShare = 0" },
		},
	},
	{
		name = "the second city is no harder than the first",
		changes = { { "CityGrowth", "{ Steps = 4, Room = 1 }", "{ Steps = 0, Room = 0 }" } },
	},
}
