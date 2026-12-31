--!strict

local StreamHold = {}

-- Holds a character still until the ground around it has reached its player, so
-- nobody drops through terrain that has not streamed in yet.
function StreamHold.Begin(player: Player, character: Model, rootPart: BasePart)
	rootPart.Anchored = true
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(rootPart.Position, 5)
		end)
		task.wait(0.35)
		if character.Parent and rootPart.Parent then
			rootPart.Anchored = false
		end
	end)
end

return table.freeze(StreamHold)
