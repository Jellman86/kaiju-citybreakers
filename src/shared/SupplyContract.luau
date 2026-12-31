--!strict

-- Supply crates parachute into a commander's city. The server decides where and
-- when they land and who collected them; each client draws its own crate from the
-- attributes on a small record, so nothing here depends on streaming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SupplyContract = {}

SupplyContract.FolderName = "SupplyDrops"

SupplyContract.Attribute = table.freeze({
	Position = "Position",
	LandsAt = "LandsAt",
	CityId = "CityId",
	State = "State",
	CollectorUserId = "CollectorUserId",
	Points = "Points",
	-- Whether there are parts in it that make a gun better (CityHelp), and whether they did.
	Parts = "Parts",
	Upgraded = "Upgraded",
	-- What it is: a crate for the commanders, or a rock that has fallen from the sky
	-- (RoundTwist), which is for whoever is first.
	Kind = "Kind",
})

SupplyContract.Rock = "Rock"

SupplyContract.State = table.freeze({
	Open = "Open",
	Collected = "Collected",
	Crushed = "Crushed",
	Expired = "Expired",
})

-- Provisional balance: two to four crates in the mobilization phase should buy
-- roughly one extra gun for a commander who goes out for them.
SupplyContract.Points = 60
SupplyContract.FirstDelaySeconds = 6
SupplyContract.MobilizationIntervalSeconds = 18
SupplyContract.SiegeIntervalSeconds = 40
SupplyContract.FallSeconds = 8
SupplyContract.FallHeight = 230
SupplyContract.LifetimeSeconds = 75
SupplyContract.MaximumPerCommander = 3
SupplyContract.CollectRadius = 13
SupplyContract.CollectHeight = 15
SupplyContract.CrushRadius = 21
SupplyContract.CrushBioEnergy = 20
SupplyContract.MinimumTravel = 70
SupplyContract.MaximumTravel = 340
SupplyContract.KaijuClearance = 190

function SupplyContract.GetFolder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(SupplyContract.FolderName)
		if existing and existing:IsA("Folder") then
			return existing
		end
		local folder = Instance.new("Folder")
		folder.Name = SupplyContract.FolderName
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(SupplyContract.FolderName) :: Folder
end

return table.freeze(SupplyContract)
