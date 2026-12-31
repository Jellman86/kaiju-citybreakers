--!strict

-- Roblox's own walking controls: the thumbstick it draws on a touch screen, and WASD.
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local WalkControls = {}

local controls: any = nil

function WalkControls.Get(): any
	if controls then
		return controls
	end
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(function()
			return (require :: any)(module):GetControls()
		end)
		if ok then
			controls = result
		end
	end
	return controls
end

-- Right and forward, or nil when Roblox's controls cannot be asked.
function WalkControls.Stick(): Vector2?
	local current = WalkControls.Get()
	if not current then
		return nil
	end
	local ok, move = pcall(function()
		return current:GetMoveVector()
	end)
	return if ok and typeof(move) == "Vector3" then Vector2.new(move.X, -move.Z) else nil
end

return WalkControls
