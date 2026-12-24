--!strict

-- What the commanders know about where the kaiju is. The server decides; clients
-- read it to draw the marker and the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuIntel = {}

KaijuIntel.FolderName = "KaijuIntel"
-- One entry per unit in the field, for the map. Units far away are not streamed
-- to a client, so their models cannot be used for this.
KaijuIntel.UnitsName = "Units"

KaijuIntel.Attribute = table.freeze({
	Active = "Active",
	Spotted = "Spotted",
	Position = "LastSeen",
	SeenAt = "LastSeenAt",
	SpottedBy = "SpottedBy",
})

-- Provisional. A town or city sees it this far beyond its last buildings.
KaijuIntel.SettlementSight = 130
-- A city has radar, so its commander has time to get ready.
KaijuIntel.CityRadar = 640
KaijuIntel.CommanderSight = 420
-- How long it stays marked after everyone has lost it.
KaijuIntel.LingerSeconds = 3

export type Report = {
	spotted: boolean,
	position: Vector3,
	-- Server time of the last sighting.
	seenAt: number,
	spottedBy: string,
}

function KaijuIntel.Folder(): Folder?
	local folder = ReplicatedStorage:FindFirstChild(KaijuIntel.FolderName)
	return if folder and folder:IsA("Folder") then folder else nil
end

function KaijuIntel.Read(): Report?
	local folder = KaijuIntel.Folder()
	if not folder or folder:GetAttribute(KaijuIntel.Attribute.Active) ~= true then
		return nil
	end
	local position = folder:GetAttribute(KaijuIntel.Attribute.Position)
	local seenAt = folder:GetAttribute(KaijuIntel.Attribute.SeenAt)
	if typeof(position) ~= "Vector3" or type(seenAt) ~= "number" then
		return nil
	end
	return {
		spotted = folder:GetAttribute(KaijuIntel.Attribute.Spotted) == true,
		position = position,
		seenAt = seenAt,
		spottedBy = tostring(folder:GetAttribute(KaijuIntel.Attribute.SpottedBy) or ""),
	}
end

return table.freeze(KaijuIntel)
