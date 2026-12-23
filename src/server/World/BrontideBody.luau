--!strict

-- Brontide: distant thunder on two legs. A hunched storm bull with a thundercloud
-- for a mane, wide horns with lightning strung between them, and a short tufted
-- tail. It has no back spines and no long finned tail on purpose: glowing spines
-- on a dark upright reptile belong to somebody else's monster.
-- Every piece hangs off the player's (hidden) R15 rig, so stock animation and
-- the client-side attack poses drive it. Units are the 4x reference avatar.
local BodyKit = require(script.Parent.BodyKit)

local BrontideBody = {}

type Finish = BodyKit.Finish

local rgb = Color3.fromRGB
local HIDE: Finish = { color = rgb(98, 82, 128), material = Enum.Material.Slate }
local HIDE_DARK: Finish = { color = rgb(72, 60, 100), material = Enum.Material.Slate }
local PLATE: Finish = { color = rgb(132, 126, 146), material = Enum.Material.Basalt }
local PLATE_DARK: Finish = { color = rgb(92, 86, 108), material = Enum.Material.Basalt }
local UNDER: Finish = { color = rgb(196, 176, 158), material = Enum.Material.Limestone }
local BONE: Finish = { color = rgb(232, 218, 190), material = Enum.Material.SmoothPlastic }
local CLOUD: Finish = { color = rgb(226, 224, 238), material = Enum.Material.SmoothPlastic }
local CLOUD_MID: Finish = { color = rgb(182, 178, 208), material = Enum.Material.SmoothPlastic }
local CLOUD_DARK: Finish = { color = rgb(124, 116, 156), material = Enum.Material.SmoothPlastic }
local BOLT: Finish = { color = rgb(160, 108, 255), material = Enum.Material.Neon }
local EYE: Finish = { color = rgb(255, 206, 72), material = Enum.Material.Neon }
local MOUTH: Finish = { color = rgb(76, 34, 40), material = Enum.Material.SmoothPlastic }

local angles = BodyKit.Angles

function BrontideBody.Attach(attach: BodyKit.Attach)
	local piece, spur = BodyKit.Tools(attach)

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
	end

	-- The mane: a thunderhead piled over the neck, shoulders and upper back.
	for _, side in { -1, 1 } do
		for _, puff in
			{
				{ size = 7.4, x = 3.1, y = 8.2, z = 1.4, finish = CLOUD },
				{ size = 6.4, x = 6.7, y = 7.1, z = 1.6, finish = CLOUD },
				{ size = 5.2, x = 9, y = 5.4, z = 1.8, finish = CLOUD_MID },
				{ size = 6.8, x = 2.6, y = 6.4, z = 5.6, finish = CLOUD_MID },
				{ size = 6, x = 6.2, y = 4.8, z = 5, finish = CLOUD_MID },
				{ size = 5.8, x = 2.4, y = 2.6, z = 7, finish = CLOUD_DARK },
				{ size = 4.6, x = 5.4, y = 1.6, z = 5.8, finish = CLOUD_DARK },
				{ size = 4.6, x = 4.6, y = 6.2, z = -2.4, finish = CLOUD },
			}
		do
			piece(
				"UpperTorso",
				"CloudMane",
				"Ellipsoid",
				puff.finish,
				Vector3.new(puff.size, puff.size * 0.84, puff.size),
				Vector3.new(side * puff.x, puff.y, puff.z)
			)
		end
		-- Lightning caught in the cloud, running down either shoulder.
		spur("UpperTorso", "CloudBolt", BOLT, {
			Vector3.new(side * 5, 10.2, 1.8),
			Vector3.new(side * 6.8, 8.6, 4.4),
			Vector3.new(side * 5.4, 7, 6.8),
			Vector3.new(side * 7.6, 4.2, 7.4),
		}, 0.85)
	end
	piece(
		"UpperTorso",
		"CloudCrown",
		"Ellipsoid",
		CLOUD,
		Vector3.new(8, 6.6, 7.4),
		Vector3.new(0, 9.4, 3)
	)
	spur("UpperTorso", "CloudBolt", BOLT, {
		Vector3.new(0.6, 9.4, 6.2),
		Vector3.new(-1.4, 7, 8.6),
		Vector3.new(1.2, 5.4, 9.2),
		Vector3.new(-0.6, 1.4, 10.4),
	}, 0.95)
	piece(
		"UpperTorso",
		"StormHeart",
		"Block",
		BOLT,
		Vector3.new(3, 3, 1.4),
		Vector3.new(0, 1.1, -5.4),
		angles(0, 0, 45)
	)
	piece(
		"UpperTorso",
		"StormHeartRim",
		"Block",
		PLATE_DARK,
		Vector3.new(4.4, 4.4, 1.2),
		Vector3.new(0, 1.1, -4.9),
		angles(0, 0, 45)
	)

	-- The same power knotted between the shoulder blades, for anyone behind it.
	for _, tilt in { 0, 60, 120 } do
		piece(
			"UpperTorso",
			"StormKnot",
			"Block",
			BOLT,
			Vector3.new(1.3, 5.6, 1.3),
			Vector3.new(0, 4.6, 9.2),
			angles(0, 0, tilt)
		)
	end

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
		Vector3.new(5.2, 2.8, 4.8),
		Vector3.new(0, 0.1, -5.6),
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
		piece(
			"HeadAimPivot",
			"HornBase",
			"Ellipsoid",
			PLATE_DARK,
			Vector3.new(3.4, 3, 3),
			Vector3.new(side * 3, 2.4, -1.4)
		)
		spur("HeadAimPivot", "Horn", BONE, {
			Vector3.new(side * 3, 2.4, -1.4),
			Vector3.new(side * 7.4, 2.6, -2),
			Vector3.new(side * 10, 5.2, -3),
			Vector3.new(side * 9.4, 9.4, -4.2),
		}, 2.5)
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
			"Nostril",
			"Ellipsoid",
			MOUTH,
			Vector3.new(0.9, 0.7, 0.5),
			Vector3.new(side * 1.3, 0.7, -8)
		)
		piece(
			"HeadAimPivot",
			"Forelock",
			"Ellipsoid",
			CLOUD,
			Vector3.new(3.8, 3, 4),
			Vector3.new(side * 1.3, 3.6, -0.8)
		)
	end
	-- The arc between the horns: Brontide's signature from any direction.
	spur("HeadAimPivot", "HornArc", BOLT, {
		Vector3.new(-9.4, 8.6, -4),
		Vector3.new(-6, 10.2, -3.4),
		Vector3.new(-3.4, 8.2, -4.2),
		Vector3.new(0, 10.4, -3.6),
	}, 0.55)
	spur("HeadAimPivot", "HornArc", BOLT, {
		Vector3.new(9.4, 8.6, -4),
		Vector3.new(5.6, 7.8, -3.4),
		Vector3.new(3, 10.4, -4.2),
		Vector3.new(0, 10.4, -3.6),
	}, 0.55)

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
		for cuff = 0, 2 do
			local around = angles(0, cuff * 120 + 30, 0)
			piece(
				lowerArm,
				"CloudCuff",
				"Ellipsoid",
				if cuff == 1 then CLOUD else CLOUD_MID,
				Vector3.new(4.4, 3.2, 4.4),
				Vector3.new(sign * 0.5, 3, 0) + around.LookVector * 2.4
			)
		end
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

	-- Tail: short and roped like a bull's, with a scrap of cloud on the end.
	local previous = Vector3.new(0, 0.6, 3.4)
	for index = 1, 4 do
		local center = Vector3.new(0, 0.2 - index * index * 0.34, 4 + index * 1.9)
		local width = 3.4 - index * 0.45
		piece(
			"LowerTorso",
			`Tail{index}`,
			"Ellipsoid",
			if index % 2 == 0 then HIDE else HIDE_DARK,
			Vector3.new(width, width, 3.8),
			center,
			CFrame.lookAt(center, previous).Rotation
		)
		previous = center
	end
	for _, tuft in
		{
			{ size = 3.8, offset = Vector3.new(0, -1.2, 1), finish = CLOUD },
			{ size = 3, offset = Vector3.new(1.2, -2.6, 1.2), finish = CLOUD_MID },
			{ size = 2.8, offset = Vector3.new(-1.1, -3, 1), finish = CLOUD_DARK },
		}
	do
		piece(
			"LowerTorso",
			"TailTuft",
			"Ellipsoid",
			tuft.finish,
			Vector3.new(tuft.size, tuft.size * 1.15, tuft.size),
			previous + tuft.offset
		)
	end
end

return table.freeze(BrontideBody)
