--!strict

-- The vocabulary every kaiju body is written in: single pieces and tapering
-- spurs hung off the hidden R15 rig. Units are the 4x reference avatar.
export type Shape = "Block" | "Ellipsoid" | "Wedge"
export type Finish = { color: Color3, material: Enum.Material }
export type Attach = (
	target: string,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Shape
) -> ()
export type Piece = (
	target: string,
	name: string,
	shape: Shape,
	finish: Finish,
	size: Vector3,
	position: Vector3,
	rotation: CFrame?
) -> ()
export type Spur = (
	target: string,
	name: string,
	finish: Finish,
	points: { Vector3 },
	thickness: number
) -> ()

local BodyKit = {}

function BodyKit.Angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function BodyKit.Tools(attach: Attach): (Piece, Spur)
	local function piece(
		target: string,
		name: string,
		shape: Shape,
		finish: Finish,
		size: Vector3,
		position: Vector3,
		rotation: CFrame?
	)
		attach(
			target,
			name,
			size,
			CFrame.new(position) * (rotation or CFrame.identity),
			finish.color,
			finish.material,
			shape
		)
	end

	-- A tapering run of blocks through a list of points, ending in a point.
	local function spur(
		target: string,
		name: string,
		finish: Finish,
		points: { Vector3 },
		thickness: number
	)
		local count = #points - 1
		for index = 1, count do
			local a, b = points[index], points[index + 1]
			local width = thickness * (1 - (index - 1) / count * 0.62)
			local length = (b - a).Magnitude
			local frame = CFrame.lookAt(a:Lerp(b, 0.5), b)
			if index == count then
				attach(
					target,
					name,
					Vector3.new(width, length * 1.1, width),
					frame * BodyKit.Angles(-90, 0, 0),
					finish.color,
					finish.material,
					"Wedge"
				)
			else
				attach(
					target,
					name,
					Vector3.new(width, width, length + width * 0.45),
					frame,
					finish.color,
					finish.material,
					"Block"
				)
			end
		end
	end

	return piece, spur
end

return table.freeze(BodyKit)
