--!strict

-- A player looks at their kaiju from behind, and everything that has grown on its back is
-- between them and whatever is close in front of it. So on their screen alone a piece fades
-- out while they are aiming through it, and comes back as soon as they are not. The rest
-- stays whole: having all of that on its back is what evolving is for.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GrowthSolid = require(script.Parent.GrowthSolid)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PanelState = require(script.Parent.Parent.PanelState)

-- What GrowthRig names everything it adds.
local GROWN = "Growth_"
local GLOW = "_Glow"
-- Rock shows that it is still there. Light shows through too well for that, and goes.
local CLEAR = 0.8
local CLEAR_LIGHT = 1
local SECONDS = 0.14
-- As far as anybody aims, and how much further than its own edge a piece is in the way.
local REACH = 420
local MARGIN = 2
-- How often it looks what is in the way. The fading itself goes on every frame.
local LOOK_SECONDS = 0.05

local OwnBack = {}

local function isFilled(solid: GrowthSolid.Solid, x: number, y: number, z: number): boolean
	if x < 0 or y < 0 or z < 0 or x >= solid.x or y >= solid.y or z >= solid.z then
		return false
	end
	local index = (z * solid.y + y) * solid.x + x
	local digit = tonumber(string.sub(solid.cells, index // 4 + 1, index // 4 + 1), 16) :: number
	return bit32.btest(digit, bit32.rshift(8, index % 4))
end

-- Whether the line from `from` along `line` passes through a part: through the box it
-- fills, and for one of the big pieces, through what of that box is not air. A pair of
-- antlers is one piece, and the gap between them is where everybody aims.
function OwnBack.IsInWay(part: BasePart, from: Vector3, line: Vector3): boolean
	local start = part.CFrame:PointToObjectSpace(from)
	local along = part.CFrame:VectorToObjectSpace(line)
	local half = part.Size / 2 + Vector3.one * MARGIN
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local at, step, reach = (start :: any)[axis], (along :: any)[axis], (half :: any)[axis]
		if math.abs(step) < 1e-4 then
			if math.abs(at) > reach then
				return false
			end
		else
			local a, b = (-reach - at) / step, (reach - at) / step
			enter = math.max(enter, math.min(a, b))
			leave = math.min(leave, math.max(a, b))
			if enter > leave then
				return false
			end
		end
	end
	local solid = GrowthSolid[string.sub(part.Name, #GROWN + 1)]
	if not solid then
		return true
	end
	local count = Vector3.new(solid.x, solid.y, solid.z)
	-- From here on in cells, from the corner of the box.
	local at = (start / part.Size + Vector3.one / 2) * count
	local step = along / part.Size * count
	local stride = 0.5 / math.max(step.Magnitude, 1e-4)
	for share = enter, leave, stride do
		local cell = at + step * share
		if isFilled(solid, cell.X // 1, cell.Y // 1, cell.Z // 1) then
			return true
		end
	end
	return false
end

-- What is rock and what glows on it are two parts, and fade as one.
type Piece = { parts: { BasePart }, inWay: boolean, faded: number }

local function piecesOf(shell: Instance): { Piece }
	local byName = {} :: { [string]: Piece }
	local pieces = {} :: { Piece }
	for _, part in shell:GetChildren() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, #GROWN) == GROWN then
			local name = string.gsub(part.Name, GLOW, "")
			local piece = byName[name]
			if not piece then
				-- One that was fading when something else grew goes on from there.
				local wasFaded = part.LocalTransparencyModifier > 0
				piece = { parts = {}, inWay = false, faded = if wasFaded then 1 else 0 }
				byName[name] = piece
				table.insert(pieces, piece)
			end
			table.insert(piece.parts, part)
		end
	end
	return pieces
end

-- `getSights` says where on the screen the aiming ring is: not in the middle of it.
function OwnBack.Start(getSights: () -> Vector2)
	local known: Instance? = nil
	local isStale = false
	local pieces = {} :: { Piece }
	local connections = {} :: { RBXScriptConnection }
	local clock = 0
	local function follow(shell: Instance?)
		known, isStale = shell, true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if shell then
			local function changed()
				isStale = true
			end
			table.insert(connections, shell.ChildAdded:Connect(changed))
			table.insert(connections, shell.ChildRemoved:Connect(changed))
		end
	end
	RunService:BindToRenderStep("OwnBack", Enum.RenderPriority.Last.Value, function(dt)
		local character = Players.LocalPlayer.Character
		local shell = if character then character:FindFirstChild(KaijuRoster.ShellName) else nil
		if shell ~= known then
			follow(shell)
		end
		if isStale then
			isStale = false
			pieces = if shell then piecesOf(shell) else {}
			clock = LOOK_SECONDS
		end
		local camera = workspace.CurrentCamera
		if #pieces == 0 or not camera then
			return
		end
		clock += dt
		if clock >= LOOK_SECONDS then
			clock = 0
			-- Nothing is in the way of a camera that has come to look at it. The type of the
			-- camera does not say so: with a mouse it is ours all the time.
			local player = Players.LocalPlayer
			local isAiming = player:GetAttribute("RoundActive") == true
				and player:GetAttribute(PanelState.Scene) ~= true
			local sights = getSights()
			local ray = camera:ViewportPointToRay(sights.X, sights.Y)
			local from, line = ray.Origin, ray.Direction * REACH
			for _, piece in pieces do
				piece.inWay = false
				for _, part in piece.parts do
					if isAiming and OwnBack.IsInWay(part, from, line) then
						piece.inWay = true
						break
					end
				end
			end
		end
		local step = math.min(1, dt / SECONDS)
		for _, piece in pieces do
			local wanted = if piece.inWay then 1 else 0
			if wanted == 0 and piece.faded == 0 then
				continue
			end
			local now = piece.faded + (wanted - piece.faded) * step
			if math.abs(wanted - now) < 0.01 then
				now = wanted
			end
			piece.faded = now
			for _, part in piece.parts do
				local most = if part.Material == Enum.Material.Neon then CLEAR_LIGHT else CLEAR
				-- Asked of the part itself: Roblox's own camera also has a say in this.
				if math.abs(part.LocalTransparencyModifier - now * most) > 0.002 then
					part.LocalTransparencyModifier = now * most
				end
			end
		end
	end)
end

return table.freeze(OwnBack)
