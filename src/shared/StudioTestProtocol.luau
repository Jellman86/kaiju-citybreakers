--!strict

-- The multi-client regression runs in two halves, each started on its own with
-- StudioTestService:ExecuteMultiplayerTestAsync(players, name).
local StudioTestProtocol = {
	-- Start with 1 player: rounds, late joining, controls, guns, factory, combat.
	RoundsTest = "KaijuLivingIslandV10Rounds",
	-- Start with 3 players: losing a core, evacuating, repairing, leaving.
	SiegeTest = "KaijuLivingIslandV10Siege",
	-- Either name with this after it plays the same half in The Deep.
	DeepSuffix = "Deep",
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
		elseif args == name .. StudioTestProtocol.DeepSuffix then
			return name, "deep"
		end
	end
	return nil, "island"
end

return table.freeze(StudioTestProtocol)
