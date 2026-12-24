--!strict

-- The pieces an evolved kaiju grows, one kind for each upgrade, and where they sit
-- on each body. Units are the 4x reference avatar, like the bodies themselves;
-- pieces come from assets/blender/props. None of them can be hit: a shot goes
-- through to the hide, and the weak spots stay in the open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuBody = require(script.Parent.KaijuBody)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

type Growth = {
	piece: string,
	limb: string,
	at: Vector3,
	turn: Vector3?,
	size: number,
	-- Also on the other side, turned about.
	pair: boolean?,
}

local GrowthRig = {}

local v3 = Vector3.new
local GROWTHS: { [string]: { [string]: { Growth } } } = {
	brontide = {
		[KaijuGrowth.Smash] = {
			{
				piece = "GrowthFist",
				limb = "Hand",
				at = v3(0.3, -1.4, -1),
				size = 0.95,
				pair = true,
			},
		},
		[KaijuGrowth.Power] = {
			{
				piece = "GrowthCrystal",
				limb = "UpperTorso",
				at = v3(4.6, 9.2, 5.6),
				turn = v3(0, 0, -16),
				size = 0.8,
				pair = true,
			},
		},
		[KaijuGrowth.Hide] = {
			{
				piece = "GrowthPlate",
				limb = "UpperArm",
				at = v3(2.4, 1.4, 0),
				size = 0.72,
				pair = true,
			},
			{
				piece = "GrowthPlate",
				limb = "UpperLeg",
				at = v3(2.8, 0.6, 0),
				size = 0.66,
				pair = true,
			},
		},
		[KaijuGrowth.Core] = {
			{ piece = "GrowthCore", limb = "LowerTorso", at = v3(0, 0.4, -3.7), size = 0.72 },
		},
		[KaijuGrowth.Stride] = {
			{
				piece = "GrowthSpur",
				limb = "LowerLeg",
				at = v3(0.4, 0.4, 2.4),
				size = 0.9,
				pair = true,
			},
		},
		[KaijuGrowth.Pulse] = {
			{
				piece = "GrowthRod",
				limb = "UpperTorso",
				at = v3(8.4, 8.6, 2.6),
				turn = v3(0, 0, -24),
				size = 0.8,
				pair = true,
			},
		},
	},
	tecton = {
		[KaijuGrowth.Smash] = {
			{
				piece = "GrowthFist",
				limb = "Hand",
				at = v3(3.2, -4.6, -1.8),
				size = 1.5,
				pair = true,
			},
		},
		[KaijuGrowth.Power] = {
			{
				piece = "GrowthCrystal",
				limb = "UpperTorso",
				at = v3(5.6, 13, 5.4),
				turn = v3(0, 0, -14),
				size = 0.95,
				pair = true,
			},
		},
		[KaijuGrowth.Hide] = {
			{
				piece = "GrowthPlate",
				limb = "UpperArm",
				at = v3(5, 1, -0.4),
				size = 0.92,
				pair = true,
			},
			{
				piece = "GrowthPlate",
				limb = "UpperLeg",
				at = v3(4.4, 0.4, 0),
				size = 0.72,
				pair = true,
			},
		},
		[KaijuGrowth.Core] = {
			{ piece = "GrowthCore", limb = "LowerTorso", at = v3(0, -0.8, -4.7), size = 0.8 },
		},
		[KaijuGrowth.Stride] = {
			{
				piece = "GrowthSpur",
				limb = "LowerLeg",
				at = v3(1.2, 0.6, 3.6),
				size = 1,
				pair = true,
			},
		},
		[KaijuGrowth.Pulse] = {
			{
				piece = "GrowthRod",
				limb = "UpperTorso",
				at = v3(10.5, 8.8, 1.4),
				turn = v3(0, 0, -26),
				size = 0.95,
				pair = true,
			},
		},
	},
	maelgrim = {
		[KaijuGrowth.Smash] = {
			{
				piece = "GrowthFist",
				limb = "Hand",
				at = v3(0, -1.8, -1),
				size = 1.15,
				pair = true,
			},
		},
		[KaijuGrowth.Power] = {
			{
				piece = "GrowthCrystal",
				limb = "UpperTorso",
				at = v3(5, 11, 4.6),
				turn = v3(0, 0, -18),
				size = 0.85,
				pair = true,
			},
		},
		[KaijuGrowth.Hide] = {
			{
				piece = "GrowthPlate",
				limb = "UpperArm",
				at = v3(3.4, 1.2, 0),
				size = 0.8,
				pair = true,
			},
			{
				piece = "GrowthPlate",
				limb = "UpperLeg",
				at = v3(3.4, 0.6, 0),
				size = 0.7,
				pair = true,
			},
		},
		[KaijuGrowth.Core] = {
			{ piece = "GrowthCore", limb = "LowerTorso", at = v3(0, 0, -4.4), size = 0.72 },
		},
		[KaijuGrowth.Stride] = {
			{
				piece = "GrowthSpur",
				limb = "LowerLeg",
				at = v3(0.6, 0.4, 3.2),
				size = 0.92,
				pair = true,
			},
		},
		[KaijuGrowth.Pulse] = {
			{
				piece = "GrowthRod",
				limb = "UpperTorso",
				at = v3(8.6, 7.4, 3.4),
				turn = v3(0, 0, -30),
				size = 0.85,
				pair = true,
			},
		},
	},
}
-- What burns inside them, and the shade of the stone around it.
local GLOWS: { [string]: Color3 } = {
	brontide = Color3.fromRGB(196, 124, 255),
	tecton = Color3.fromRGB(255, 118, 22),
	maelgrim = Color3.fromRGB(70, 255, 226),
}
local STONES: { [string]: Color3 } = {
	brontide = Color3.fromRGB(214, 206, 232),
	tecton = Color3.fromRGB(150, 144, 150),
	maelgrim = Color3.fromRGB(150, 178, 176),
}
-- Limbs that come in twos.
local SIDED =
	{ Hand = true, UpperArm = true, LowerArm = true, UpperLeg = true, LowerLeg = true, Foot = true }

local function trail(part: BasePart, color: Color3)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, part.Size.Y * 0.4, 0)
	bottom.Position = Vector3.new(0, -part.Size.Y * 0.4, 0)
	local streak = Instance.new("Trail")
	streak.Attachment0, streak.Attachment1 = top, bottom
	streak.Color = ColorSequence.new(color)
	streak.LightEmission = 1
	streak.LightInfluence = 0
	streak.Lifetime = 0.5
	streak.MinLength = 1
	streak.Transparency = NumberSequence.new(0.35, 1)
	for _, piece in { top, bottom, streak } :: { Instance } do
		piece.Parent = part
	end
end

-- Calls `fit` with every piece of one upgrade, sized for `scale`.
function GrowthRig.Attach(kindId: string, growthId: string, scale: number, fit: KaijuBody.Fit)
	local growths = GROWTHS[kindId]
	local glow, stone = GLOWS[kindId], STONES[kindId]
	for _, growth in if growths then growths[growthId] or {} else {} do
		local turn = growth.turn or Vector3.zero
		for _, side in if growth.pair then { 1, -1 } else { 1 } do
			local limb = if SIDED[growth.limb]
				then `{if side > 0 then "Right" else "Left"}{growth.limb}`
				else growth.limb
			local at = CFrame.new(growth.at * v3(side, 1, 1) * scale)
				* CFrame.Angles(0, 0, math.rad(turn.Z) * side)
			if side < 0 and growth.piece == "GrowthPlate" then
				-- Its outside is on its right.
				at *= CFrame.Angles(0, math.pi, 0)
			end
			local names = { growth.piece }
			if growth.piece ~= "GrowthPlate" then
				table.insert(names, `{growth.piece}_Glow`)
			end
			for _, name in names do
				local part = PropPieces.Place(name, CFrame.identity, nil, growth.size * scale)
				local offset = at * part.PivotOffset:Inverse()
				part.Name = `Growth_{name}`
				part.Massless = true
				if string.find(name, "_Glow", 1, true) then
					part.Color = glow
					if growthId == KaijuGrowth.Stride then
						trail(part, glow)
					end
				else
					local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
					if sheet then
						sheet.Color = stone
					end
				end
				fit(limb, part, offset)
			end
		end
	end
end

return table.freeze(GrowthRig)
