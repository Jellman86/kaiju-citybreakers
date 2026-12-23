--!strict

-- The multi-client regression runs in two halves, each started on its own with
-- StudioTestService:ExecuteMultiplayerTestAsync(players, name).
local StudioTestProtocol = {
	-- Start with 1 player: rounds, late joining, controls, guns, factory, combat.
	RoundsTest = "KaijuLivingIslandV10Rounds",
	-- Start with 3 players: losing a core, evacuating, repairing, leaving.
	SiegeTest = "KaijuLivingIslandV10Siege",
	RemoteName = "__StudioMultiplayerDestructionTest",
}

function StudioTestProtocol.IsTest(args: any): boolean
	return args == StudioTestProtocol.RoundsTest or args == StudioTestProtocol.SiegeTest
end

return table.freeze(StudioTestProtocol)
