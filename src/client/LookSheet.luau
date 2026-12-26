--!strict

-- Written by assets/ui/build_ui.py. Where each picture is on the two sheets.
local LookSheet = {}

export type Spot = { at: Vector2, size: Vector2, slice: Rect? }

LookSheet.IconCell = 128
LookSheet.Icons = table.freeze({
	Smash = 0,
	Charge = 1,
	Car = 2,
	Beam = 3,
	Rocks = 4,
	Leap = 5,
	Clap = 6,
	Quake = 7,
	Whirlpool = 8,
	Pack = 9,
	Evolve = 10,
	Jump = 11,
	Hide = 12,
	Feast = 13,
	Stride = 14,
	Pulse = 15,
	City = 16,
	Core = 17,
	Power = 18,
	Kaiju = 19,
	Factory = 20,
	Crate = 21,
	Drop = 22,
	Eye = 23,
	MachineGun = 24,
	Minigun = 25,
	Cannon = 26,
	Rocket = 27,
	Tank = 28,
	Gunship = 29,
	Buggy = 30,
	Submarine = 31,
	Jetpack = 32,
	Strike = 33,
	Repair = 34,
	Upgrade = 35,
	Money = 36,
	Person = 37,
	Clock = 38,
	Cog = 39,
	Trophy = 40,
	Map = 41,
	Run = 42,
	Exit = 43,
	Flag = 44,
	Look = 45,
	Claw = 46,
	Tower = 47,
	Boom = 48,
	Roar = 49,
	Star = 50,
	Shield = 51,
	Throw = 52,
	Sound = 53,
	Fire = 54,
	Swipe = 55,
	Shark = 56,
	Golem = 57,
	Lift = 58,
	Fist = 59,
	Nest = 60,
	Meteor = 61,
	Volcano = 62,
	Dash = 63,
}) :: { [string]: number }

LookSheet.Shapes = table.freeze({
	Poster = {
		at = Vector2.new(4, 4),
		size = Vector2.new(260, 360),
		slice = Rect.new(60, 60, 200, 196),
	},
	Rays = {
		at = Vector2.new(4, 370),
		size = Vector2.new(224, 200),
		slice = nil,
	},
	Fangs = {
		at = Vector2.new(270, 4),
		size = Vector2.new(280, 280),
		slice = nil,
	},
	Vignette = {
		at = Vector2.new(4, 758),
		size = Vector2.new(128, 128),
		slice = nil,
	},
	Torn = {
		at = Vector2.new(234, 370),
		size = Vector2.new(288, 176),
		slice = Rect.new(56, 48, 232, 128),
	},
	TornPaint = {
		at = Vector2.new(528, 370),
		size = Vector2.new(288, 176),
		slice = Rect.new(56, 48, 232, 128),
	},
	Burst = {
		at = Vector2.new(556, 4),
		size = Vector2.new(320, 250),
		slice = nil,
	},
	Disc = {
		at = Vector2.new(822, 370),
		size = Vector2.new(176, 176),
		slice = nil,
	},
	Bolt = {
		at = Vector2.new(4, 576),
		size = Vector2.new(176, 176),
		slice = nil,
	},
	Plate = {
		at = Vector2.new(138, 758),
		size = Vector2.new(128, 128),
		slice = Rect.new(34, 34, 94, 84),
	},
	PlateScrews = {
		at = Vector2.new(752, 576),
		size = Vector2.new(160, 160),
		slice = Rect.new(52, 52, 108, 96),
	},
	PlateFlat = {
		at = Vector2.new(476, 758),
		size = Vector2.new(96, 96),
		slice = Rect.new(28, 28, 68, 68),
	},
	PinRound = {
		at = Vector2.new(272, 758),
		size = Vector2.new(100, 122),
		slice = nil,
	},
	PinSquare = {
		at = Vector2.new(378, 758),
		size = Vector2.new(92, 112),
		slice = nil,
	},
	Chevron = {
		at = Vector2.new(578, 758),
		size = Vector2.new(72, 72),
		slice = nil,
	},
	Scratches = {
		at = Vector2.new(186, 576),
		size = Vector2.new(560, 170),
		slice = nil,
	},
	BarTorn = {
		at = Vector2.new(4, 892),
		size = Vector2.new(400, 68),
		slice = Rect.new(40, 20, 360, 48),
	},
	BarFill = {
		at = Vector2.new(410, 892),
		size = Vector2.new(400, 52),
		slice = Rect.new(30, 16, 370, 36),
	},
	Stripes = {
		at = Vector2.new(4, 966),
		size = Vector2.new(440, 40),
		slice = nil,
	},
} :: { [string]: Spot })

return table.freeze(LookSheet)
