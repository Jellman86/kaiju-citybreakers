--!strict

-- The multi-client regression runs in two halves, each started on its own with
-- StudioTestService:ExecuteMultiplayerTestAsync(players, name).
local StudioTestProtocol = {
	-- Start with 1 player: rounds, late joining, controls, guns, factory, combat.
	RoundsTest = "KaijuLivingIslandV10Rounds",
	-- Start with 3 players: losing a core, evacuating, repairing, leaving.
	SiegeTest = "KaijuLivingIslandV10Siege",
	-- Either name with one of these after it plays the same half on that map.
	MapSuffixes = table.freeze({ Deep = "deep", Moon = "moon" }) :: { [string]: string },
	RemoteName = "__StudioMultiplayerDestructionTest",
}

-- Which half to run and on which map, or nil when no test was asked for.
function StudioTestProtocol.Read(args: any): (string?, string)
	if type(args) ~= "string" then
		return nil, "island"
	end
	for _, name in { StudioTestProtocol.RoundsTest, StudioTestProtocol.SiegeTest } do
		if args == name then
			return name, "island"
		end
		for suffix, map in StudioTestProtocol.MapSuffixes do
			if args == name .. suffix then
				return name, map
			end
		end
	end
	return nil, "island"
end

return table.freeze(StudioTestProtocol)
