--!strict

-- Brontide: an armoured siege brawler. A hunched, heavy-armed storm beast with
-- swept bull horns, layered basalt plate and a split mantle of crystal fins.
-- Every piece hangs off the player's (hidden) R15 rig, so stock animation and
-- the client-side attack poses drive it. Units are the 4x reference avatar.
local BrontideBody = {}

type Shape = "Block" | "Ellipsoid" | "Wedge"
type Finish = { color: Color3, material: Enum.Material }

local rgb = Color3.fromRGB
local HIDE: Finish = { color = rgb(62, 78, 102), material = Enum.Material.Slate }
local HIDE_DARK: Finish = { color = rgb(44, 54, 74), material = Enum.Material.Slate }
local PLATE: Finish = { color = rgb(104, 118, 138), material = Enum.Material.Basalt }
local PLATE_DARK: Finish = { color = rgb(74, 84, 102), material = Enum.Material.Basalt }
local UNDER: Finish = { color = rgb(168, 156, 138), material = Enum.Material.Limestone }
local BONE: Finish = { color = rgb(226, 214, 188), material = Enum.Material.SmoothPlastic }
local CRYSTAL: Finish = { color = rgb(34, 176, 196), material = Enum.Material.Neon }
local CRYSTAL_DEEP: Finish = { color = rgb(18, 112, 148), material = Enum.Material.Neon }
local EYE: Finish = { color = rgb(255, 178, 48), material = Enum.Material.Neon }
local MOUTH: Finish = { color = rgb(76, 34, 40), material = Enum.Material.SmoothPlastic }

export type Attach = (
	target: string,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Shape
) -> ()

local function angles(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

function BrontideBody.Attach(attach: Attach)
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
					frame * angles(-90, 0, 0),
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

	-- Torso: a barrel chest under a high, hunched back.
	piece(
		"UpperTorso",
		"Chest",
		"Ellipsoid",
		HIDE,
		Vector3.new(13, 10, 9.4),
		Vector3.new(0, 0.8, 0)
	)
	piece(
		"UpperTorso",
		"Hunch",
		"Ellipsoid",
		HIDE_DARK,
		Vector3.new(11.6, 8.6, 8.4),
		Vector3.new(0, 3.2, 2)
	)
	piece(
		"UpperTorso",
		"Neck",
		"Ellipsoid",
		HIDE,
		Vector3.new(6.6, 6.4, 7.6),
		Vector3.new(0, 4.4, -2),
		angles(-24, 0, 0)
	)
	for _, side in { -1, 1 } do
		piece(
			"UpperTorso",
			"PectoralPlate",
			"Block",
			PLATE,
			Vector3.new(5.2, 4.4, 1.5),
			Vector3.new(side * 2.9, 1.9, -4.1),
			angles(12, side * -20, side * 7)
		)
		piece(
			"UpperTorso",
			"RibPlate",
			"Block",
			PLATE_DARK,
			Vector3.new(4.4, 2.4, 1.3),
			Vector3.new(side * 2.8, -1.6, -3.9),
			angles(-8, side * -22, side * 12)
		)
		piece(
			"UpperTorso",
			"Shoulder",
			"Ellipsoid",
			HIDE,
			Vector3.new(7, 6.6, 7),
			Vector3.new(side * 6, 2.2, 0)
		)
		piece(
			"UpperTorso",
			"ShoulderPlateTop",
			"Block",
			PLATE,
			Vector3.new(5.6, 1.5, 6.6),
			Vector3.new(side * 6, 5, 0),
			angles(0, 0, side * -18)
		)
		piece(
			"UpperTorso",
			"ShoulderPlateSide",
			"Block",
			PLATE_DARK,
			Vector3.new(4.6, 1.4, 5.8),
			Vector3.new(side * 8.7, 3.2, 0),
			angles(0, 0, side * -56)
		)
		piece(
			"UpperTorso",
			"ShoulderCrystal",
			"Wedge",
			CRYSTAL,
			Vector3.new(1.3, 5, 3),
			Vector3.new(side * 6.4, 7.6, 0.8),
			angles(16, 0, side * -20)
		)
		piece(
			"UpperTorso",
			"ShoulderCrystal",
			"Wedge",
			CRYSTAL_DEEP,
			Vector3.new(1.1, 3.4, 2.2),
			Vector3.new(side * 8.6, 5.9, 0.6),
			angles(12, 0, side * -44)
		)
		-- The mantle: two rows of fins that open away from the spine.
		for index, fin in
			{
				{ height = 7.6, depth = 3.6, y = 7, z = 4.4, x = 2.1 },
				{ height = 6.6, depth = 3.3, y = 4, z = 6.4, x = 2.4 },
				{ height = 5, depth = 2.8, y = 0.9, z = 6.8, x = 2 },
				{ height = 3.6, depth = 2.2, y = -1.8, z = 6, x = 1.5 },
			}
		do
			piece(
				"UpperTorso",
				"MantleFin",
				"Wedge",
				if index % 2 == 1 then CRYSTAL else CRYSTAL_DEEP,
				Vector3.new(1.15, fin.height, fin.depth),
				Vector3.new(side * fin.x, fin.y, fin.z),
				angles(38 + index * 7, 0, side * -15)
			)
			piece(
				"UpperTorso",
				"MantleSocket",
				"Block",
				PLATE_DARK,
				Vector3.new(2.6, 2, 2.8),
				Vector3.new(side * fin.x * 0.95, fin.y - fin.height * 0.33, fin.z - 1.5),
				angles(34 + index * 7, 0, side * -15)
			)
		end
	end
	piece(
		"UpperTorso",
		"StormHeart",
		"Block",
		CRYSTAL,
		Vector3.new(1.7, 1.7, 1),
		Vector3.new(0, 1.1, -5),
		angles(0, 0, 45)
	)
	piece(
		"UpperTorso",
		"StormHeartRim",
		"Block",
		PLATE_DARK,
		Vector3.new(2.7, 2.7, 1),
		Vector3.new(0, 1.1, -4.75),
		angles(0, 0, 45)
	)

	piece(
		"LowerTorso",
		"Belly",
		"Ellipsoid",
		HIDE,
		Vector3.new(10, 8.4, 8.4),
		Vector3.new(0, 0.6, 0)
	)
	piece(
		"LowerTorso",
		"Hips",
		"Ellipsoid",
		HIDE_DARK,
		Vector3.new(11, 5.6, 8.4),
		Vector3.new(0, -1.6, 0.6)
	)
	for index, width in { 6.2, 5.8, 4.8 } do
		piece(
			"LowerTorso",
			"BellyPlate",
			"Block",
			UNDER,
			Vector3.new(width, 1.7, 1.5),
			Vector3.new(0, 3.9 - index * 1.85, -3.85 + math.abs(index - 2) * 0.35),
			angles((2 - index) * 14, 0, 0)
		)
	end

	-- Head: heavy brow, underbite and horns that sweep out, up and back.
	piece(
		"HeadAimPivot",
		"Skull",
		"Ellipsoid",
		HIDE,
		Vector3.new(6.8, 5.4, 7.4),
		Vector3.new(0, 0.5, -1.6)
	)
	piece(
		"HeadAimPivot",
		"Muzzle",
		"Block",
		HIDE,
		Vector3.new(4.4, 2.2, 4.8),
		Vector3.new(0, 0, -5.6),
		angles(-5, 0, 0)
	)
	piece(
		"HeadAimPivot",
		"NosePlate",
		"Wedge",
		PLATE,
		Vector3.new(3.8, 1.6, 5),
		Vector3.new(0, 1.8, -5.4)
	)
	piece(
		"HeadAimPivot",
		"BrowPlate",
		"Block",
		PLATE,
		Vector3.new(6.4, 1.3, 3),
		Vector3.new(0, 2.7, -3.3),
		angles(-16, 0, 0)
	)
	piece(
		"HeadAimPivot",
		"MouthLine",
		"Block",
		MOUTH,
		Vector3.new(4.1, 0.7, 5),
		Vector3.new(0, -1.3, -5.2),
		angles(-4, 0, 0)
	)
	piece(
		"HeadAimPivot",
		"Jaw",
		"Block",
		PLATE_DARK,
		Vector3.new(5, 1.6, 6.8),
		Vector3.new(0, -2.3, -4.6),
		angles(5, 0, 0)
	)
	for _, side in { -1, 1 } do
		piece(
			"HeadAimPivot",
			"Eye",
			"Ellipsoid",
			EYE,
			Vector3.new(1.1, 0.8, 1.5),
			Vector3.new(side * 2.75, 1.35, -4.1),
			angles(0, side * -18, side * 14)
		)
		piece(
			"HeadAimPivot",
			"CheekPlate",
			"Block",
			PLATE_DARK,
			Vector3.new(1.2, 3, 4),
			Vector3.new(side * 3.1, -0.9, -2),
			angles(0, side * -8, side * 8)
		)
		spur("HeadAimPivot", "Horn", BONE, {
			Vector3.new(side * 2.8, 2.4, -1.2),
			Vector3.new(side * 5.6, 3.4, -1.6),
			Vector3.new(side * 7, 5.8, -2),
			Vector3.new(side * 6.7, 8.8, -3.4),
		}, 1.9)
		spur("HeadAimPivot", "Tusk", BONE, {
			Vector3.new(side * 2.1, -1.9, -7.4),
			Vector3.new(side * 2.4, 1, -8.2),
		}, 0.95)
		spur("HeadAimPivot", "Tooth", BONE, {
			Vector3.new(side * 1, -0.9, -7.8),
			Vector3.new(side * 1, -2.1, -7.9),
		}, 0.6)
		piece(
			"HeadAimPivot",
			"CrestFin",
			"Wedge",
			CRYSTAL,
			Vector3.new(0.8, 3, 2.4),
			Vector3.new(side * 1.2, 4.1, 0.4),
			angles(34, 0, side * -14)
		)
	end

	for _, side in { "Left", "Right" } do
		local sign = if side == "Left" then -1 else 1
		local upperArm, lowerArm, hand = `{side}UpperArm`, `{side}LowerArm`, `{side}Hand`
		piece(
			upperArm,
			"UpperArmShell",
			"Ellipsoid",
			HIDE,
			Vector3.new(5.6, 8.8, 6),
			Vector3.new(sign * 0.5, 0, 0)
		)
		piece(
			upperArm,
			"UpperArmPlate",
			"Block",
			PLATE_DARK,
			Vector3.new(1.3, 4.4, 4.4),
			Vector3.new(sign * 2.9, 0.1, 0),
			angles(0, 0, sign * 6)
		)
		piece(
			lowerArm,
			"ForearmShell",
			"Ellipsoid",
			HIDE_DARK,
			Vector3.new(6.2, 8.4, 6.6),
			Vector3.new(sign * 0.5, -0.2, 0)
		)
		piece(
			lowerArm,
			"ForearmPlate",
			"Block",
			PLATE,
			Vector3.new(1.4, 5.8, 5),
			Vector3.new(sign * 3.2, -0.2, 0),
			angles(0, 0, sign * -5)
		)
		piece(
			lowerArm,
			"ForearmFin",
			"Wedge",
			CRYSTAL_DEEP,
			Vector3.new(0.9, 4.2, 2.4),
			Vector3.new(sign * 3, 1.4, 3),
			angles(34, 0, sign * -18)
		)
		piece(
			hand,
			"Palm",
			"Ellipsoid",
			HIDE_DARK,
			Vector3.new(5.4, 4, 5.6),
			Vector3.new(sign * 0.3, -0.5, -0.3)
		)
		piece(
			hand,
			"KnucklePlate",
			"Block",
			PLATE_DARK,
			Vector3.new(4.6, 1.6, 2.2),
			Vector3.new(sign * 0.3, -0.7, -2),
			angles(-30, 0, 0)
		)
		for finger = -1, 1 do
			spur(hand, "Claw", BONE, {
				Vector3.new(sign * 0.3 + finger * 1.6, -1.3, -2.4),
				Vector3.new(sign * 0.3 + finger * 1.75, -2.4, -3.8),
				Vector3.new(sign * 0.3 + finger * 1.7, -4.2, -4),
			}, 1.15)
		end

		local upperLeg, lowerLeg, foot = `{side}UpperLeg`, `{side}LowerLeg`, `{side}Foot`
		piece(
			upperLeg,
			"ThighShell",
			"Ellipsoid",
			HIDE,
			Vector3.new(6.6, 9.8, 7.8),
			Vector3.new(sign * 0.5, 0.2, 0)
		)
		piece(
			upperLeg,
			"ThighPlate",
			"Block",
			PLATE_DARK,
			Vector3.new(1.4, 5, 5),
			Vector3.new(sign * 3.4, 0.6, -0.2),
			angles(0, 0, sign * 7)
		)
		piece(
			lowerLeg,
			"ShinShell",
			"Ellipsoid",
			HIDE_DARK,
			Vector3.new(6, 8, 6.4),
			Vector3.new(sign * 0.4, 0, 0)
		)
		piece(
			lowerLeg,
			"KneePlate",
			"Block",
			PLATE,
			Vector3.new(4, 3, 1.5),
			Vector3.new(sign * 0.4, 2, -2.9),
			angles(-14, 0, 0)
		)
		piece(
			foot,
			"FootShell",
			"Ellipsoid",
			HIDE_DARK,
			Vector3.new(6.8, 3.6, 8.8),
			Vector3.new(sign * 0.5, 0, -0.9)
		)
		for toe = -1, 1 do
			spur(foot, "ToeClaw", BONE, {
				Vector3.new(sign * 0.5 + toe * 2, -0.5, -4),
				Vector3.new(sign * 0.5 + toe * 2.3, -1.4, -6.6),
			}, 1.5)
		end
	end

	-- Tail: overlapping segments that sag, then lift into a crystal mace.
	local previous = Vector3.new(0, -0.4, 3.2)
	for index = 1, 7 do
		local t = (index - 1) / 6
		local center = Vector3.new(0, -0.8 - math.sin(t * math.pi * 0.85) * 2.8, 4.4 + index * 2.9)
		local width = 6.6 - t * 4.3
		local frame = CFrame.lookAt(center, previous)
		piece(
			"LowerTorso",
			`Tail{index}`,
			"Ellipsoid",
			if index % 2 == 0 then HIDE else HIDE_DARK,
			Vector3.new(width, width * 0.92, 5.6),
			center,
			frame.Rotation
		)
		piece(
			"LowerTorso",
			"TailPlate",
			"Block",
			PLATE_DARK,
			Vector3.new(width * 0.7, 0.9, 2.6),
			center + Vector3.new(0, width * 0.42, 0),
			frame.Rotation
		)
		if index <= 5 then
			piece(
				"LowerTorso",
				"TailFin",
				"Wedge",
				CRYSTAL_DEEP,
				Vector3.new(0.8, 2.9 - t * 1.3, 1.9),
				center + Vector3.new(0, width * 0.5 + 1, 0.4),
				angles(36, 0, 0)
			)
		end
		previous = center
	end
	for spike = 0, 5 do
		local direction = CFrame.Angles(0, 0, spike * math.pi / 3)
		piece(
			"LowerTorso",
			"TailMace",
			"Wedge",
			if spike % 2 == 0 then CRYSTAL else CRYSTAL_DEEP,
			Vector3.new(1.1, 3.4, 2),
			previous + Vector3.new(0, 0, 1.2) + direction.UpVector * 1.5,
			direction * angles(42, 0, 0)
		)
	end
end

return table.freeze(BrontideBody)
