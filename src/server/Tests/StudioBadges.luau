--!strict

-- Stands in for Roblox's badges in Studio, where there are none: whatever somebody earns is
-- written on them, by its name (BadgeKeeper).
local Players = game:GetService("Players")

local BadgeBook = require(script.Parent.Parent.Services.BadgeBook)

local StudioBadges = {}

function StudioBadges.owned(_userId: number, _ids: { number }): { number }
	return {}
end

function StudioBadges.award(userId: number, id: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		local before = player:GetAttribute("StudioBadges")
		local key = BadgeBook.KeyOf(id) or "?"
		player:SetAttribute("StudioBadges", if before then `{before} {key}` else key)
	end
end

return StudioBadges
