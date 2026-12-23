--!strict

-- Tecton: a walking quarry. It goes on its knuckles, carries a low armoured ram
-- of a head and wears a stand of basalt columns on its back with the heat of the
-- rock showing between them. Broad and low where Brontide is upright and spiked.
-- Units are the 4x reference avatar.
local BodyKit = require(script.Parent.BodyKit)

local TectonBody = {}

type Finish = BodyKit.Finish

local rgb = Color3.fromRGB
local STONE: Finish = { color = rgb(142, 120, 100), material = Enum.Material.Slate }
local STONE_DARK: Finish = { color = rgb(98, 82, 72), material = Enum.Material.Slate }
local SLAB: Finish = { color = rgb(204, 160, 104), material = Enum.Material.Sandstone }
local SLAB_DARK: Finish = { color = rgb(150, 110, 74), material = Enum.Material.Sandstone }
local COLUMN: Finish = { color = rgb(74, 70, 72), material = Enum.Material.Basalt }
local COLUMN_PALE: Finish = { color = rgb(104, 98, 96), material = Enum.Material.Basalt }
local MOSS: Finish = { color = rgb(98, 124, 62), material = Enum.Material.Grass }
local HEAT: Finish = { color = rgb(255, 132, 34), material = Enum.Material.Neon }
local HEAT_DEEP: Finish = { color = rgb(214, 72, 22), material = Enum.Material.Neon }
local TUSK: Finish = { color = rgb(214, 198, 166), material = Enum.Material.SmoothPlastic }
local EYE: Finish = { color = rgb(255, 232, 142), material = Enum.Material.Neon }

local angles = BodyKit.Angles

function TectonBody.Attach(attach: BodyKit.Attach)
	local piece, spur = BodyKit.Tools(attach)

	-- Torso: a boulder slung between two enormous shoulders.
	piece(
		"UpperTorso",
		"Chest",
		"Ellipsoid",
		STONE,
		Vector3.new(15, 11.5, 11),
		Vector3.new(0, 0, -0.6)
	)
	piece(
		"UpperTorso",
		"Hump",
		"Ellipsoid",
		STONE_DARK,
		Vector3.new(18, 12.4, 14),
		Vector3.new(0, 4, 2.6)
	)
	piece(
		"UpperTorso",
		"Neck",
		"Ellipsoid",
		STONE_DARK,
		Vector3.new(9, 7.4, 9.4),
		Vector3.new(0, 2.2, -4.6),
		angles(24, 0, 0)
	)
	-- The furnace under the columns, seen only through the gaps.
	piece(
		"UpperTorso",
		"BackHeat",
		"Ellipsoid",
		HEAT_DEEP,
		Vector3.new(12.6, 5, 11.4),
		Vector3.new(0, 8, 3)
	)
	for index, column in
		{
			{ x = 0, z = 2.4, height = 7.5, width = 3.5 },
			{ x = -3.4, z = 0.8, height = 5.7, width = 3 },
			{ x = 3.5, z = 1.2, height = 6.3, width = 3.1 },
			{ x = -3.1, z = 4.6, height = 6.5, width = 3.2 },
			{ x = 3.2, z = 5, height = 5.3, width = 3 },
			{ x = 0.2, z = 6.2, height = 5.6, width = 3 },
			{ x = -0.3, z = -1.4, height = 4.6, width = 2.8 },
			{ x = -6.2, z = 3, height = 3.9, width = 2.6 },
			{ x = 6.4, z = 3.3, height = 3.5, width = 2.6 },
			{ x = -1.6, z = 8.6, height = 3.5, width = 2.5 },
			{ x = 2, z = 8.8, height = 3, width = 2.4 },
		}
	do
		-- They lean away from the middle of the back, like a dropped handful.
		local lean = angles((column.z - 2.6) * 5, index * 29, -column.x * 4)
		local base = Vector3.new(column.x, 8.2 - math.abs(column.x) * 0.42, column.z)
		piece(
			"UpperTorso",
			"Column",
			"Block",
			if index % 3 == 0 then COLUMN_PALE else COLUMN,
			Vector3.new(column.width, column.height, column.width),
			base + lean.UpVector * column.height * 0.3,
			lean
		)
		if index % 2 == 1 then
			piece(
				"UpperTorso",
				"ColumnMoss",
				"Block",
				MOSS,
				Vector3.new(column.width + 0.3, 0.7, column.width + 0.3),
				base + lean.UpVector * column.height * 0.8,
				lean
			)
		end
	end
	for _, side in { -1, 1 } do
		piece(
			"UpperTorso",
			"Shoulder",
			"Ellipsoid",
			STONE,
			Vector3.new(10, 9, 10),
			Vector3.new(side * 7.4, 2.6, -0.4)
		)
		piece(
			"UpperTorso",
			"ShoulderSlab",
			"Block",
			SLAB,
			Vector3.new(8.4, 2.1, 9.6),
			Vector3.new(side * 7.8, 6.8, -0.2),
			angles(6, side * 8, side * -20)
		)
		piece(
			"UpperTorso",
			"ShoulderSlabLow",
			"Block",
			SLAB_DARK,
			Vector3.new(7, 2, 8.6),
			Vector3.new(side * 11, 4, -0.2),
			angles(4, side * 4, side * -52)
		)
		piece(
			"UpperTorso",
			"ShoulderMoss",
			"Ellipsoid",
			MOSS,
			Vector3.new(5.6, 1.4, 5.4),
			Vector3.new(side * 7.2, 7.9, 0.6),
			angles(0, side * 20, side * -20)
		)
		piece(
			"UpperTorso",
			"ChestSlab",
			"Block",
			SLAB,
			Vector3.new(5.8, 5, 1.8),
			Vector3.new(side * 3.7, -0.4, -5.6),
			angles(-8, side * -20, side * 9)
		)
		piece(
			"UpperTorso",
			"RibSlab",
			"Block",
			SLAB_DARK,
			Vector3.new(5, 2.4, 1.6),
			Vector3.new(side * 3.9, -4, -4.6),
			angles(-20, side * -26, side * -8)
		)
	end
	-- Heat escaping through the split down its chest.
	for index, crack in
		{
			{ x = 0.2, y = 2, tilt = 14, length = 2.6 },
			{ x = -0.3, y = -0.2, tilt = -20, length = 2.6 },
			{ x = 0.2, y = -2.4, tilt = 16, length = 2.6 },
			{ x = 0, y = -4.4, tilt = -8, length = 2 },
		}
	do
		piece(
			"UpperTorso",
			"ChestHeat",
			"Block",
			if index % 2 == 1 then HEAT else HEAT_DEEP,
			Vector3.new(0.9, crack.length, 0.9),
			Vector3.new(crack.x, crack.y, -5.9 + math.abs(crack.y) * 0.1),
			angles(0, 0, crack.tilt)
		)
	end

	-- Three vents across the back of the hump, which only a flanker can see.
	for index, x in { -2.9, 0, 2.9 } do
		piece(
			"UpperTorso",
			"VentHeat",
			"Block",
			if index == 2 then HEAT else HEAT_DEEP,
			Vector3.new(1.7, 4.6, 1.5),
			Vector3.new(x, 5.2, 9.9 - math.abs(x) * 0.22),
			angles(-14, 0, x * -4)
		)
	end

	piece(
		"LowerTorso",
		"Belly",
		"Ellipsoid",
		STONE,
		Vector3.new(13, 8.6, 10),
		Vector3.new(0, 0.8, 0)
	)
	piece(
		"LowerTorso",
		"Hips",
		"Ellipsoid",
		STONE_DARK,
		Vector3.new(14, 7, 10.4),
		Vector3.new(0, -1.2, 0.8)
	)
	for index, width in { 7.4, 6.4 } do
		piece(
			"LowerTorso",
			"BellySlab",
			"Block",
			SLAB_DARK,
			Vector3.new(width, 2.2, 1.6),
			Vector3.new(0, 2.8 - index * 2.3, -4.7 + index * 0.2),
			angles(index * -6, 0, 0)
		)
	end
	spur("LowerTorso", "TailStub", SLAB_DARK, {
		Vector3.new(0, 0.4, 4.4),
		Vector3.new(0, -1.2, 8),
		Vector3.new(0, -3.4, 10.6),
	}, 4.6)

	-- Head: slung low and forward, a ram with a furnace behind the teeth.
	piece(
		"HeadAimPivot",
		"Skull",
		"Ellipsoid",
		STONE,
		Vector3.new(8.8, 6, 9),
		Vector3.new(0, -2.2, -6.8)
	)
	piece(
		"HeadAimPivot",
		"RamPlate",
		"Block",
		SLAB,
		Vector3.new(9, 3.4, 3),
		Vector3.new(0, -0.5, -10.4),
		angles(-24, 0, 0)
	)
	piece(
		"HeadAimPivot",
		"RamCrest",
		"Block",
		SLAB_DARK,
		Vector3.new(7, 2.4, 4.4),
		Vector3.new(0, 0.8, -7.4),
		angles(-10, 0, 0)
	)
	piece(
		"HeadAimPivot",
		"Muzzle",
		"Block",
		STONE_DARK,
		Vector3.new(6.2, 2.4, 3.6),
		Vector3.new(0, -2.9, -10.6)
	)
	piece(
		"HeadAimPivot",
		"MouthHeat",
		"Block",
		HEAT,
		Vector3.new(5.8, 0.7, 3.4),
		Vector3.new(0, -4.3, -10.4)
	)
	piece(
		"HeadAimPivot",
		"Jaw",
		"Block",
		SLAB_DARK,
		Vector3.new(7.4, 2, 7.4),
		Vector3.new(0, -5.5, -8.6),
		angles(4, 0, 0)
	)
	for _, side in { -1, 1 } do
		piece(
			"HeadAimPivot",
			"Eye",
			"Ellipsoid",
			EYE,
			Vector3.new(1.8, 1.5, 2),
			Vector3.new(side * 3.7, -2.1, -10.2),
			angles(0, side * -24, 0)
		)
		piece(
			"HeadAimPivot",
			"Cheek",
			"Block",
			SLAB,
			Vector3.new(1.8, 4.4, 5),
			Vector3.new(side * 4.4, -3.6, -6.8),
			angles(0, side * -10, side * 8)
		)
		-- Tusks that come round from the jaw, like a stag beetle's.
		spur("HeadAimPivot", "Tusk", TUSK, {
			Vector3.new(side * 3.8, -5.2, -8.8),
			Vector3.new(side * 6.6, -5.4, -11.4),
			Vector3.new(side * 6.2, -4.2, -14.4),
			Vector3.new(side * 4, -2.8, -16),
		}, 1.8)
		for tooth = 1, 2 do
			piece(
				"HeadAimPivot",
				"Tooth",
				"Block",
				TUSK,
				Vector3.new(1, 1.3, 1),
				Vector3.new(side * (tooth * 1.6 - 0.7), -4.4, -12.2),
				angles(0, 0, side * 6)
			)
		end
	end

	for _, side in { "Left", "Right" } do
		local sign = if side == "Left" then -1 else 1
		local upperArm, lowerArm, hand = `{side}UpperArm`, `{side}LowerArm`, `{side}Hand`
		piece(
			upperArm,
			"UpperArmShell",
			"Ellipsoid",
			STONE_DARK,
			Vector3.new(7.8, 10.4, 8.2),
			Vector3.new(sign * 2.4, -0.4, -0.4)
		)
		piece(
			upperArm,
			"UpperArmSlab",
			"Block",
			SLAB_DARK,
			Vector3.new(1.8, 5.2, 6),
			Vector3.new(sign * 5.9, -0.4, -0.4),
			angles(0, 0, sign * 6)
		)
		-- Forearms like pillars: they are what it walks on.
		piece(
			lowerArm,
			"ForearmShell",
			"Ellipsoid",
			STONE,
			Vector3.new(10, 14, 10.4),
			Vector3.new(sign * 3.2, -2.6, -1)
		)
		for index = 0, 2 do
			piece(
				lowerArm,
				"ForearmSlab",
				"Block",
				if index == 1 then SLAB_DARK else SLAB,
				Vector3.new(2, 4, 8.4 - index * 0.6),
				Vector3.new(sign * (7.6 - math.abs(index - 1) * 0.5), 1.4 - index * 3.9, -1),
				angles(0, 0, sign * (index - 1) * 12)
			)
		end
		piece(
			lowerArm,
			"ForearmHeat",
			"Block",
			HEAT_DEEP,
			Vector3.new(1.1, 7.6, 1),
			Vector3.new(sign * 2.4, -2.4, -6),
			angles(0, 0, sign * 9)
		)
		piece(
			lowerArm,
			"ForearmColumn",
			"Block",
			COLUMN,
			Vector3.new(2.6, 6.4, 2.6),
			Vector3.new(sign * 3.6, 1.8, 4),
			angles(28, 24, sign * -8)
		)
		piece(
			hand,
			"Fist",
			"Ellipsoid",
			STONE_DARK,
			Vector3.new(10.6, 7, 11),
			Vector3.new(sign * 3.2, -4.6, -1.2)
		)
		for finger = -1, 1 do
			piece(
				hand,
				"Knuckle",
				"Block",
				if finger == 0 then SLAB else SLAB_DARK,
				Vector3.new(3, 3.6, 3.4),
				Vector3.new(sign * 3.2 + finger * 3.2, -5, -6),
				angles(-14, finger * -14, 0)
			)
		end

		local upperLeg, lowerLeg, foot = `{side}UpperLeg`, `{side}LowerLeg`, `{side}Foot`
		piece(
			upperLeg,
			"ThighShell",
			"Ellipsoid",
			STONE_DARK,
			Vector3.new(8.4, 9.8, 9.2),
			Vector3.new(sign * 1.2, 0.2, 0)
		)
		piece(
			lowerLeg,
			"ShinShell",
			"Ellipsoid",
			STONE,
			Vector3.new(8, 8.4, 8.4),
			Vector3.new(sign * 1.2, 0, 0)
		)
		piece(
			lowerLeg,
			"KneeSlab",
			"Block",
			SLAB,
			Vector3.new(5.2, 4, 2),
			Vector3.new(sign * 1.2, 1.8, -3.8),
			angles(-12, 0, 0)
		)
		piece(
			foot,
			"FootShell",
			"Ellipsoid",
			STONE_DARK,
			Vector3.new(9, 4, 10.4),
			Vector3.new(sign * 1.2, 0, -0.8)
		)
		for toe = -1, 1 do
			piece(
				foot,
				"Toe",
				"Block",
				SLAB_DARK,
				Vector3.new(2.5, 2.2, 3.2),
				Vector3.new(sign * 1.2 + toe * 2.8, -0.5, -5.2),
				angles(-8, toe * -12, 0)
			)
		end
	end
end

return table.freeze(TectonBody)
