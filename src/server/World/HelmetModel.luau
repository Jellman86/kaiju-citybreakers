--!strict

-- What commanders breathe in: a space helmet on the moon, a diving one under the sea.
-- Both have a lamp, as both places are dark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local HelmetModel = {}

local NAME = "Helmet"
-- The head the helmets were made round, and how far they are stretched for another.
local HEAD = 1.2
local SMALLEST, LARGEST = 0.85, 1.5
-- What fits inside, across the middle, of one that is not stretched.
local ROOM = 2.35
type Kind = { name: string, lamp: Color3, light: Vector3 }
local MOON: Kind = {
	name = "HelmetMoon",
	lamp = Color3.fromRGB(255, 244, 214),
	light = Vector3.new(0, 1, -1.2),
}
local DEEP: Kind = {
	name = "HelmetDive",
	lamp = Color3.fromRGB(255, 226, 150),
	light = Vector3.new(0, 1.63, -0.7),
}

-- Hats and big hair would come through the shell.
local function tuckIn(accessory: Instance, head: BasePart, room: number)
	local handle = if accessory:IsA("Accessory") then accessory:WaitForChild("Handle", 5) else nil
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local at = head.CFrame:PointToObjectSpace(handle.Position)
	if at.Magnitude > room then
		return -- Worn somewhere else than on the head.
	end
	if at.Magnitude + handle.Size.Magnitude / 2 * 0.8 > room / 2 then
		handle.Transparency = 1
		for _, piece in handle:GetDescendants() do
			if piece:IsA("ParticleEmitter") or piece:IsA("Light") or piece:IsA("Trail") then
				piece.Enabled = false
			end
		end
	end
end

function HelmetModel.Wear(character: Model)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or character:FindFirstChild(NAME) then
		return
	end
	local x = head.Position.X
	local kind = if WorldPlan.IsMoon(x) then MOON elseif WorldPlan.IsDeep(x) then DEEP else nil
	if not kind or not PropPieces.Has(kind.name) then
		return
	end
	local size = head.Size
	local scale = math.clamp(math.max(size.X, size.Y, size.Z) / HEAD, SMALLEST, LARGEST)
	local helmet = Instance.new("Model")
	helmet.Name = NAME
	local shell, lamp = PropPieces.PlaceLit(kind.name, head.CFrame, helmet, kind.lamp, scale)
	local glass = PropPieces.Place(`{kind.name}Glass`, head.CFrame, helmet, scale)
	for _, part in { shell, lamp, glass } do
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = part
		weld.Parent = part
	end
	local from = Instance.new("Attachment")
	from.Parent = shell
	from.WorldCFrame = head.CFrame * CFrame.new(kind.light * scale)
	local beam = Instance.new("SpotLight")
	beam.Color = kind.lamp
	beam.Angle = 62
	beam.Range = 46
	beam.Brightness = 1.6
	beam.Parent = from
	helmet.Parent = character
	for _, worn in character:GetChildren() do
		task.spawn(tuckIn, worn, head, ROOM * scale)
	end
	-- What they wear can come after they do.
	character.ChildAdded:Connect(function(worn)
		task.wait() -- It is not in its place yet.
		tuckIn(worn, head, ROOM * scale)
	end)
end

return table.freeze(HelmetModel)
