--!strict

-- Where everything stands that makes the lobby deck a place: the paint on the plates,
-- the flight line with its covered gunship, the motor pool, the stores, the control
-- room behind the gate, the masts in the far corners and the rocks round the kaiju.
-- Only numbers are worked out here, so that a test can check them without Studio.
-- LobbyDressing makes the parts. Lengths are in studs from the middle of the deck's
-- top: X is to the right of somebody who has just arrived, and they look along -Z.

export type Motion = {
	kind: "Turns" | "Waves",
	-- Turns: radians a second. Waves: how fast it flaps.
	rate: number,
	phase: number,
	-- Waves only: how far it goes to each side.
	swing: number,
}
export type Piece = {
	name: string,
	shape: "Block" | "Cylinder",
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean,
	-- There to be walked into, not to be seen.
	hidden: boolean,
	transparency: number,
	shadow: boolean,
	-- What it is allowed to touch: the bare deck, or the plinth it decorates.
	on: "Deck" | "Plinth",
	-- What it turns about, from its own middle, if that is not its middle.
	pivot: CFrame?,
	moves: Motion?,
}
export type Prop = {
	prop: string,
	name: string,
	-- Where its foot goes. It faces LookVector.
	frame: CFrame,
	scale: number,
	shadow: boolean,
	-- What it is allowed to touch: the bare deck, or the plinth it decorates.
	on: "Deck" | "Plinth",
	moves: Motion?,
}
export type Light = {
	name: string,
	kind: "Spot" | "Point" | "Surface",
	-- Shines along LookVector.
	frame: CFrame,
	-- Of what holds it, which nobody sees.
	size: Vector3,
	color: Color3,
	brightness: number,
	range: number,
	angle: number,
	shadows: boolean,
}
export type Plan = {
	pieces: { Piece },
	props: { Prop },
	lights: { Light },
	-- Where a wisp of steam comes out.
	steam: { Vector3 },
}
-- What the deck already has, as LobbyDeck built it.
export type Deck = {
	arrival: Vector3,
	pad: Vector3,
	-- Each looks at the arrival ring.
	plinths: { CFrame },
}

local LobbyDressingPlan = {}

-- The most parts and lights all of this may come to.
LobbyDressingPlan.MostParts = 450
LobbyDressingPlan.MostLights = 8
LobbyDressingPlan.MostShadowLights = 2
-- Nothing stands this near the line from the arrival ring to the pad.
LobbyDressingPlan.WalkwayHalfWidth = 12
-- Paint is no thicker than this, and what hangs over the walkway no lower.
LobbyDressingPlan.PaintTop = 0.3
LobbyDressingPlan.HeadRoom = 9

-- How big each prop is, and where its middle is from its foot (src/world/Props.rbxm).
LobbyDressingPlan.Props = table.freeze({
	Gunship = { size = Vector3.new(15.7, 13.2, 34.4), middle = Vector3.new(0, 6.5, 5.1) },
	HeliBlades = { size = Vector3.new(27.8, 1.2, 27.8), middle = Vector3.new(0, 0.1, 0) },
	TailBlades = { size = Vector3.new(0.6, 6, 6), middle = Vector3.new(0.1, 0, 0) },
	Buggy = { size = Vector3.new(9, 7.4, 13.4), middle = Vector3.new(0, 4.9, -0.5) },
	BuggyWheel = { size = Vector3.new(2.2, 3.6, 3.8), middle = Vector3.zero },
	WorksCrate = { size = Vector3.new(6.4, 5.2, 5.6), middle = Vector3.new(0.1, 2.6, 0) },
	AirRadar = { size = Vector3.new(9.6, 26, 9.6), middle = Vector3.new(0, 13, 0) },
	AirRadarDish = { size = Vector3.new(18.3, 10.2, 11), middle = Vector3.new(0, 5.1, -1.6) },
	CoralBrain = { size = Vector3.new(11.9, 4.9, 9.7), middle = Vector3.new(1, 2.2, -0.6) },
	CoralTube = { size = Vector3.new(6.6, 8.4, 6.5), middle = Vector3.new(0.6, 3.5, -0.1) },
	CoralBranch = { size = Vector3.new(15.1, 10.9, 15), middle = Vector3.new(-0.3, 4.5, 0.6) },
	ReefRock = { size = Vector3.new(20.3, 13.2, 16.7), middle = Vector3.new(0.6, 4.5, 1.4) },
	MoonBoulder = { size = Vector3.new(16.8, 10.8, 13.5), middle = Vector3.new(0.8, 3.2, 0.3) },
	MoonSlab = { size = Vector3.new(19.5, 8.9, 15), middle = Vector3.new(-0.8, 3.4, 0.8) },
	MoonCrystalSmall = { size = Vector3.new(8, 4.5, 7.7), middle = Vector3.new(0, 1.5, 0) },
}) :: { [string]: { size: Vector3, middle: Vector3 } }

local rgb = Color3.fromRGB
-- The commander's side: painted steel, yellow and white with black, and worn.
local YELLOW, WHITE, BLACK = rgb(226, 178, 34), rgb(220, 218, 208), rgb(30, 28, 26)
local STEEL, DARK, PALE = rgb(112, 113, 110), rgb(66, 64, 61), rgb(196, 194, 184)
local RUST, CANVAS, WOOD = rgb(140, 70, 48), rgb(104, 104, 78), rgb(150, 116, 62)
local RUBBER, DENT, BARE = rgb(34, 33, 32), rgb(46, 43, 41), rgb(170, 172, 172)
local SCUFF = rgb(58, 56, 54)
local WARM, AMBER = rgb(255, 214, 150), rgb(255, 170, 40)
-- What the kaiju stand in: storm slate, lava rock and its glow.
local SLATE, BASALT, EMBER = rgb(84, 86, 96), rgb(52, 46, 44), rgb(255, 120, 40)

-- One coat of paint. The next coat lies this much higher, so that none flickers.
local COAT = 0.06
local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal

type Maker = { plan: Plan }

local function turned(x: number, z: number, degrees: number): CFrame
	return CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(degrees), 0)
end

local function block(
	make: Maker,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material
): Piece
	local piece: Piece = {
		name = name,
		shape = "Block",
		size = size,
		frame = frame,
		color = color,
		material = material,
		collide = false,
		hidden = false,
		transparency = 0,
		shadow = false,
		on = "Deck",
		pivot = nil,
		moves = nil,
	}
	table.insert(make.plan.pieces, piece)
	return piece
end

-- Upright, with its middle at `at`.
local function drum(
	make: Maker,
	name: string,
	diameter: number,
	height: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material
): Piece
	local piece = block(
		make,
		name,
		Vector3.new(height, diameter, diameter),
		at * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material
	)
	piece.shape = "Cylinder"
	return piece
end

-- Stops people walking through something.
local function solid(make: Maker, size: Vector3, frame: CFrame): Piece
	local piece = block(make, "Solid", size, frame, STEEL, SMOOTH)
	piece.collide = true
	piece.hidden = true
	piece.transparency = 1
	return piece
end

-- Flat on the plates. `frame` is on the deck; `long` is along its X.
local function paint(
	make: Maker,
	name: string,
	long: number,
	wide: number,
	frame: CFrame,
	color: Color3,
	coats: number
): Piece
	local thick = COAT * coats
	return block(
		make,
		name,
		Vector3.new(long, thick, wide),
		frame * CFrame.new(0, thick / 2, 0),
		color,
		SMOOTH
	)
end

local function paintedDisc(
	make: Maker,
	name: string,
	diameter: number,
	frame: CFrame,
	color: Color3,
	coats: number
): Piece
	local thick = COAT * coats
	return drum(make, name, diameter, thick, frame * CFrame.new(0, thick / 2, 0), color, SMOOTH)
end

-- A bar from one point to another: a rope, a leg, a length of tape.
local function rod(
	make: Maker,
	name: string,
	from: Vector3,
	to: Vector3,
	wide: number,
	tall: number,
	color: Color3,
	material: Enum.Material
): Piece
	return block(
		make,
		name,
		Vector3.new(wide, tall, (to - from).Magnitude),
		CFrame.lookAt((from + to) / 2, to),
		color,
		material
	)
end

local function prop(
	make: Maker,
	kind: string,
	name: string,
	frame: CFrame,
	scale: number,
	shadow: boolean?
): Prop
	local made: Prop = {
		prop = kind,
		name = name,
		frame = frame,
		scale = scale,
		shadow = shadow == true,
		on = "Deck",
		moves = nil,
	}
	table.insert(make.plan.props, made)
	return made
end

-- A figure as a stencil would leave it, read by somebody walking from the arrival ring.
local SEGMENTS: { [string]: { number } } = {
	a = { 0, -1, 1, 0 },
	g = { 0, 0, 1, 0 },
	d = { 0, 1, 1, 0 },
	f = { -1, -0.5, 0, 1 },
	b = { 1, -0.5, 0, 1 },
	e = { -1, 0.5, 0, 1 },
	c = { 1, 0.5, 0, 1 },
}
local FIGURES: { [number]: { string } } = {
	[1] = { "b", "c" },
	[2] = { "a", "b", "g", "e", "d" },
	[3] = { "a", "b", "g", "c", "d" },
}
local function figure(make: Maker, number: number, x: number, z: number)
	local wide, tall, stroke = 3, 6, 0.6
	for _, key in FIGURES[number] do
		local segment = SEGMENTS[key]
		local across = segment[3] == 1
		paint(
			make,
			"Figure",
			if across then wide else stroke,
			if across then stroke else tall / 2,
			CFrame.new(
				x + segment[1] * (wide - stroke) / 2,
				0,
				z + segment[2] * (tall - stroke) / 2
			),
			WHITE,
			1
		)
	end
end

-- Two strokes that point along `degrees`, with the gap a stencil leaves at the tip.
local function arrow(make: Maker, x: number, z: number, degrees: number)
	local frame = turned(x, z, degrees)
	for _, side in { -1, 1 } do
		paint(
			make,
			"Arrow",
			2.2,
			0.5,
			frame * CFrame.new(-0.3, 0, side * 1.05) * CFrame.Angles(0, math.rad(side * 40), 0),
			YELLOW,
			1
		)
	end
end

-- A steel pole with two lamps on a bar, which look at `target`.
local function floodlight(make: Maker, name: string, at: Vector3, target: Vector3, bright: number)
	local height = 15
	local frame = CFrame.lookAt(at, Vector3.new(target.X, at.Y, target.Z))
	block(make, "MastFoot", Vector3.new(2.2, 0.5, 2.2), frame * CFrame.new(0, 0.25, 0), DARK, METAL)
	block(
		make,
		"MastPole",
		Vector3.new(0.5, height, 0.5),
		frame * CFrame.new(0, height / 2, 0),
		STEEL,
		METAL
	).collide =
		true
	block(make, "MastBar", Vector3.new(4, 0.4, 0.4), frame * CFrame.new(0, height, 0), STEEL, METAL)
	local head = CFrame.lookAt(at + Vector3.new(0, height, 0), target)
	for _, side in { -1, 1 } do
		block(
			make,
			"MastLamp",
			Vector3.new(1.5, 1.1, 0.9),
			head * CFrame.new(side * 1.2, 0, -0.5),
			DARK,
			METAL
		)
		block(
			make,
			"MastGlass",
			Vector3.new(1.2, 0.8, 0.12),
			head * CFrame.new(side * 1.2, 0, -1),
			WARM,
			Enum.Material.Neon
		)
	end
	table.insert(
		make.plan.lights,
		{
			name = name,
			kind = "Spot",
			frame = head * CFrame.new(0, 0, -1.4),
			size = Vector3.new(0.4, 0.4, 0.4),
			color = WARM,
			brightness = bright,
			range = 42,
			angle = 74,
			shadows = false,
		} :: Light
	)
end

-- A pipe with a cap, and steam above it.
local function ventPipe(make: Maker, foot: CFrame, height: number)
	drum(make, "VentPipe", 1.5, height, foot * CFrame.new(0, height / 2, 0), DARK, METAL)
	drum(make, "VentCap", 2.3, 0.3, foot * CFrame.new(0, height + 0.35, 0), STEEL, METAL)
	table.insert(make.plan.steam, (foot * CFrame.new(0, height + 0.6, 0)).Position)
end

local function fuelDrum(make: Maker, x: number, z: number, color: Color3)
	drum(make, "FuelDrum", 2.4, 3.4, CFrame.new(x, 1.7, z), color, METAL)
	drum(make, "FuelDrumLid", 2, 0.12, CFrame.new(x, 3.42, z), DARK, METAL)
end

-- On its rim, or flat on the deck.
local function cableReel(make: Maker, foot: CFrame, standing: boolean)
	local frame = if standing
		then foot * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		else foot * CFrame.new(0, 1.3, 0)
	for _, side in { -1, 1 } do
		drum(
			make,
			"ReelCheek",
			4.4,
			0.4,
			frame * CFrame.new(0, side * 1.1, 0),
			WOOD,
			Enum.Material.WoodPlanks
		)
	end
	drum(make, "ReelCable", 2.6, 1.8, frame, RUBBER, SMOOTH)
end

-- White lines either side from the ring to the pad, and a striped bar to stop at.
local function planWalkway(make: Maker, deck: Deck)
	local ring, pad = deck.arrival.Z - 6, deck.pad.Z + 11
	local worn = { { 0, 0.28 }, { 0.31, 0.66 }, { 0.69, 1 } }
	for _, side in { -1, 1 } do
		for _, part in worn do
			local from = ring + (pad - ring) * part[1]
			local to = ring + (pad - ring) * part[2]
			paint(
				make,
				"WalkLine",
				0.5,
				math.abs(to - from),
				CFrame.new(side * 9.5, 0, (from + to) / 2),
				WHITE,
				1
			)
		end
	end
	local bar = CFrame.new(deck.pad.X, 0, deck.pad.Z + 13)
	paint(make, "HoldBar", 18, 1.4, bar, YELLOW, 1)
	for index = 0, 5 do
		paint(
			make,
			"HoldStripe",
			0.7,
			1.2,
			bar * CFrame.new(-7.5 + index * 3, 0, 0) * CFrame.Angles(0, math.rad(35), 0),
			BLACK,
			2
		)
	end
	-- To the glass deck on the right, and to the screen and the seats on the left.
	local lane = deck.pad.Z + 2
	for index = 0, 7 do
		paint(make, "LaneDash", 5, 0.5, CFrame.new(20.5 + index * 9.5, 0, lane), WHITE, 1)
	end
	arrow(make, 34.75, lane, 0)
	arrow(make, 72.75, lane, 0)
	for index = 0, 2 do
		paint(make, "LaneDash", 5, 0.5, CFrame.new(-16.5 - index * 9.5, 0, 29), WHITE, 1)
	end
	arrow(make, -30.75, 29, 180)
end

-- One of them has stood here. The crew have roped it off.
local function planFootprint(make: Maker)
	local foot = turned(-27, -6, 197.5)
	local sole = foot * CFrame.new(0, 0, 1.5)
	paintedDisc(make, "PrintSole", 9, sole, DENT, 1)
	paintedDisc(make, "PrintHeel", 6, foot * CFrame.new(0, 0, 6), DENT, 1)
	for _, degrees in { -28, 0, 28 } do
		local toe = sole * CFrame.Angles(0, math.rad(degrees), 0)
		paint(make, "PrintToe", 2.6, 5, toe * CFrame.new(0, 0, -6.5), DENT, 1)
		paintedDisc(make, "PrintToeTip", 2.6, toe * CFrame.new(0, 0, -9), DENT, 1)
		paint(make, "PrintClaw", 0.8, 3.6, toe * CFrame.new(0, 0, -12.4), BARE, 1).material = METAL
	end
	-- Plates that it bent up at the edges.
	for index, lip in { { -4.6, 3, 70 }, { 4.9, 1, -65 }, { 1.2, 9.6, 10 } } do
		block(
			make,
			"PrintLip",
			Vector3.new(3.2, 0.2, 1.1),
			foot
				* CFrame.new(lip[1], 0.24, lip[2])
				* CFrame.Angles(0, math.rad(lip[3]), 0)
				* CFrame.Angles(math.rad(9 + index * 2), 0, 0),
			STEEL,
			Enum.Material.DiamondPlate
		)
	end
	local corners = { { -8, -14.5 }, { 8, -14.5 }, { 8, 10.5 }, { -8, 10.5 } }
	local posts = {}
	for _, corner in corners do
		local at = (foot * CFrame.new(corner[1], 0, corner[2])).Position
		table.insert(posts, at)
		block(
			make,
			"CordonPost",
			Vector3.new(0.4, 3, 0.4),
			CFrame.new(at.X, 1.5, at.Z),
			YELLOW,
			METAL
		)
		drum(make, "CordonFoot", 1.3, 0.2, CFrame.new(at.X, 0.1, at.Z), BLACK, METAL)
	end
	-- Open towards the walkway, so that nobody thinks the deck is closed.
	for index = 2, 4 do
		local up = Vector3.new(0, 2.5, 0)
		rod(
			make,
			"CordonTape",
			posts[index] + up,
			posts[index % 4 + 1] + up,
			0.08,
			0.45,
			YELLOW,
			Enum.Material.Fabric
		)
	end
	-- And where another dragged its claws, on the other side.
	for index = -1, 1 do
		local gouge = turned(28 + index * 2.6, -19, 20 + index * 5)
		paint(make, "Gouge", 0.9, 15 - math.abs(index) * 2, gouge, DENT, 1)
		paint(make, "GougeBare", 0.25, 12 - math.abs(index) * 2, gouge, BARE, 2).material = METAL
	end
end

-- The landing mark, with a gunship under canvas on it.
local function planFlightLine(make: Maker)
	local middle = Vector3.new(-70, 0, 44)
	local heading = -55
	local mark = turned(middle.X, middle.Z, heading)
	paintedDisc(make, "LandingRing", 29.6, mark, YELLOW, 1)
	paintedDisc(make, "LandingPad", 26.4, mark, DARK, 2).material = Enum.Material.Concrete
	for index = 0, 11 do
		-- Two have worn away.
		if index ~= 3 and index ~= 8 then
			local angle = index * math.pi / 6
			paint(
				make,
				"LandingStripe",
				1.5,
				3.6,
				CFrame.new(middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 14.05)
					* CFrame.Angles(0, -angle, 0),
				BLACK,
				2
			)
		end
	end
	for _, side in { -1, 1 } do
		paint(make, "LandingMark", 1.2, 9, mark * CFrame.new(side * 3.2, 0, 0), WHITE, 3)
	end
	paint(make, "LandingMark", 5.2, 1.2, mark, WHITE, 3)
	figure(make, 1, -50, 36)

	local foot = mark * CFrame.new(0, 0, -5)
	prop(make, "Gunship", "ParkedGunship", foot, 1, true)
	prop(make, "HeliBlades", "ParkedRotor", foot * CFrame.new(0, 12.3, 0), 1)
	prop(make, "TailBlades", "ParkedTailRotor", foot * CFrame.new(1.3, 10, 20), 1)
	solid(make, Vector3.new(6, 10, 28), foot * CFrame.new(0, 5, 5))
	-- The canvas over its cockpits, and the ropes that hold it down.
	local cloth = Enum.Material.Fabric
	block(
		make,
		"Tarpaulin",
		Vector3.new(6.4, 0.35, 15.4),
		foot * CFrame.new(0, 9.9, -1) * CFrame.Angles(math.rad(4), 0, 0),
		CANVAS,
		cloth
	)
	for _, side in { -1, 1 } do
		block(
			make,
			"Tarpaulin",
			Vector3.new(0.35, 5.4, 15.4),
			foot * CFrame.new(side * 3.5, 7.3, -1) * CFrame.Angles(0, 0, math.rad(side * 9)),
			CANVAS,
			cloth
		)
		for _, end_ in { -1, 1 } do
			local hem = (foot * CFrame.new(side * 3.9, 4.7, -1 + end_ * 7.2)).Position
			local ring = (foot * CFrame.new(side * 7.4, 0, -1 + end_ * 9.4)).Position
			rod(make, "TieRope", hem, ring, 0.12, 0.12, RUBBER, cloth)
			paintedDisc(make, "TieRing", 0.9, CFrame.new(ring), DARK, 4)
		end
	end
	block(
		make,
		"Tarpaulin",
		Vector3.new(6.2, 4.6, 0.35),
		foot * CFrame.new(0, 7.9, -8.9) * CFrame.Angles(math.rad(-24), 0, 0),
		CANVAS,
		cloth
	)
	block(
		make,
		"Tarpaulin",
		Vector3.new(6.2, 3.8, 0.35),
		foot * CFrame.new(0, 8.2, 6.8) * CFrame.Angles(math.rad(20), 0, 0),
		CANVAS,
		cloth
	)

	fuelDrum(make, -52, 52, YELLOW)
	fuelDrum(make, -49.4, 52.3, DARK)
	fuelDrum(make, -50.6, 49.9, RUST)
	fuelDrum(make, -53.2, 49.6, DARK)
	solid(make, Vector3.new(6.6, 3.4, 5.4), CFrame.new(-51.3, 1.7, 51))
	-- One has been knocked over.
	block(
		make,
		"FuelDrum",
		Vector3.new(3.4, 2.4, 2.4),
		CFrame.new(-47.2, 1.2, 47.6) * CFrame.Angles(0, math.rad(34), 0),
		YELLOW,
		METAL
	).shape =
		"Cylinder"
	cableReel(make, turned(-56.5, 54, 20), true)
	floodlight(make, "FlightLineLight", Vector3.new(-88, 0, 34), middle + Vector3.new(4, 4, 0), 1.6)

	-- The lamp that turns when something is coming in.
	local siren = CFrame.new(-54, 0, 31)
	drum(make, "SirenFoot", 1.4, 0.3, siren * CFrame.new(0, 0.15, 0), BLACK, METAL)
	block(make, "SirenPost", Vector3.new(0.4, 5, 0.4), siren * CFrame.new(0, 2.5, 0), YELLOW, METAL)
	drum(make, "SirenLamp", 0.9, 1, siren * CFrame.new(0, 5.5, 0), AMBER, Enum.Material.Neon)
	drum(make, "SirenCap", 1.1, 0.2, siren * CFrame.new(0, 6.1, 0), DARK, METAL)
	-- A shade goes round the lamp, so that it seems to flash.
	local shade = block(
		make,
		"SirenShade",
		Vector3.new(1.1, 1, 0.12),
		siren * CFrame.new(0, 5.5, 0.52),
		DARK,
		METAL
	)
	shade.pivot = CFrame.new(0, 0, -0.52)
	shade.moves = { kind = "Turns", rate = 4, phase = 0, swing = 0 }
end

-- A bay with a buggy in it, and what is needed to keep one running.
local function planMotorPool(make: Maker)
	local bay = turned(42, 20, 35)
	for _, side in { -1, 1 } do
		paint(make, "BayLine", 0.5, 20, bay * CFrame.new(side * 7, 0, 0), YELLOW, 1)
	end
	paint(make, "BayLine", 13.5, 0.5, bay * CFrame.new(0, 0, 10.25), YELLOW, 1)
	-- Keep clear, beside it.
	for index = 0, 4 do
		paint(
			make,
			"BayHatch",
			0.6,
			5,
			bay * CFrame.new(9.2 + index * 1.7, 0, 4) * CFrame.Angles(0, math.rad(40), 0),
			YELLOW,
			1
		)
	end
	figure(make, 2, 27, 27)

	prop(make, "Buggy", "ParkedBuggy", bay, 1, true)
	for _, axle in { -3.75, 3.6 } do
		for _, side in { -1, 1 } do
			prop(make, "BuggyWheel", "ParkedWheel", bay * CFrame.new(side * 3.6, 1.75, axle), 1)
		end
	end
	solid(make, Vector3.new(8, 5, 13), bay * CFrame.new(0, 2.5, 0.5))
	-- Where it drove in.
	for _, side in { -1, 1 } do
		local track =
			paint(make, "TyreMark", 0.9, 12, bay * CFrame.new(side * 3.6, 0, -15), SCUFF, 1)
		track.transparency = 0.45
	end

	-- A trolley of tools.
	local trolley = turned(53, 14, -20)
	for _, height in { 1.1, 2.7 } do
		block(
			make,
			"TrolleyShelf",
			Vector3.new(3.6, 0.2, 2),
			trolley * CFrame.new(0, height, 0),
			YELLOW,
			METAL
		)
	end
	for _, x in { -1.7, 1.7 } do
		for _, z in { -0.9, 0.9 } do
			block(
				make,
				"TrolleyLeg",
				Vector3.new(0.2, 3, 0.2),
				trolley * CFrame.new(x, 1.5, z),
				DARK,
				METAL
			)
		end
	end
	block(
		make,
		"TrolleyHandle",
		Vector3.new(0.16, 0.16, 2),
		trolley * CFrame.new(-2.1, 3.1, 0),
		DARK,
		METAL
	)
	block(
		make,
		"ToolBox",
		Vector3.new(1.7, 0.9, 1),
		trolley * CFrame.new(0.6, 3.25, 0.2),
		RUST,
		METAL
	)
	block(
		make,
		"ToolBox",
		Vector3.new(1.2, 0.6, 1.4),
		trolley * CFrame.new(-0.7, 1.5, 0),
		DARK,
		METAL
	)
	solid(make, Vector3.new(3.8, 3.4, 2.2), trolley * CFrame.new(0, 1.7, 0))

	-- Spare tyres, and cans of fuel.
	for index, tyre in { { 51, 28.4 }, { 51.3, 28.1 }, { 50.8, 28.6 } } do
		drum(
			make,
			"SpareTyre",
			3.8,
			1.3,
			CFrame.new(tyre[1], index * 1.3 - 0.65, tyre[2]),
			RUBBER,
			SMOOTH
		)
	end
	block(
		make,
		"SpareTyre",
		Vector3.new(1.3, 3.8, 3.8),
		CFrame.new(54.4, 1.8, 28.2) * CFrame.Angles(0, math.rad(15), math.rad(-14)),
		RUBBER,
		SMOOTH
	).shape =
		"Cylinder"
	for index, can in { { 57, 29.5, 10 }, { 58.6, 29.9, -8 }, { 57.7, 31.1, 70 } } do
		block(
			make,
			"FuelCan",
			Vector3.new(1.2, 1.8, 0.6),
			turned(can[1], can[2], can[3]) * CFrame.new(0, 0.9, 0),
			if index == 2 then YELLOW else CANVAS,
			METAL
		)
	end
	prop(make, "WorksCrate", "PartsCrate", turned(58, 22, 12), 0.8)
	solid(make, Vector3.new(5, 4.2, 4.5), turned(58, 22, 12) * CFrame.new(0, 2.1, 0))
	floodlight(make, "MotorPoolLight", Vector3.new(61, 0, 31), Vector3.new(43, 3, 20), 1.5)
end

-- Crates and reels behind the seats, with a lamp to work by.
local function planStores(make: Maker)
	local crates = { turned(-41, 14, 8), turned(-41.3, 8.6, -5) }
	for _, crate in crates do
		prop(make, "WorksCrate", "StoresCrate", crate, 0.8)
	end
	prop(make, "WorksCrate", "StoresCrate", turned(-41.1, 11.3, 22) * CFrame.new(0, 4.2, 0), 0.8)
	solid(make, Vector3.new(5.4, 4.2, 10.4), CFrame.new(-41.1, 2.1, 11.3))
	solid(make, Vector3.new(5, 4.2, 4.6), turned(-41.1, 11.3, 22) * CFrame.new(0, 6.3, 0))

	local pallet = turned(-37, 2.5, -6)
	block(
		make,
		"Pallet",
		Vector3.new(5, 0.4, 5),
		pallet * CFrame.new(0, 0.2, 0),
		WOOD,
		Enum.Material.WoodPlanks
	)
	block(
		make,
		"PalletLoad",
		Vector3.new(4.6, 2.6, 4.6),
		pallet * CFrame.new(0, 1.7, 0),
		CANVAS,
		Enum.Material.Fabric
	).collide =
		true
	for _, z in { -1.2, 1.2 } do
		block(
			make,
			"PalletStrap",
			Vector3.new(4.7, 2.7, 0.3),
			pallet * CFrame.new(0, 1.7, z),
			BLACK,
			Enum.Material.Fabric
		)
	end
	cableReel(make, turned(-35, 15.5, 0), false)
	cableReel(make, turned(-33.6, 9.6, 75), true)

	-- A lamp on three legs.
	local lamp = Vector3.new(-33, 5.4, 19.5)
	for index = 0, 2 do
		local angle = index * math.pi * 2 / 3 + 0.4
		local foot = Vector3.new(lamp.X + math.cos(angle) * 1.6, 0, lamp.Z + math.sin(angle) * 1.6)
		rod(make, "WorkLampLeg", lamp - Vector3.new(0, 0.6, 0), foot, 0.16, 0.16, DARK, METAL)
	end
	local head = CFrame.lookAt(lamp, Vector3.new(-39, 2, 10))
	block(make, "WorkLampHead", Vector3.new(1.6, 1.1, 0.6), head, YELLOW, METAL)
	block(
		make,
		"WorkLampGlass",
		Vector3.new(1.3, 0.8, 0.12),
		head * CFrame.new(0, 0, -0.34),
		WARM,
		Enum.Material.Neon
	)
	table.insert(
		make.plan.lights,
		{
			name = "StoresLight",
			kind = "Point",
			frame = head * CFrame.new(0, 0, -1.2),
			size = Vector3.new(0.4, 0.4, 0.4),
			color = WARM,
			brightness = 1.1,
			range = 18,
			angle = 0,
			shadows = false,
		} :: Light
	)
end

-- Low, behind the gate, with its windows lit: somebody is always on watch.
local function planControlRoom(make: Maker, deck: Deck)
	local wide, tall, deep = 26, 8.5, 8.5
	local room = CFrame.new(deck.pad.X, 0, deck.pad.Z - 49.5)
	local front = deep / 2
	local body = block(
		make,
		"ControlRoom",
		Vector3.new(wide, tall, deep),
		room * CFrame.new(0, tall / 2, 0),
		PALE,
		METAL
	)
	body.collide = true
	body.shadow = true
	block(
		make,
		"ControlRoomFoot",
		Vector3.new(wide + 0.3, 0.9, deep + 0.3),
		room * CFrame.new(0, 0.45, 0),
		DARK,
		METAL
	)
	block(
		make,
		"ControlRoomBand",
		Vector3.new(wide + 0.16, 0.7, deep + 0.16),
		room * CFrame.new(0, 2.2, 0),
		YELLOW,
		METAL
	)
	block(
		make,
		"ControlRoomRoof",
		Vector3.new(wide + 1.2, 0.5, deep + 1.4),
		room * CFrame.new(0, tall + 0.25, 0),
		DARK,
		METAL
	)
	for _, x in { -3.5, 1, 5.5, 10 } do
		block(
			make,
			"WindowFrame",
			Vector3.new(3.3, 2.3, 0.16),
			room * CFrame.new(x, 5.4, front + 0.06),
			DARK,
			METAL
		)
		block(
			make,
			"WindowLight",
			Vector3.new(2.8, 1.8, 0.16),
			room * CFrame.new(x, 5.4, front + 0.14),
			WARM,
			Enum.Material.Neon
		)
	end
	local door = room * CFrame.new(-9.5, 0, front)
	block(make, "Door", Vector3.new(3, 6.2, 0.24), door * CFrame.new(0, 3.1, 0.1), YELLOW, METAL)
	block(
		make,
		"DoorPlate",
		Vector3.new(3.04, 1.1, 0.28),
		door * CFrame.new(0, 0.6, 0.1),
		BLACK,
		METAL
	)
	block(
		make,
		"DoorHandle",
		Vector3.new(0.16, 0.7, 0.2),
		door * CFrame.new(1.1, 3.2, 0.3),
		DARK,
		METAL
	)
	block(
		make,
		"DoorLamp",
		Vector3.new(0.9, 0.35, 0.4),
		door * CFrame.new(0, 6.9, 0.26),
		WARM,
		Enum.Material.Neon
	)
	block(
		make,
		"DoorStep",
		Vector3.new(4, 0.3, 2),
		door * CFrame.new(0, 0.15, 1.1),
		DARK,
		Enum.Material.DiamondPlate
	)
	table.insert(
		make.plan.lights,
		{
			name = "DoorLight",
			kind = "Point",
			frame = door * CFrame.new(0, 6.6, 1.4),
			size = Vector3.new(0.4, 0.4, 0.4),
			color = WARM,
			brightness = 1.2,
			range = 14,
			angle = 0,
			shadows = false,
		} :: Light
	)
	-- All four windows as one light, on the deck in front of them.
	table.insert(
		make.plan.lights,
		{
			name = "WindowLight",
			kind = "Surface",
			frame = room * CFrame.new(3.25, 5.4, front + 0.4) * CFrame.Angles(0, math.pi, 0),
			size = Vector3.new(16, 1.8, 0.2),
			color = WARM,
			brightness = 1.4,
			range = 16,
			angle = 110,
			shadows = false,
		} :: Light
	)

	-- On the roof: what cools it, two pipes that steam, and an aerial.
	local roof = room * CFrame.new(0, tall + 0.5, 0)
	block(
		make,
		"RoofCooler",
		Vector3.new(3.2, 1.6, 2.4),
		roof * CFrame.new(8, 0.8, -0.6),
		STEEL,
		METAL
	)
	block(
		make,
		"RoofCoolerGrille",
		Vector3.new(2.6, 1, 0.1),
		roof * CFrame.new(8, 0.8, 0.62),
		BLACK,
		METAL
	)
	ventPipe(make, roof * CFrame.new(-5, 0, -1.4), 1.6)
	ventPipe(make, roof * CFrame.new(-2.4, 0, -1.9), 1.1)
	block(make, "Aerial", Vector3.new(0.12, 7, 0.12), roof * CFrame.new(11.6, 3.5, -3), DARK, METAL)
	block(
		make,
		"WallPipe",
		Vector3.new(0.4, tall - 0.9, 0.4),
		room * CFrame.new(wide / 2 + 0.2, (tall + 0.9) / 2, 2.4),
		DARK,
		METAL
	)
	block(
		make,
		"FuseBox",
		Vector3.new(0.4, 2, 1.4),
		room * CFrame.new(wide / 2 + 0.2, 4, -0.6),
		YELLOW,
		METAL
	)
end

-- A radar that turns in one far corner, and a flag that flies in the other.
local function planMasts(make: Maker)
	local radar = CFrame.new(86, 0, -57)
	local scale = 0.6
	block(make, "RadarFoot", Vector3.new(7, 0.5, 7), radar * CFrame.new(0, 0.25, 0), YELLOW, METAL)
	prop(make, "AirRadar", "Radar", radar * CFrame.new(0, 0.5, 0), scale, true)
	prop(make, "AirRadarDish", "RadarDish", radar * CFrame.new(0, 0.5 + 26 * scale, 0), scale).moves =
		{ kind = "Turns", rate = math.pi * 2 / 14, phase = 0, swing = 0 }
	solid(make, Vector3.new(5, 16, 5), radar * CFrame.new(0, 8, 0))

	local mast = CFrame.new(-88, 0, -57)
	local height = 22
	drum(make, "FlagFoot", 2.6, 0.6, mast * CFrame.new(0, 0.3, 0), DARK, METAL)
	local pole =
		drum(make, "FlagPole", 0.45, height, mast * CFrame.new(0, height / 2, 0), PALE, METAL)
	pole.collide = true
	drum(make, "FlagCap", 0.9, 0.5, mast * CFrame.new(0, height + 0.25, 0), YELLOW, METAL)
	-- It flies towards the middle of the deck, in strips that the clients ripple.
	for index = 1, 5 do
		block(
			make,
			"Flag",
			Vector3.new(1.34, 4.2, 0.1),
			mast * CFrame.new(0.25 + (index - 0.5) * 1.3, height - 2.5, 0),
			if index % 2 == 1 then YELLOW else BLACK,
			Enum.Material.Fabric
		).moves =
			{ kind = "Waves", rate = 3.2, phase = index * 0.9, swing = 0.07 * index }
	end
end

-- What keeps the bridge running, against its wall.
local function planBridgeYard(make: Maker)
	local generator = turned(74, 33.5, 0)
	block(
		make,
		"GeneratorFoot",
		Vector3.new(6.3, 0.5, 3.3),
		generator * CFrame.new(0, 0.25, 0),
		DARK,
		METAL
	)
	block(
		make,
		"Generator",
		Vector3.new(6, 3.2, 3),
		generator * CFrame.new(0, 2.1, 0),
		YELLOW,
		METAL
	).collide =
		true
	block(
		make,
		"GeneratorPanel",
		Vector3.new(1.8, 1.3, 0.1),
		generator * CFrame.new(-1.4, 2.4, -1.52),
		BLACK,
		METAL
	)
	ventPipe(make, generator * CFrame.new(2.2, 3.7, 0.6), 1.8)

	-- A grating in the deck that breathes.
	local grating = turned(66.4, 34.6, 0)
	block(make, "VentBox", Vector3.new(3.4, 1.4, 3.4), grating * CFrame.new(0, 0.7, 0), DARK, METAL).collide =
		true
	for index = -1, 1 do
		block(
			make,
			"VentSlat",
			Vector3.new(3, 0.12, 0.6),
			grating * CFrame.new(0, 1.5, index * 1) * CFrame.Angles(math.rad(24), 0, 0),
			STEEL,
			METAL
		)
	end
	table.insert(make.plan.steam, (grating * CFrame.new(0, 1.7, 0)).Position)
	fuelDrum(make, 79.6, 33.8, RUST)
	fuelDrum(make, 81.2, 31.6, DARK)
end

-- Each kaiju stands in a little of where it comes from: storm slabs, lava rock, coral
-- and moon rock, in the order of the roster. None is in front, where the name is.
local function planPlinths(make: Maker, deck: Deck)
	-- Degrees round each plinth from straight behind it. Those next to the gate keep
	-- theirs on the gate's side, so that no two kaiju's rocks lie in each other, and none
	-- is straight behind, where the rail is.
	local places = { { -125, -85, -55, 120 }, { 125, 85, 55, -120 }, { -120, 60, 96, 124 } }
	table.insert(places, { 120, -60, -96, -124 })
	local function around(plinth: CFrame, index: number, reach: number): CFrame
		local angle = math.rad(places[table.find(deck.plinths, plinth) or 1][index])
		local foot = plinth * CFrame.new(math.sin(angle) * reach, 0, math.cos(angle) * reach)
		return CFrame.new(foot.X, 0, foot.Z)
			* (plinth - plinth.Position)
			* CFrame.Angles(0, angle, 0)
	end
	local function rock(plinth: CFrame, index: number, kind: string, scale: number)
		prop(make, kind, "PlinthRock", around(plinth, index, 15.6), scale).on = "Plinth"
	end
	local storm, lava, coral, moon =
		deck.plinths[1], deck.plinths[2], deck.plinths[3], deck.plinths[4]
	if storm then
		for index, slab in
			{ { 6.4, 22, 1.5 }, { 5, -16, 0.9 }, { 5.6, 18, 1.2 }, { 6.8, -24, 1.7 } }
		do
			block(
				make,
				"StormSlab",
				Vector3.new(slab[1], 1.1, 4.2),
				around(storm, index, 15.4)
					* CFrame.new(0, slab[3], 0)
					* CFrame.Angles(math.rad(slab[2]), 0, math.rad(slab[2] / 3)),
				SLATE,
				Enum.Material.Slate
			).on =
				"Plinth"
		end
	end
	if lava then
		for index, lump in { { 5.4, 3.2 }, { 4.2, 2.2 }, { 4.8, 2.6 }, { 6, 3.6 } } do
			local frame = around(lava, index, 15.4)
			block(
				make,
				"LavaRock",
				Vector3.new(lump[1], lump[2], lump[1] * 0.8),
				frame * CFrame.new(0, lump[2] / 2 - 0.3, 0) * CFrame.Angles(0.14, index, -0.1),
				BASALT,
				Enum.Material.Basalt
			).on =
				"Plinth"
		end
		-- One seam of it is still hot.
		block(
			make,
			"LavaSeam",
			Vector3.new(2.6, 0.5, 1.2),
			around(lava, 4, 13.6) * CFrame.new(0, 1.2, 0) * CFrame.Angles(0.3, 0.6, 0),
			EMBER,
			Enum.Material.CrackedLava
		).on =
			"Plinth"
	end
	if coral then
		rock(coral, 1, "ReefRock", 0.3)
		rock(coral, 2, "CoralTube", 0.5)
		rock(coral, 3, "CoralBrain", 0.5)
		rock(coral, 4, "CoralBranch", 0.36)
	end
	if moon then
		rock(moon, 1, "MoonBoulder", 0.4)
		rock(moon, 2, "MoonCrystalSmall", 0.6)
		rock(moon, 3, "MoonSlab", 0.34)
		rock(moon, 4, "MoonBoulder", 0.3)
	end
end

-- The brightest thing on the deck, so that the eye goes to the pad first.
local function planPadLight(make: Maker, deck: Deck)
	local at = deck.pad + Vector3.new(0, 13.5, -13)
	local head = CFrame.lookAt(at, deck.pad)
	block(make, "PadLamp", Vector3.new(1.8, 0.7, 1.1), head, DARK, METAL)
	block(
		make,
		"PadLampGlass",
		Vector3.new(1.5, 0.5, 0.12),
		head * CFrame.new(0, 0, -0.6),
		rgb(255, 236, 190),
		Enum.Material.Neon
	)
	table.insert(
		make.plan.lights,
		{
			name = "PadLight",
			kind = "Spot",
			frame = head * CFrame.new(0, 0, -1),
			size = Vector3.new(0.4, 0.4, 0.4),
			color = rgb(255, 236, 190),
			brightness = 5,
			range = 38,
			angle = 66,
			shadows = true,
		} :: Light
	)
end

-- Marks that years of boots, tyres and skids have left.
local function planScuffs(make: Maker)
	local marks = {
		{ -60, 25, 5, 0.7, 30 },
		{ -42, 54, 6, 0.6, -50 },
		{ 20, -9, 7, 0.8, 62 },
		{ 22, 12, 4, 0.6, -18 },
		{ -30, 22, 5, 0.7, 80 },
		{ 18, 30, 6, 0.6, 12 },
		{ -18, -30, 5, 0.8, -40 },
		{ 64, -8, 8, 0.7, 86 },
		{ 70, 8, 5, 0.6, 20 },
		{ -20, 14, 4, 0.7, 55 },
	}
	for _, mark in marks do
		paint(make, "Scuff", mark[3], mark[4], turned(mark[1], mark[2], mark[5]), SCUFF, 1).transparency =
			0.5
	end
end

function LobbyDressingPlan.Plan(deck: Deck): Plan
	local make: Maker = { plan = { pieces = {}, props = {}, lights = {}, steam = {} } }
	planWalkway(make, deck)
	planFootprint(make)
	planFlightLine(make)
	planMotorPool(make)
	planStores(make)
	planControlRoom(make, deck)
	planMasts(make)
	planBridgeYard(make)
	planPlinths(make, deck)
	planPadLight(make, deck)
	planScuffs(make)
	return make.plan
end

-- How many parts a plan makes: its pieces, its props, and what holds a light or steam.
function LobbyDressingPlan.Count(plan: Plan): number
	return #plan.pieces + #plan.props + #plan.lights + #plan.steam
end

return table.freeze(LobbyDressingPlan)
