--!strict

-- A soft shaft of light that stands on the ground and fades out in the sky, to be seen from
-- across the map. A hard pillar looks like a wall to whoever stands beside it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local SHAFT = "rbxassetid://111704995833487"

-- Against a black sky it takes far more to be seen, and gold alone comes out brown.
local BRIGHT, BRIGHT_ON_MOON = 1.6, 4.5
local PALER_ON_MOON = 0.3

export type Shaft = {
	Place: (at: Vector3) -> (),
	-- How much of it is seen, 0 to 1.
	Show: (strength: number) -> (),
	Hide: () -> (),
	Destroy: () -> (),
}

local SkyShaft = {}

function SkyShaft.Brightness(x: number): number
	return if WorldPlan.IsMoon(x) then BRIGHT_ON_MOON else BRIGHT
end

-- What the shafts of light under the sea and in the special places are made of, too.
function SkyShaft.Beam(from: Attachment, to: Attachment, color: Color3): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Texture = SHAFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(1)
	return beam
end

function SkyShaft.new(
	name: string,
	parent: Instance,
	color: Color3,
	height: number,
	foot: number,
	top: number
): Shaft
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	local below, above = Instance.new("Attachment"), Instance.new("Attachment")
	above.Position = Vector3.new(0, height, 0)
	below.Parent = part
	above.Parent = part
	local beam = SkyShaft.Beam(below, above, color)
	beam.Width0 = foot
	beam.Width1 = top
	beam.Enabled = false
	beam.Parent = part
	part.Parent = parent
	return {
		Place = function(at: Vector3)
			part.CFrame = CFrame.new(at)
			beam.Brightness = SkyShaft.Brightness(at.X)
			local pale = if WorldPlan.IsMoon(at.X) then PALER_ON_MOON else 0
			beam.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), pale))
		end,
		Show = function(strength: number)
			beam.Enabled = true
			beam.Transparency = NumberSequence.new(1 - strength, 1)
		end,
		Hide = function()
			beam.Enabled = false
		end,
		Destroy = function()
			part:Destroy()
		end,
	}
end

return table.freeze(SkyShaft)
