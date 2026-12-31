--!strict

-- Collapsed buildings are mirrored as attributes on one replicated folder so a
-- client knows about distant ruins, and late joiners see the same skyline, even
-- when the building itself has never streamed in. The value is true, or for a tall one
-- that went over the way it fell (TimberRules).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CityState = {}

CityState.FolderName = "CityState"
CityState.BlueprintAttribute = "BlueprintId"
CityState.CrushableAttribute = "Crushable"

function CityState.GetFolder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(CityState.FolderName)
		if existing and existing:IsA("Folder") then
			return existing
		end
		local folder = Instance.new("Folder")
		folder.Name = CityState.FolderName
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(CityState.FolderName) :: Folder
end

return table.freeze(CityState)
