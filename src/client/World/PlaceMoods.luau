--!strict

-- What each special place feels like: its own light, what hangs in the air there, and one
-- thing to be seen nowhere else. Only numbers; PlaceMoodScene draws them.
-- Everything is laid out as the place itself is (WildLayout.Frame): the landmark stands
-- towards -Z, and the ground is at 0.

-- Steady; slow as breathing; two thumps and a rest; a fire; a warning lamp; an old tube that
-- goes out now and then; a light that runs outwards or round.
export type Beat = "Steady" | "Breathe" | "Heart" | "Flicker" | "Blink" | "Dying" | "Wave" | "Chase"
export type Lamp = {
	at: Vector3,
	color: Color3,
	range: number,
	brightness: number,
	beat: Beat,
	phase: number?,
	-- A ball of light this wide is seen there.
	ball: number?,
	-- It stays out until somebody is as near as this, and then it catches.
	near: number?,
}
export type Shaft = {
	from: Vector3,
	to: Vector3,
	wide: number,
	wideEnd: number,
	color: Color3,
	-- 0 to 1: how much of what is behind it is still seen, the other way round.
	strength: number,
	beat: Beat,
	phase: number?,
}
export type MoteKind = "Fireflies" | "Embers" | "Bubbles" | "Spores" | "Glitter" | "Mist" | "Smoke"
export type Motes = { kind: MoteKind, color: Color3, rate: number, at: Vector3, area: Vector3 }
-- Little lights with a mind of their own. They keep away from whoever comes close, or rise
-- slowly and go out.
export type Wisps = {
	count: number,
	color: Color3,
	size: number,
	reach: number,
	height: number,
	rises: boolean,
	middle: Vector3,
}
-- Heavy things that hang in the air and go round.
export type Orbit = {
	prop: string,
	lit: boolean,
	count: number,
	middle: Vector3,
	radius: number,
	height: number,
	scale: number,
	-- Turns a minute.
	speed: number,
}
export type Mood = {
	-- How much of the sunlight is left, the colour of the shade, and what the air does to
	-- everything further off.
	sun: number,
	ambient: Color3,
	air: Color3,
	decay: Color3,
	density: number,
	haze: number,
	-- The picture afterwards. On land this is what brings the sky down, too.
	tint: Color3,
	saturation: number,
	contrast: number,
	-- How the lit halves of what stands there shine.
	glow: Beat,
	lamps: { Lamp },
	shafts: { Shaft },
	motes: { Motes },
	wisps: Wisps?,
	orbit: Orbit?,
	-- A lamp on a wreck that still turns, and where it stands.
	search: { at: Vector3, reach: number, color: Color3 }?,
	-- It looks at whoever comes in.
	eye: { at: Vector3, color: Color3 }?,
	-- One light that runs round the ring of stones.
	runner: { radius: number, height: number, color: Color3, seconds: number }?,
	-- Lightning jumps between two of these now and then.
	arcs: { spots: { Vector3 }, color: Color3 }?,
	-- Something small is watching from the dark, and shuts its eyes if you go near.
	watchers: { count: number, near: number, far: number, color: Color3 }?,
}

local rgb = Color3.fromRGB
local at = Vector3.new

local PlaceMoods = {}

local MOODS: { [string]: Mood } = {
	-- Green dusk under the oldest tree, and lights that lead you round it.
	WhisperingWood = {
		sun = 0.4,
		ambient = rgb(62, 112, 88),
		air = rgb(70, 140, 120),
		decay = rgb(24, 60, 60),
		density = 0.36,
		haze = 2.4,
		tint = rgb(154, 200, 188),
		saturation = 0.12,
		contrast = 0.14,
		glow = "Breathe",
		lamps = {
			{
				at = at(0, 16, -72),
				color = rgb(96, 255, 120),
				range = 60,
				brightness = 2.4,
				beat = "Breathe",
			},
			{
				at = at(-62, 6, -28),
				color = rgb(80, 236, 190),
				range = 34,
				brightness = 1.6,
				beat = "Breathe",
				phase = 0.35,
			},
			{
				at = at(66, 6, 18),
				color = rgb(150, 255, 90),
				range = 34,
				brightness = 1.6,
				beat = "Breathe",
				phase = 0.7,
			},
		},
		shafts = {
			{
				from = at(-60, 150, -60),
				to = at(-22, 0, -30),
				wide = 14,
				wideEnd = 34,
				color = rgb(226, 255, 170),
				strength = 0.3,
				beat = "Breathe",
			},
			{
				from = at(24, 150, -86),
				to = at(56, 0, -58),
				wide = 12,
				wideEnd = 30,
				color = rgb(226, 255, 170),
				strength = 0.26,
				beat = "Breathe",
				phase = 0.4,
			},
			{
				from = at(16, 140, 26),
				to = at(46, 0, 52),
				wide = 12,
				wideEnd = 28,
				color = rgb(214, 255, 190),
				strength = 0.22,
				beat = "Breathe",
				phase = 0.75,
			},
		},
		motes = {
			{
				kind = "Fireflies",
				color = rgb(236, 255, 110),
				rate = 9,
				at = at(0, 14, -10),
				area = at(200, 24, 200),
			},
		},
		wisps = {
			count = 6,
			color = rgb(140, 255, 196),
			size = 1.7,
			reach = 84,
			height = 9,
			rises = false,
			middle = at(0, 0, -12),
		},
	},
	-- A blue evening, and paper lanterns going up off the water.
	MirrorLake = {
		sun = 0.45,
		ambient = rgb(92, 100, 158),
		air = rgb(168, 150, 196),
		decay = rgb(92, 82, 128),
		density = 0.34,
		haze = 2.3,
		tint = rgb(178, 164, 210),
		saturation = 0.12,
		contrast = 0.1,
		glow = "Breathe",
		lamps = {
			{
				at = at(0, 6, -112),
				color = rgb(80, 190, 255),
				range = 60,
				brightness = 2.6,
				beat = "Breathe",
			},
			{
				at = at(-24, 5, -30),
				color = rgb(255, 178, 84),
				range = 28,
				brightness = 1.2,
				beat = "Flicker",
			},
		},
		shafts = {
			{
				from = at(0, 210, -128),
				to = at(0, -5, -112),
				wide = 26,
				wideEnd = 64,
				color = rgb(190, 220, 255),
				strength = 0.3,
				beat = "Breathe",
			},
		},
		motes = {
			{
				kind = "Fireflies",
				color = rgb(150, 220, 255),
				rate = 6,
				at = at(0, 8, -50),
				area = at(150, 16, 150),
			},
		},
		wisps = {
			count = 14,
			color = rgb(255, 112, 26),
			size = 3.4,
			reach = 78,
			height = 96,
			rises = true,
			middle = at(0, -4, -112),
		},
	},
	-- Violet light runs from stone to stone, round and round.
	OldStones = {
		sun = 0.42,
		ambient = rgb(116, 86, 150),
		air = rgb(158, 104, 176),
		decay = rgb(88, 50, 104),
		density = 0.36,
		haze = 2.3,
		tint = rgb(226, 178, 214),
		saturation = 0.12,
		contrast = 0.12,
		glow = "Chase",
		lamps = {
			{
				at = at(0, 4, 0),
				color = rgb(150, 92, 255),
				range = 48,
				brightness = 1.8,
				beat = "Breathe",
			},
			{
				at = at(0, 24, -88),
				color = rgb(196, 120, 255),
				range = 46,
				brightness = 2.2,
				beat = "Heart",
			},
		},
		shafts = {
			{
				from = at(0, 240, 0),
				to = at(0, 0, 0),
				wide = 20,
				wideEnd = 48,
				color = rgb(170, 120, 255),
				strength = 0.26,
				beat = "Breathe",
			},
		},
		motes = {
			{
				kind = "Spores",
				color = rgb(200, 160, 255),
				rate = 9,
				at = at(0, 2, 0),
				area = at(170, 2, 170),
			},
		},
		runner = { radius = 78, height = 12, color = rgb(178, 110, 255), seconds = 9 },
	},
	-- The one bright place on the sea bed: every colour at once, and the sun gets this far down.
	CoralGardens = {
		sun = 1.2,
		ambient = rgb(168, 150, 196),
		air = rgb(96, 170, 196),
		decay = rgb(40, 70, 130),
		density = 0.36,
		haze = 2.2,
		tint = rgb(255, 244, 246),
		saturation = 0.2,
		contrast = 0.04,
		glow = "Wave",
		lamps = {
			{
				at = at(0, 30, -84),
				color = rgb(255, 96, 168),
				range = 60,
				brightness = 2.6,
				beat = "Breathe",
			},
			{
				at = at(-58, 9, -34),
				color = rgb(255, 170, 70),
				range = 44,
				brightness = 2,
				beat = "Breathe",
				phase = 0.33,
			},
			{
				at = at(60, 9, -22),
				color = rgb(80, 236, 220),
				range = 44,
				brightness = 2,
				beat = "Breathe",
				phase = 0.66,
			},
			{
				at = at(-10, 9, 72),
				color = rgb(176, 110, 255),
				range = 44,
				brightness = 1.8,
				beat = "Breathe",
				phase = 0.5,
			},
		},
		shafts = {
			{
				from = at(-70, 230, -140),
				to = at(-14, 0, -96),
				wide = 22,
				wideEnd = 60,
				color = rgb(255, 240, 196),
				strength = 0.36,
				beat = "Breathe",
			},
			{
				from = at(4, 230, -70),
				to = at(46, 0, -30),
				wide = 16,
				wideEnd = 46,
				color = rgb(255, 236, 204),
				strength = 0.3,
				beat = "Breathe",
				phase = 0.45,
			},
		},
		motes = {
			{
				kind = "Bubbles",
				color = rgb(226, 250, 255),
				rate = 7,
				at = at(-34, 4, -80),
				area = at(10, 2, 10),
			},
			{
				kind = "Bubbles",
				color = rgb(226, 250, 255),
				rate = 6,
				at = at(58, 3, 10),
				area = at(8, 2, 8),
			},
		},
	},
	-- The crew went home long ago. Nobody switched the lights off.
	SunkenFleet = {
		sun = 0.5,
		ambient = rgb(62, 104, 116),
		air = rgb(42, 110, 120),
		decay = rgb(14, 50, 62),
		density = 0.46,
		haze = 2.9,
		tint = rgb(214, 240, 236),
		saturation = -0.06,
		contrast = 0.1,
		glow = "Dying",
		lamps = {
			{
				at = at(-74, 26, -84),
				color = rgb(255, 60, 44),
				range = 46,
				brightness = 3,
				beat = "Blink",
				ball = 1.6,
			},
			{
				at = at(104, 30, 44),
				color = rgb(255, 60, 44),
				range = 40,
				brightness = 3,
				beat = "Blink",
				phase = 0.5,
				ball = 1.6,
			},
			{
				at = at(30, 12, -78),
				color = rgb(255, 196, 110),
				range = 36,
				brightness = 2.2,
				beat = "Dying",
			},
			{
				at = at(0, 5, 0),
				color = rgb(40, 210, 180),
				range = 50,
				brightness = 1.4,
				beat = "Breathe",
			},
		},
		shafts = {},
		motes = {
			{
				kind = "Mist",
				color = rgb(60, 128, 132),
				rate = 0.9,
				at = at(0, 6, -20),
				area = at(200, 6, 200),
			},
			{
				kind = "Bubbles",
				color = rgb(210, 240, 240),
				rate = 4,
				at = at(-60, 14, -86),
				area = at(8, 2, 8),
			},
		},
		search = { at = at(44, 48, -88), reach = 170, color = rgb(214, 255, 236) },
	},
	-- Everything here answers everything else: a wave of light goes out from the middle.
	JellyGarden = {
		sun = 0.42,
		ambient = rgb(126, 78, 176),
		air = rgb(104, 78, 176),
		decay = rgb(44, 32, 100),
		density = 0.42,
		haze = 2.8,
		tint = rgb(244, 228, 255),
		saturation = 0.14,
		contrast = 0.08,
		glow = "Wave",
		lamps = {
			{
				at = at(0, 34, -78),
				color = rgb(232, 80, 255),
				range = 60,
				brightness = 3,
				beat = "Breathe",
			},
			{
				at = at(-72, 20, -54),
				color = rgb(70, 220, 255),
				range = 48,
				brightness = 2.2,
				beat = "Breathe",
				phase = 0.3,
			},
			{
				at = at(78, 22, -48),
				color = rgb(255, 92, 170),
				range = 50,
				brightness = 2.2,
				beat = "Breathe",
				phase = 0.6,
			},
			{
				at = at(0, 5, 20),
				color = rgb(150, 90, 255),
				range = 46,
				brightness = 1.6,
				beat = "Wave",
			},
		},
		shafts = {},
		motes = {
			{
				kind = "Spores",
				color = rgb(255, 150, 255),
				rate = 10,
				at = at(0, 3, -20),
				area = at(190, 3, 190),
			},
		},
		wisps = {
			count = 8,
			color = rgb(110, 236, 255),
			size = 2.2,
			reach = 96,
			height = 70,
			rises = true,
			middle = at(0, 4, -10),
		},
	},
	-- Light goes into the big crystals white and comes out in colours.
	CrystalGarden = {
		sun = 0.5,
		ambient = rgb(92, 116, 170),
		air = rgb(40, 70, 130),
		decay = rgb(14, 22, 56),
		density = 0.2,
		haze = 1.2,
		tint = rgb(236, 248, 255),
		saturation = 0.18,
		contrast = 0.08,
		glow = "Wave",
		lamps = {
			{
				at = at(0, 34, -80),
				color = rgb(70, 224, 255),
				range = 60,
				brightness = 3,
				beat = "Breathe",
			},
			{
				at = at(-70, 20, -50),
				color = rgb(186, 100, 255),
				range = 50,
				brightness = 2.6,
				beat = "Breathe",
				phase = 0.25,
			},
			{
				at = at(76, 22, -44),
				color = rgb(255, 90, 176),
				range = 50,
				brightness = 2.6,
				beat = "Breathe",
				phase = 0.5,
			},
			{
				at = at(-92, 18, 30),
				color = rgb(80, 255, 176),
				range = 44,
				brightness = 2.2,
				beat = "Breathe",
				phase = 0.75,
			},
			{
				at = at(86, 18, 46),
				color = rgb(255, 196, 80),
				range = 44,
				brightness = 2.2,
				beat = "Breathe",
				phase = 0.1,
			},
		},
		shafts = {
			{
				from = at(0, 40, -96),
				to = at(-78, 27, -58),
				wide = 3,
				wideEnd = 3,
				color = rgb(190, 110, 255),
				strength = 0.85,
				beat = "Breathe",
			},
			{
				from = at(0, 40, -96),
				to = at(84, 30, -50),
				wide = 3,
				wideEnd = 3,
				color = rgb(255, 100, 184),
				strength = 0.85,
				beat = "Breathe",
				phase = 0.3,
			},
			{
				from = at(-78, 27, -58),
				to = at(-104, 21, 34),
				wide = 3,
				wideEnd = 3,
				color = rgb(90, 255, 184),
				strength = 0.8,
				beat = "Breathe",
				phase = 0.5,
			},
			{
				from = at(84, 30, -50),
				to = at(96, 24, 52),
				wide = 3,
				wideEnd = 3,
				color = rgb(255, 200, 90),
				strength = 0.8,
				beat = "Breathe",
				phase = 0.8,
			},
			{
				from = at(0, 300, -140),
				to = at(0, 40, -96),
				wide = 9,
				wideEnd = 3,
				color = rgb(255, 255, 255),
				strength = 0.5,
				beat = "Steady",
			},
		},
		motes = {
			{
				kind = "Glitter",
				color = rgb(210, 245, 255),
				rate = 10,
				at = at(0, 26, -20),
				area = at(190, 50, 190),
			},
		},
	},
	-- Whatever kept it up still works, but only on the rocks.
	FallenStar = {
		sun = 0.62,
		ambient = rgb(90, 134, 104),
		air = rgb(40, 96, 56),
		decay = rgb(12, 34, 20),
		density = 0.2,
		haze = 1.2,
		tint = rgb(232, 255, 236),
		saturation = 0.08,
		contrast = 0.08,
		glow = "Dying",
		lamps = {
			{
				at = at(0, 22, -100),
				color = rgb(120, 255, 90),
				range = 60,
				brightness = 3.4,
				beat = "Dying",
			},
			{
				at = at(-46, 10, -88),
				color = rgb(90, 255, 160),
				range = 46,
				brightness = 2.2,
				beat = "Breathe",
				phase = 0.4,
			},
			{
				at = at(60, 14, 60),
				color = rgb(140, 255, 90),
				range = 44,
				brightness = 1.8,
				beat = "Breathe",
				phase = 0.7,
			},
		},
		shafts = {
			{
				from = at(0, 14, -122),
				to = at(0, 230, -122),
				wide = 34,
				wideEnd = 74,
				color = rgb(130, 255, 110),
				strength = 0.3,
				beat = "Dying",
			},
		},
		motes = {
			{
				kind = "Spores",
				color = rgb(160, 255, 130),
				rate = 8,
				at = at(0, 4, -110),
				area = at(110, 4, 110),
			},
		},
		orbit = {
			prop = "MoonBoulder",
			lit = false,
			count = 9,
			middle = at(0, 58, -122),
			radius = 78,
			height = 22,
			scale = 0.3,
			speed = 0.7,
		},
	},
	-- Sixty years on, and one of them is still calling home.
	LostLanders = {
		sun = 0.8,
		ambient = rgb(92, 92, 108),
		air = rgb(60, 66, 90),
		decay = rgb(16, 18, 30),
		density = 0.05,
		haze = 0.2,
		tint = rgb(255, 250, 240),
		saturation = 0,
		contrast = 0.08,
		glow = "Dying",
		lamps = {
			{
				at = at(0, 46, -96),
				color = rgb(255, 70, 50),
				range = 50,
				brightness = 3,
				beat = "Blink",
				ball = 2.2,
			},
			{
				at = at(-84, 27, -44),
				color = rgb(255, 184, 80),
				range = 40,
				brightness = 2.4,
				beat = "Blink",
				phase = 0.35,
				ball = 1.5,
			},
			{
				at = at(88, 30, -30),
				color = rgb(255, 184, 80),
				range = 40,
				brightness = 2.4,
				beat = "Blink",
				phase = 0.7,
				ball = 1.5,
			},
			{
				at = at(0, 12, -70),
				color = rgb(255, 214, 150),
				range = 48,
				brightness = 2.2,
				beat = "Dying",
			},
		},
		shafts = {
			{
				from = at(0, 48, -96),
				to = at(-120, 330, -230),
				wide = 3,
				wideEnd = 34,
				color = rgb(255, 220, 160),
				strength = 0.34,
				beat = "Blink",
			},
		},
		motes = {
			{
				kind = "Glitter",
				color = rgb(255, 238, 210),
				rate = 5,
				at = at(0, 16, -30),
				area = at(190, 30, 190),
			},
		},
	},
	-- Somebody lived here for a while. The fire is still going.
	CrashedPlane = {
		sun = 0.5,
		ambient = rgb(126, 96, 104),
		air = rgb(204, 128, 96),
		decay = rgb(112, 58, 70),
		density = 0.33,
		haze = 2.0,
		tint = rgb(228, 198, 188),
		saturation = 0.1,
		contrast = 0.12,
		glow = "Flicker",
		lamps = {
			{
				at = at(-56, 6, 42),
				color = rgb(255, 136, 40),
				range = 50,
				brightness = 4,
				beat = "Flicker",
			},
			{
				at = at(-46, 24, -52),
				color = rgb(255, 50, 40),
				range = 30,
				brightness = 3,
				beat = "Blink",
				ball = 1.2,
			},
			{
				at = at(62, 24, -52),
				color = rgb(60, 255, 100),
				range = 30,
				brightness = 3,
				beat = "Blink",
				ball = 1.2,
			},
			{
				at = at(8, 14, -84),
				color = rgb(255, 214, 150),
				range = 34,
				brightness = 2,
				beat = "Dying",
			},
		},
		shafts = {},
		motes = {
			{
				kind = "Embers",
				color = rgb(255, 150, 50),
				rate = 9,
				at = at(-56, 3, 42),
				area = at(4, 1, 4),
			},
			{
				kind = "Smoke",
				color = rgb(96, 92, 94),
				rate = 1.4,
				at = at(-18, 20, 96),
				area = at(10, 4, 10),
			},
			{
				kind = "Fireflies",
				color = rgb(255, 214, 110),
				rate = 5,
				at = at(0, 10, 0),
				area = at(200, 18, 200),
			},
		},
	},
	-- It is not dead. It looks up when somebody comes.
	OldGuardian = {
		sun = 0.48,
		ambient = rgb(96, 110, 92),
		air = rgb(150, 146, 104),
		decay = rgb(62, 68, 48),
		density = 0.34,
		haze = 2.2,
		tint = rgb(206, 208, 178),
		saturation = 0.06,
		contrast = 0.12,
		glow = "Heart",
		lamps = {
			{
				at = at(0, 40, -112),
				color = rgb(255, 156, 44),
				range = 60,
				brightness = 3,
				beat = "Heart",
			},
			{
				at = at(84, 10, -46),
				color = rgb(255, 156, 44),
				range = 40,
				brightness = 1.8,
				beat = "Dying",
			},
		},
		shafts = {
			{
				from = at(-70, 190, -190),
				to = at(-30, 0, -96),
				wide = 18,
				wideEnd = 46,
				color = rgb(255, 238, 180),
				strength = 0.26,
				beat = "Breathe",
			},
			{
				from = at(50, 190, -150),
				to = at(84, 0, -62),
				wide = 14,
				wideEnd = 38,
				color = rgb(255, 238, 180),
				strength = 0.22,
				beat = "Breathe",
				phase = 0.5,
			},
		},
		motes = {
			{
				kind = "Fireflies",
				color = rgb(255, 210, 110),
				rate = 8,
				at = at(0, 16, -50),
				area = at(220, 28, 220),
			},
		},
		eye = { at = at(0, 92, -128), color = rgb(255, 176, 60) },
	},
	-- The fires light themselves, one after another, as you walk in.
	SunkenTemple = {
		sun = 0.46,
		ambient = rgb(66, 118, 116),
		air = rgb(38, 118, 120),
		decay = rgb(14, 58, 64),
		density = 0.45,
		haze = 2.8,
		tint = rgb(224, 250, 240),
		saturation = 0.06,
		contrast = 0.12,
		glow = "Breathe",
		lamps = {
			{
				at = at(-34, 12, 16),
				color = rgb(60, 255, 176),
				range = 42,
				brightness = 3,
				beat = "Flicker",
				near = 120,
			},
			{
				at = at(34, 12, 16),
				color = rgb(60, 255, 176),
				range = 42,
				brightness = 3,
				beat = "Flicker",
				near = 120,
				phase = 0.4,
			},
			{
				at = at(-34, 12, -44),
				color = rgb(60, 255, 176),
				range = 44,
				brightness = 3.2,
				beat = "Flicker",
				near = 80,
				phase = 0.7,
			},
			{
				at = at(34, 12, -44),
				color = rgb(60, 255, 176),
				range = 44,
				brightness = 3.2,
				beat = "Flicker",
				near = 80,
				phase = 0.2,
			},
			{
				at = at(0, 30, -100),
				color = rgb(90, 220, 255),
				range = 60,
				brightness = 3.4,
				beat = "Breathe",
				near = 96,
			},
		},
		shafts = {
			{
				from = at(-30, 240, -170),
				to = at(0, 0, -108),
				wide = 20,
				wideEnd = 56,
				color = rgb(150, 255, 226),
				strength = 0.4,
				beat = "Breathe",
			},
		},
		motes = {
			{
				kind = "Mist",
				color = rgb(54, 142, 132),
				rate = 0.8,
				at = at(0, 5, -50),
				area = at(170, 5, 170),
			},
			{
				kind = "Glitter",
				color = rgb(190, 255, 232),
				rate = 6,
				at = at(0, 22, -40),
				area = at(150, 40, 150),
			},
		},
	},
	-- Inside the ribs something still beats.
	GiantBones = {
		sun = 0.4,
		ambient = rgb(66, 104, 152),
		air = rgb(28, 82, 138),
		decay = rgb(12, 38, 82),
		density = 0.47,
		haze = 2.9,
		tint = rgb(218, 236, 255),
		saturation = 0.04,
		contrast = 0.14,
		glow = "Wave",
		lamps = {
			{
				at = at(20, 34, -130),
				color = rgb(50, 180, 255),
				range = 60,
				brightness = 4,
				beat = "Heart",
				ball = 7,
			},
			{
				at = at(34, 26, -176),
				color = rgb(40, 140, 255),
				range = 60,
				brightness = 2.6,
				beat = "Heart",
				phase = 0.06,
			},
			{
				at = at(-112, 12, 22),
				color = rgb(60, 236, 220),
				range = 44,
				brightness = 2,
				beat = "Breathe",
			},
		},
		shafts = {
			{
				from = at(60, 240, -200),
				to = at(24, 0, -140),
				wide = 20,
				wideEnd = 60,
				color = rgb(140, 206, 255),
				strength = 0.34,
				beat = "Breathe",
			},
		},
		motes = {
			{
				kind = "Glitter",
				color = rgb(120, 226, 255),
				rate = 12,
				at = at(10, 24, -80),
				area = at(220, 44, 220),
			},
		},
	},
	-- Half of it is still flying. The rest of the crew never woke up.
	AlienWreck = {
		sun = 0.5,
		ambient = rgb(124, 100, 184),
		air = rgb(74, 40, 140),
		decay = rgb(26, 12, 64),
		density = 0.26,
		haze = 1.6,
		tint = rgb(246, 236, 255),
		saturation = 0.14,
		contrast = 0.1,
		glow = "Breathe",
		lamps = {
			{
				at = at(0, 24, -112),
				color = rgb(176, 76, 255),
				range = 60,
				brightness = 4,
				beat = "Breathe",
			},
			{
				at = at(-72, 14, -60),
				color = rgb(255, 70, 200),
				range = 44,
				brightness = 2.4,
				beat = "Dying",
			},
			{
				at = at(90, 14, -40),
				color = rgb(80, 150, 255),
				range = 46,
				brightness = 2.4,
				beat = "Breathe",
				phase = 0.5,
			},
		},
		shafts = {
			{
				from = at(0, 4, -128),
				to = at(0, 280, -128),
				wide = 30,
				wideEnd = 70,
				color = rgb(176, 90, 255),
				strength = 0.34,
				beat = "Breathe",
			},
		},
		motes = {
			{
				kind = "Spores",
				color = rgb(216, 150, 255),
				rate = 9,
				at = at(0, 4, -100),
				area = at(130, 4, 130),
			},
		},
		orbit = {
			prop = "WreckShard",
			lit = true,
			count = 7,
			middle = at(0, 112, -128),
			radius = 52,
			height = 34,
			scale = 0.34,
			speed = 0.9,
		},
		arcs = {
			spots = { at(-62, 40, -128), at(0, 88, -128), at(62, 40, -128), at(96, 14, -44) },
			color = rgb(206, 130, 255),
		},
	},
	-- They breathe. Something small is watching you from between them.
	AlienNest = {
		sun = 0.5,
		ambient = rgb(96, 138, 92),
		air = rgb(50, 110, 40),
		decay = rgb(16, 40, 14),
		density = 0.3,
		haze = 1.8,
		tint = rgb(230, 255, 220),
		saturation = 0.1,
		contrast = 0.12,
		glow = "Wave",
		lamps = {
			{
				at = at(0, 26, -74),
				color = rgb(130, 255, 60),
				range = 60,
				brightness = 4,
				beat = "Heart",
			},
			{
				at = at(-62, 9, -58),
				color = rgb(170, 255, 60),
				range = 40,
				brightness = 2.4,
				beat = "Breathe",
				phase = 0.3,
			},
			{
				at = at(66, 9, -50),
				color = rgb(60, 255, 130),
				range = 40,
				brightness = 2.4,
				beat = "Breathe",
				phase = 0.6,
			},
			{
				at = at(10, 9, 76),
				color = rgb(170, 255, 60),
				range = 40,
				brightness = 2,
				beat = "Breathe",
				phase = 0.85,
			},
		},
		shafts = {},
		motes = {
			{
				kind = "Mist",
				color = rgb(86, 150, 70),
				rate = 1,
				at = at(0, 4, -20),
				area = at(190, 4, 190),
			},
			{
				kind = "Spores",
				color = rgb(190, 255, 120),
				rate = 8,
				at = at(0, 5, -50),
				area = at(150, 5, 150),
			},
		},
		watchers = { count = 9, near = 74, far = 128, color = rgb(255, 214, 60) },
	},
}

function PlaceMoods.For(id: string): Mood?
	return MOODS[id]
end

-- How bright a light is just now, 0 to 1. `along` is how far out or round it stands, 0 to 1.
function PlaceMoods.BeatAt(beat: Beat, now: number, phase: number, along: number?): number
	if beat == "Breathe" then
		return 0.62 + 0.38 * math.sin((now / 5.2 + phase) * math.pi * 2)
	elseif beat == "Heart" then
		local turn = (now / 1.9 + phase) % 1
		local first = math.exp(-((turn - 0.12) / 0.07) ^ 2)
		local second = math.exp(-((turn - 0.34) / 0.09) ^ 2) * 0.7
		return 0.26 + 0.74 * math.max(first, second)
	elseif beat == "Flicker" then
		return math.clamp(0.74 + 0.5 * math.noise(now * 3.1, phase * 31, 4.7), 0.35, 1)
	elseif beat == "Blink" then
		return if (now / 2.2 + phase) % 1 < 0.16 then 1 else 0.04
	elseif beat == "Dying" then
		-- Mostly there. Now and then it stutters, and once in a while it goes right out.
		local slow = math.noise(now * 0.31, phase * 17, 9.3)
		if slow > 0.22 then
			return if math.noise(now * 9, phase * 7, 1.1) > 0 then 0.9 else 0.12
		end
		return 0.86 + 0.14 * math.sin(now * 2 + phase * 9)
	elseif beat == "Wave" then
		local turn = (now / 3.4 + phase - (along or 0)) % 1
		return 0.34 + 0.66 * math.exp(-((turn - 0.2) / 0.16) ^ 2)
	elseif beat == "Chase" then
		local behind = (now / 9 + phase - (along or 0)) % 1
		return 0.3 + 0.7 * math.exp(-behind * 5)
	end
	return 1
end

-- How far into a place this is: 1 where it is level, 0 well outside or high above it.
function PlaceMoods.Within(flat: number, offset: Vector3): number
	local away = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local across = math.clamp((flat * 2.1 - away) / (flat * 1.15), 0, 1)
	local over = math.clamp((430 - offset.Y) / 200, 0, 1)
	local share = across * over
	return share * share * (3 - 2 * share)
end

return table.freeze(PlaceMoods)
