--!strict

-- Places a world position on screen for the floating HUD markers. Anything outside
-- the clear middle of the view slides to its edge, so a marker never ends up under
-- the round bar, the minimap or the action bar.
local GuiService = game:GetService("GuiService")

local HudScale = require(script.Parent.HudScale)

local ScreenMarker = {}

local SIDE_FRACTION = 0.1
local SIDE_MINIMUM = 88
local TOP = 104
local BOTTOM = 150
-- Touch screens have the thumbstick and buttons down there.
local TOUCH_BOTTOM = 230
-- The minimap, the units button beside it and the buttons below, measured from the
-- top right corner, with room for half a marker.
local FULL_CORNER = Vector2.new(370, 320)
-- The guide card, below the kaiju's Bio-Energy bar on a touch screen.
local LEFT_CORNER = Vector2.new(330, 150)
local COMPACT_LEFT_CORNER = Vector2.new(262, 126)

export type Placement = { position: Vector2, inside: boolean, direction: Vector2 }

-- Where markers may go on this screen, which is the same for all of them in a frame.
export type Space = {
	origin: Vector2,
	view: Vector2,
	corner: Vector2,
	left: Vector2,
	low: Vector2,
	high: Vector2,
}

function ScreenMarker.Space(gui: ScreenGui): Space
	local view = gui.AbsoluteSize
	local side = math.max(SIDE_MINIMUM, view.X * SIDE_FRACTION)
	-- Short screens keep at least a band in the middle to put markers in.
	local top = math.min(TOP, view.Y * 0.3)
	local bottom = math.min(if HudScale.IsTouch() then TOUCH_BOTTOM else BOTTOM, view.Y * 0.3)
	return {
		origin = GuiService:GetGuiInset() + gui.AbsolutePosition,
		view = view,
		corner = FULL_CORNER * HudScale.Get(0.6),
		left = if HudScale.IsCompact() then COMPACT_LEFT_CORNER else LEFT_CORNER,
		low = Vector2.new(side, top),
		high = Vector2.new(view.X - side, view.Y - bottom),
	}
end

-- The position is an offset inside the gui the space is of, whatever insets it uses.
function ScreenMarker.Place(space: Space, camera: Camera, world: Vector3): Placement
	local view, corner, low, high = space.view, space.corner, space.low, space.high
	local projected = camera:WorldToViewportPoint(world)
	local point = Vector2.new(projected.X, projected.Y) - space.origin
	local inCorner = point.X > view.X - corner.X and point.Y < corner.Y
	local inside = projected.Z > 0
		and not inCorner
		and point.X >= low.X
		and point.X <= high.X
		and point.Y >= low.Y
		and point.Y <= high.Y

	local center = (low + high) / 2
	local offset = point - center
	if projected.Z <= 0 then
		-- Points behind the camera project mirrored.
		offset = -offset
	end
	if offset.Magnitude < 1 then
		offset = Vector2.new(0, 1)
	end
	if inside then
		return { position = point, inside = true, direction = offset.Unit }
	end
	local reach = (high - low) / 2
	local scale = math.min(
		reach.X / math.max(math.abs(offset.X), 0.001),
		reach.Y / math.max(math.abs(offset.Y), 0.001)
	)
	local position = center + offset * scale
	if position.Y > high.Y - 1 then
		-- Behind you. The middle of that edge is where you and your health are, so it
		-- goes to the side you would turn to.
		position = Vector2.new(if offset.X < 0 then low.X else high.X, position.Y)
	end
	if position.X > view.X - corner.X and position.Y < corner.Y then
		position = Vector2.new(view.X - corner.X, position.Y)
	end
	local left = space.left
	if position.X < left.X and position.Y < left.Y then
		position = Vector2.new(position.X, left.Y)
	end
	return { position = position, inside = false, direction = offset.Unit }
end

return table.freeze(ScreenMarker)
