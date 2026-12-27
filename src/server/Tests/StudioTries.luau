--!strict

-- Ways to try something at once that is rare or takes long to set up. Only ever loaded in
-- Studio. In the Server view, tick or add the attribute on a player: true sets it off, and
-- it is cleared again straight away.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local StudioTries = {}

function StudioTries.Start(tries: { [string]: (player: Player) -> () })
	assert(RunService:IsStudio(), "StudioTries is for Studio only")
	local function watch(player: Player)
		for name, try in tries do
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) == true then
					player:SetAttribute(name, nil)
					try(player)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return StudioTries
