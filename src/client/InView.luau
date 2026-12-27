--!strict

-- Whether something could be on the screen at all. What moves behind the camera is moved
-- less often: nobody is looking, and turning round takes longer than the frame or two it
-- is late by. A cone round the whole screen, with room to spare, as most of this is asked
-- before the camera has moved for the frame. Pure, so that it can be tested.
local InView = {}

export type View = { eye: Vector3, look: Vector3, along: number, across: number }

-- More than the camera turns in a couple of frames, short of being thrown round.
local SPARE = math.rad(8)
local WIDEST = math.rad(89)

-- `fov` is up and down, in degrees, the way a camera has it.
function InView.New(eye: Vector3, look: Vector3, fov: number, aspect: number): View
	local corner = math.tan(math.rad(fov) / 2) * math.sqrt(1 + aspect * aspect)
	local half = math.min(WIDEST, math.atan(corner) + SPARE)
	return { eye = eye, look = look, along = math.cos(half), across = math.sin(half) }
end

function InView.Of(camera: Camera): View
	local frame, screen = camera.CFrame, camera.ViewportSize
	return InView.New(
		frame.Position,
		frame.LookVector,
		camera.FieldOfView,
		screen.X / math.max(1, screen.Y)
	)
end

-- `offset` is from the eye to its middle, and `radius` holds all of it.
function InView.Sees(view: View, offset: Vector3, radius: number): boolean
	local ahead = offset:Dot(view.look)
	local aside = math.sqrt(math.max(0, offset:Dot(offset) - ahead * ahead))
	return aside * view.along - ahead * view.across <= radius
end

return table.freeze(InView)
