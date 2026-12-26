--!strict

-- How the props of assets/blender/props (the "battery" set) go together into each gun
-- at each tier. The server hangs the pieces on motors, clients place them flat for the
-- see-through preview, and both know from here where the barrels end.
--
-- Everything hung on a gun is measured from its axle, facing -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

export type Motion = "Spin" | "Slide" | "Drum" | "Hatch"

export type Piece = {
	prop: string,
	frame: CFrame,
	scale: number?,
	motion: Motion?,
}

export type Shape = {
	base: string?,
	-- The part that turns with it.
	top: string?,
	axle: number,
	pieces: { Piece },
	-- Where shots leave it, in turn.
	tips: { Vector3 },
	-- How far it kicks, and how big its flash is.
	kick: number,
	flash: number,
	-- Stands still: neither turns nor tips.
	fixed: boolean?,
	-- Room above the ground for whatever is written over it.
	height: number,
}

export type Placed = {
	part: BasePart,
	glow: BasePart?,
	-- What carries it: the ground, the turning top, or the tipping gun.
	hold: "Ground" | "Top" | "Gun",
	motion: Motion?,
	frame: CFrame,
}

local BACK = CFrame.Angles(0, math.pi, 0)

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local HATCH_ROWS = { -5.55, -1.85, 1.85, 5.55 }
local hatches = {} :: { Piece }
local cells = {} :: { Vector3 }
for _, z in HATCH_ROWS do
	for _, side in { 1, -1 } do
		table.insert(hatches, {
			prop = "SiloHatch",
			frame = at(6.3 * side, 0, z) * (if side < 0 then BACK else CFrame.identity),
			motion = "Hatch" :: Motion,
		})
		table.insert(cells, Vector3.new(3.5 * side, 0, z))
	end
end

local SHAPES: { [string]: { Shape } } = {
	MachineGun = {
		{
			base = "GunBaseA",
			top = "SentryTop",
			axle = 7,
			pieces = { { prop = "SentryGun", frame = at(0, 0, 0) } },
			tips = { Vector3.new(0, 0.1, -11) },
			kick = 0.7,
			flash = 2.6,
			height = 12,
		},
		{
			base = "GunBaseB",
			top = "TwinTop",
			axle = 7.4,
			pieces = { { prop = "TwinGun", frame = at(0, 0, 0) } },
			tips = { Vector3.new(-1.75, 0.3, -14), Vector3.new(1.75, 0.3, -14) },
			kick = 0.8,
			flash = 3.2,
			height = 13,
		},
		{
			base = "GunBaseC",
			top = "FlakTop",
			axle = 8.4,
			pieces = { { prop = "FlakGun", frame = at(0, 0, 0) } },
			tips = {
				Vector3.new(-2.7, 1.55, -18),
				Vector3.new(2.7, -1.55, -18),
				Vector3.new(2.7, 1.55, -18),
				Vector3.new(-2.7, -1.55, -18),
			},
			kick = 1.3,
			flash = 4.4,
			height = 16,
		},
	},
	Minigun = {
		{
			base = "GunBaseA",
			top = "WhirlTop",
			axle = 7.6,
			pieces = {
				{ prop = "WhirlGun", frame = at(0, 0, 0) },
				{ prop = "WhirlBarrels", frame = at(0, 0, -1.8), motion = "Spin" },
			},
			tips = { Vector3.new(0, 0.7, -9.8) },
			kick = 0.25,
			flash = 2.2,
			height = 12,
		},
		{
			base = "GunBaseB",
			top = "TwinWhirlTop",
			axle = 7,
			pieces = {
				{ prop = "TwinWhirlGun", frame = at(0, 0, 0) },
				{
					prop = "WhirlBarrels",
					frame = at(-6.4, 0, -2.1),
					scale = 1.3,
					motion = "Spin",
				},
				{
					prop = "WhirlBarrels",
					frame = at(6.4, 0, -2.1),
					scale = 1.3,
					motion = "Spin",
				},
			},
			tips = { Vector3.new(-6.4, 0.9, -12.5), Vector3.new(6.4, 0.9, -12.5) },
			kick = 0.3,
			flash = 2.7,
			height = 14,
		},
		{
			base = "GunBaseC",
			top = "StormTop",
			axle = 9,
			pieces = {
				{ prop = "StormGun", frame = at(0, 0, 0) },
				{ prop = "StormBarrels", frame = at(-7.6, 0, -2.6), motion = "Spin" },
				{ prop = "StormBarrels", frame = at(7.6, 0, -2.6), motion = "Spin" },
			},
			tips = { Vector3.new(-7.6, 1.6, -14.1), Vector3.new(7.6, 1.6, -14.1) },
			kick = 0.4,
			flash = 3.6,
			height = 20,
		},
	},
	Cannon = {
		{
			base = "GunBaseA",
			top = "HowitzerTop",
			axle = 6.6,
			pieces = {
				{ prop = "HowitzerCradle", frame = at(0, 0, 0) },
				{ prop = "HowitzerBarrel", frame = at(0, 0, 0), motion = "Slide" },
			},
			tips = { Vector3.new(0, 0, -15) },
			kick = 4,
			flash = 6.5,
			height = 12,
		},
		{
			base = "GunBaseB",
			top = "LongGunTop",
			axle = 6.4,
			pieces = {
				{ prop = "LongGunCradle", frame = at(0, 0, 0) },
				{ prop = "LongGunBarrel", frame = at(0, 0, 0), motion = "Slide" },
			},
			tips = { Vector3.new(0, 0, -29.5) },
			kick = 6,
			flash = 9,
			height = 14,
		},
		{
			base = "GunBaseC",
			top = "AutoCannonTop",
			axle = 10.4,
			pieces = {
				{ prop = "AutoCannonCradle", frame = at(0, 0, 0) },
				{ prop = "AutoCannonBarrel", frame = at(0, 0, 0), motion = "Slide" },
				{ prop = "AutoCannonDrum", frame = at(0, 0, 7), motion = "Drum" },
			},
			tips = { Vector3.new(0, 0, -40) },
			kick = 5,
			flash = 7.5,
			height = 17,
		},
	},
	Rocket = {
		{
			base = "GunBaseA",
			top = "PodTop",
			axle = 9.6,
			pieces = { { prop = "PodLauncher", frame = at(0, 0, 0) } },
			tips = {
				Vector3.new(-4.7, 1.25, -4.8),
				Vector3.new(4.7, 1.25, -4.8),
				Vector3.new(-4.7, -1.25, -4.8),
				Vector3.new(4.7, -1.25, -4.8),
			},
			kick = 0.8,
			flash = 4.5,
			height = 15,
		},
		{
			base = "GunBaseB",
			top = "RackTop",
			axle = 8.8,
			pieces = { { prop = "RackLauncher", frame = at(0, 0, 0) } },
			tips = {
				Vector3.new(-4.8, 2.6, -6),
				Vector3.new(1.6, -0.6, -6),
				Vector3.new(-1.6, 2.6, -6),
				Vector3.new(4.8, -0.6, -6),
				Vector3.new(1.6, 2.6, -6),
				Vector3.new(-4.8, -0.6, -6),
				Vector3.new(4.8, 2.6, -6),
				Vector3.new(-1.6, -0.6, -6),
			},
			kick = 0.7,
			flash = 5,
			height = 20,
		},
		{
			base = "SiloBlock",
			top = nil,
			axle = 7.9,
			pieces = hatches,
			tips = cells,
			kick = 0,
			flash = 5.5,
			fixed = true,
			height = 15,
		},
	},
}

local GunShape = {}

-- How far above the ground a gun's pivot sits, so that whatever is measured to a gun is
-- measured to its middle.
GunShape.PivotHeight = 5

function GunShape.Get(kind: any, tier: any): Shape?
	local tiers = if type(kind) == "string" then SHAPES[kind] else nil
	if not tiers then
		return nil
	end
	local index = if type(tier) == "number" then math.floor(tier) else 1
	return tiers[math.clamp(index, 1, #tiers)]
end

-- Every piece of a gun at rest, standing on `foot` and facing the way it faces.
function GunShape.Place(shape: Shape, foot: CFrame, parent: Instance, glow: Color3?): { Placed }
	local placed = {} :: { Placed }
	local function add(
		name: string,
		frame: CFrame,
		hold: "Ground" | "Top" | "Gun",
		scale: number?,
		motion: Motion?
	)
		local part = PropPieces.Place(name, foot * frame, parent, scale)
		local lit: BasePart? = nil
		if PropPieces.Has(`{name}_Glow`) then
			lit = PropPieces.Place(`{name}_Glow`, foot * frame, parent, scale);
			(lit :: BasePart).Color = glow or Color3.new(1, 1, 1)
		end
		table.insert(
			placed,
			{ part = part, glow = lit, hold = hold, motion = motion, frame = frame }
		)
	end
	if shape.base then
		add(shape.base, CFrame.identity, "Ground")
	end
	if shape.top then
		add(shape.top, CFrame.identity, "Top")
	end
	for _, piece in shape.pieces do
		add(
			piece.prop,
			CFrame.new(0, shape.axle, 0) * piece.frame,
			if shape.fixed then "Ground" else "Gun",
			piece.scale,
			piece.motion
		)
	end
	return placed
end

return table.freeze(GunShape)
