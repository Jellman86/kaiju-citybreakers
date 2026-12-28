--!strict

-- Pooled 3D sound effects on the Roblox Audio API. Every recording comes from
-- Roblox's licensed Creator Store partners or ships with the client; see
-- assets/ASSET_REGISTER.md. Huge things are ordinary recordings slowed right
-- down and layered, which is what gives the kaiju its weight.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local SoundLevels = require(ReplicatedStorage.Shared.SoundLevels)
local SoundRules = require(ReplicatedStorage.Shared.SoundRules)

local Sfx = {}

-- `from` skips the quiet before the sound, so it lands on the frame it belongs to.
-- `gain` brings recordings made at different levels to about the same loudness. What goes on
-- and on goes round `round`, a steady stretch whose end runs into its beginning.
type Clip = { asset: string, from: number, gain: number, round: NumberRange? }
-- The layers of a sound are in order of what matters: with a lot going on only the first
-- ones are played (SoundRules.LayersFor).
type Layer = {
	assets: { string | Clip },
	volume: number,
	speed: NumberRange,
	length: number?,
	delay: number?,
	-- Only while the thing it belongs to is moving, for something that goes on and on.
	rolls: boolean?,
}
type Definition = {
	layers: { Layer },
	range: number,
	gap: number,
}
type Voice = {
	attachment: Attachment,
	player: AudioPlayer,
	emitter: AudioEmitter,
	link: Wire,
	gain: number,
	-- What it was last told to be, before anything bigger was in the way.
	volume: number,
	token: number,
	freeAt: number,
	rank: number,
	loud: number,
}
type Loop = {
	layers: { Voice },
	volumes: { number },
	speeds: { number },
	rolls: { boolean },
	scale: number,
	-- How much of what only rolls is heard.
	rolling: number,
	stopped: boolean,
}

local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local ROCK = { "rbxassetid://9118617342", "rbxassetid://9118617328", "rbxassetid://9118617344" }
local ZAP = { "rbxassetid://9116272374", "rbxassetid://9116277954", "rbxassetid://9116277062" }
local ROAR = { "rbxassetid://9113980319", "rbxassetid://9113980512" }
local RUBBLE = "rbxassetid://9114221752"
local SAND = "rbxassetid://9118770617"
local function clip(id: number, from: number, gain: number, round: NumberRange?): Clip
	return { asset = `rbxassetid://{id}`, from = from, gain = gain, round = round }
end

local STOMP = { clip(9125404769, 0, 1.8), clip(9125404774, 0, 1.7) }
local THUNDER = { clip(9120021794, 0.2, 1.85), clip(9120021237, 6.4, 1.6) }
local LASER = { clip(9118792593, 0.19, 2), clip(9118793089, 0.2, 2), clip(9118792577, 0.2, 2.2) }
local HEAVY_LASER = { clip(9118795907, 0.14, 2), clip(9118795909, 0.15, 2.4) }
local MORTAR = { clip(9114361755, 0.03, 3.1), clip(9114363398, 0.02, 2.2) }
local GUNSHOT = { clip(9113176384, 0, 0.8), clip(9113176480, 0, 0.8), clip(9113176321, 0, 0.8) }
local MISSILE = { clip(9126009951, 0.12, 2.6), clip(9126010171, 0.24, 2.6) }
local BLAST = { clip(9117876706, 0.12, 1.15), clip(9117876319, 0.36, 1.5) }
local WALL = { clip(9120479801, 0, 0.7), clip(9120479831, 0.4, 0.9) }
local CRASH = { clip(9116546593, 0.2, 1.5), clip(9116546968, 0.2, 1.2) }
local DENT = { clip(9120387061, 0.6, 0.8) }
local JET = { clip(9119414082, 0.9, 3, NumberRange.new(27.1, 31.2943)) }
local PLANE = { clip(9112812185, 0.2, 2, NumberRange.new(3.5, 7.6684)) }
local FALLING = { clip(9125693640, 0.95, 3) }
local SIREN = { clip(9113073742, 2.4, 2.2) }
local GROWL = { clip(9113980507, 0.55, 2.5), clip(9113980507, 5.1, 1) }
local LION = { clip(9116302323, 0.05, 1.5), clip(9116302511, 0.1, 1.2) }
local SNAP =
	{ clip(9125466463, 0.02, 0.9), clip(9125466992, 0.02, 0.9), clip(9125467223, 0.04, 0.9) }
local DING = { clip(9126073318, 0.1, 3) }
local TICK = { clip(9126073001, 0.12, 3), clip(9126073026, 0.12, 3) }
local COMET = { clip(9125445726, 0.7, 1.3) }
local ARC = { clip(9114524356, 0.2, 1.1, NumberRange.new(17.4, 21.059)) }
local DIESEL = { clip(9114776377, 17.9, 1.8, NumberRange.new(17.9, 24.1542)) }
local WINGS = { clip(9125738421, 0.8, 3) }
local GLASS = { clip(9114590265, 0, 2.9), clip(9113966327, 0, 0.6) }
local WHALE = { clip(9126210261, 0, 2), clip(9126210253, 0, 1.4), clip(9126210358, 0, 1.4) }
local SEA_WAVE = { clip(9120610532, 0, 1.4) }
local TORRENT = { clip(9120559990, 1, 1.3, NumberRange.new(8.9, 14.2461)) }
local GUSH = { clip(9120549564, 1, 1.4, NumberRange.new(5.5, 13.4927)) }
local BUBBLE = { clip(9120311324, 2.6, 1.8), clip(9112752570, 5, 1.8) }
-- The low ones, which go under anything heavy.
local SUB = { clip(9119661511, 0.1, 1.6), clip(9119661508, 0.12, 1.6) }
local DEEP = { clip(9125484367, 0, 1.6), clip(9125484743, 0, 1.3) }
local CRUNCH = { clip(9118614998, 0.16, 1.2) }
local BURST = { clip(9114224721, 0, 1.2) }
local HULL = { clip(9116892199, 0.3, 1.4) }
local DEMOLITION = { clip(9125486009, 8.2, 1.3) }
local GROAN = { clip(9125667610, 1.1, 0.8), clip(9116638410, 1, 1.3) }
local PULSE = clip(9119845261, 0, 1, NumberRange.new(3, 8.8599))
-- Engines. A helicopter is the beat of its blades, ten a second, and that has to be in a range
-- the loudspeaker of a tablet can play: the first one this had was nearly all below 60 Hz.
local HUEY = { clip(9113417360, 7.8, 2, NumberRange.new(7.8, 12.1486)) }
local CART = { clip(9112786418, 4.8, 3, NumberRange.new(4.8, 8.9879)) }
local TRACKS = { clip(9112908684, 3.1, 1.4, NumberRange.new(3.1, 6.9315)) }
local SCREW = { clip(9119663854, 5.3, 5, NumberRange.new(5.3, 8.4908)) }
local POD = { clip(9125767745, 3, 3, NumberRange.new(3, 6.8232)) }
local WIND_UP = { clip(9125390323, 0.12, 1.3) }
local IGNITION = { clip(9125345489, 0.34, 1.7) }
local DOOR = { clip(9112914966, 1.86, 1) }

local function range(low: number, high: number?): NumberRange
	return NumberRange.new(low, high or low)
end

-- After changing one of these run tools/sound/measure.sh: how loud it is by itself is in
-- SoundLevels, and so is how loud it should be.
local DEFINITIONS: { [string]: Definition } = {
	Footstep = {
		range = 900,
		gap = 0.16,
		layers = {
			-- The weight for a television, and the crunch for a loudspeaker that has no bass.
			{ assets = STOMP, volume = 1.05, speed = range(0.68, 0.82), length = 1.8 },
			{ assets = ROCK, volume = 0.8, speed = range(0.46, 0.6), length = 1.5 },
		},
	},
	Splash = {
		range = 500,
		gap = 0.2,
		layers = { { assets = { SPLASH }, volume = 0.9, speed = range(0.5, 0.62), length = 2.5 } },
	},
	Roar = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = ROAR, volume = 1.6, speed = range(0.62, 0.72) },
			{ assets = ROAR, volume = 1, speed = range(0.4, 0.46) },
			-- As its mouth opens, the ground answers.
			{ assets = DEEP, volume = 1, speed = range(0.6, 0.66), length = 4.5, delay = 0.4 },
		},
	},
	-- Tecton is lower and shorter of breath than Brontide.
	RoarTecton = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = LION, volume = 1.5, speed = range(0.42, 0.48), length = 4 },
			{ assets = ROAR, volume = 0.7, speed = range(0.34, 0.38) },
			{ assets = DEEP, volume = 1.1, speed = range(0.52, 0.58), length = 4.5, delay = 0.35 },
		},
	},
	-- Maelgrim sings before it roars.
	RoarMaelgrim = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = WHALE, volume = 1.8, speed = range(0.62, 0.7), length = 4.5 },
			{ assets = ROAR, volume = 1.4, speed = range(0.5, 0.55), delay = 0.35 },
			{ assets = DEEP, volume = 1, speed = range(0.6, 0.66), length = 4.5, delay = 0.5 },
			{ assets = BUBBLE, volume = 0.5, speed = range(0.6), length = 3 },
		},
	},
	-- Perigon does not roar so much as call: high, slow and from a long way down.
	RoarPerigon = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = WHALE, volume = 1.3, speed = range(1.25, 1.4), length = 4.5 },
			{ assets = WHALE, volume = 1.2, speed = range(0.34, 0.38), length = 5 },
			{ assets = DEEP, volume = 1, speed = range(0.56, 0.62), length = 4.5, delay = 0.3 },
			{ assets = GROWL, volume = 0.6, speed = range(0.5, 0.55), delay = 0.4 },
		},
	},
	-- Gravity turned off, and turned back on.
	LiftUp = {
		range = 1500,
		gap = 0.4,
		layers = {
			{ assets = { PULSE }, volume = 1.2, speed = range(0.5, 0.55), length = 2.2 },
			{ assets = WHALE, volume = 0.8, speed = range(0.7), length = 3 },
			{ assets = { RUBBLE }, volume = 0.5, speed = range(0.6), length = 2.2 },
		},
	},
	LiftDrop = {
		range = 1900,
		gap = 0.4,
		layers = {
			{ assets = BLAST, volume = 1.05, speed = range(0.7, 0.8), length = 3 },
			{ assets = STOMP, volume = 1.2, speed = range(0.5), length = 3 },
			{ assets = WALL, volume = 0.6, speed = range(0.7, 0.8), length = 4 },
		},
	},
	WhaleSong = {
		range = 1700,
		gap = 8,
		layers = { { assets = WHALE, volume = 0.8, speed = range(0.8, 0.95), length = 9 } },
	},
	-- Heard now and then in the places they belong to (SoundBeds).
	ReefBubbles = {
		range = 600,
		gap = 2,
		layers = { { assets = BUBBLE, volume = 0.45, speed = range(0.8, 1.15), length = 3 } },
	},
	WreckGroan = {
		range = 900,
		gap = 5,
		layers = { { assets = GROAN, volume = 0.3, speed = range(0.5, 0.68), length = 7 } },
	},
	-- The glass over a city coming down.
	DomeBreak = {
		range = 2200,
		gap = 0.3,
		layers = {
			{ assets = GLASS, volume = 1.2, speed = range(0.62, 0.72) },
			{ assets = GLASS, volume = 1, speed = range(0.42, 0.5), delay = 0.2 },
			{ assets = GUSH, volume = 1, speed = range(0.6), length = 4 },
			{ assets = { BOOM }, volume = 0.9, speed = range(0.4), length = 2 },
		},
	},
	-- A few windows giving way to a roar.
	WindowsBreak = {
		range = 700,
		gap = 1,
		layers = { { assets = GLASS, volume = 0.6, speed = range(0.95, 1.15), length = 1.8 } },
	},
	-- The sea coming through what is left of it, and then down the street.
	FloodCrash = {
		range = 1600,
		gap = 1,
		layers = {
			{ assets = SEA_WAVE, volume = 1.5, speed = range(0.72, 0.8), length = 9 },
			{ assets = { SPLASH }, volume = 1.4, speed = range(0.32) },
			{ assets = { BOOM }, volume = 1, speed = range(0.36), length = 3 },
		},
	},
	FloodRun = {
		range = 700,
		gap = 0,
		layers = {
			{ assets = TORRENT, volume = 1.3, speed = range(0.62) },
			{ assets = GUSH, volume = 1, speed = range(0.45) },
		},
	},
	-- Water turning faster and faster, then everything thrown out of it.
	WhirlpoolStart = {
		range = 1300,
		gap = 0.5,
		layers = {
			{ assets = GUSH, volume = 1.3, speed = range(0.8, 0.9), length = 2.6 },
			{ assets = BUBBLE, volume = 0.9, speed = range(0.8), length = 2.4 },
			{ assets = ROAR, volume = 0.8, speed = range(0.6), length = 1.5 },
		},
	},
	WhirlpoolBurst = {
		range = 1500,
		gap = 0.4,
		layers = {
			{ assets = { SPLASH }, volume = 1.5, speed = range(0.34, 0.4) },
			{ assets = { BOOM }, volume = 1, speed = range(0.42, 0.48), length = 2 },
			{ assets = GUSH, volume = 0.9, speed = range(0.7), length = 2.5 },
		},
	},
	Charge = {
		range = 1100,
		gap = 0.5,
		layers = { { assets = ROAR, volume = 1.1, speed = range(0.86, 0.95), length = 1.5 } },
	},
	QuakeWindup = {
		range = 1100,
		gap = 0.5,
		layers = { { assets = ROAR, volume = 1.1, speed = range(0.44, 0.5), length = 1.6 } },
	},
	Quake = {
		range = 1800,
		gap = 0.5,
		layers = {
			{ assets = ROCK, volume = 1.3, speed = range(0.28, 0.34), length = 3 },
			{ assets = SUB, volume = 1.4, speed = range(0.6, 0.68), length = 4 },
			{
				assets = { RUBBLE },
				volume = 1.1,
				speed = range(0.5, 0.6),
				length = 3,
				delay = 0.15,
			},
			{ assets = { BOOM }, volume = 1.3, speed = range(0.24, 0.28), length = 2.6 },
		},
	},
	-- The end of a jump, with everything it weighs.
	Slam = {
		range = 1900,
		gap = 0.4,
		layers = {
			{ assets = CRUNCH, volume = 1.5, speed = range(0.58, 0.68), length = 4 },
			{ assets = DEEP, volume = 1.5, speed = range(0.74, 0.82), length = 4.5 },
			{ assets = { BOOM }, volume = 1.3, speed = range(0.26, 0.3), length = 3 },
			{
				assets = { RUBBLE },
				volume = 1.1,
				speed = range(0.5, 0.58),
				length = 3.4,
				delay = 0.12,
			},
		},
	},
	-- The arm coming round, before anybody knows whether it hits.
	SmashSwing = {
		range = 500,
		gap = 0.2,
		layers = {
			{ assets = COMET, volume = 0.3, speed = range(0.52, 0.64), length = 0.8 },
		},
	},
	-- Down on both feet, and no attack.
	Land = {
		range = 1300,
		gap = 0.3,
		layers = {
			{ assets = CRUNCH, volume = 1.1, speed = range(0.72, 0.84), length = 2.6 },
			{ assets = STOMP, volume = 1.3, speed = range(0.6, 0.7), length = 2.4 },
			{ assets = { SAND }, volume = 1, speed = range(0.66, 0.78), length = 2.6, delay = 0.1 },
		},
	},
	-- What it can take is not nothing.
	KaijuHurt = {
		range = 900,
		gap = 1.6,
		layers = {
			{ assets = GROWL, volume = 0.75, speed = range(0.72, 0.86), length = 1.1 },
			{ assets = ROCK, volume = 0.5, speed = range(0.6, 0.75), length = 0.9 },
		},
	},
	-- It has nothing left: a last cry, and then all of it hits the ground.
	KaijuDown = {
		range = 6000,
		gap = 3,
		layers = {
			{ assets = ROAR, volume = 1.6, speed = range(0.44, 0.48), length = 3.6 },
			{ assets = DEEP, volume = 1.7, speed = range(0.54, 0.6), length = 6, delay = 0.9 },
			{ assets = CRUNCH, volume = 1.6, speed = range(0.5, 0.56), length = 5, delay = 0.9 },
			{ assets = { RUBBLE }, volume = 1.2, speed = range(0.5), length = 5, delay = 1.05 },
		},
	},
	-- Left alone at last, and getting better.
	HealStart = {
		range = 700,
		gap = 8,
		layers = {
			{ assets = WHALE, volume = 0.8, speed = range(1.05, 1.12), length = 3 },
			{ assets = { PULSE }, volume = 0.9, speed = range(1.55), length = 2.2, delay = 0.2 },
			{ assets = DING, volume = 0.3, speed = range(0.62), length = 1.8, delay = 0.5 },
		},
	},
	-- A goal of its own done, or a commander beaten.
	Reward = {
		range = 0,
		gap = 0.5,
		layers = {
			{ assets = { PULSE }, volume = 1, speed = range(1.3), length = 1.4 },
			{ assets = DING, volume = 0.5, speed = range(0.62), length = 1.6, delay = 0.06 },
			{ assets = BURST, volume = 0.3, speed = range(0.7), length = 1.8, delay = 0.12 },
		},
	},
	SmashHit = {
		range = 800,
		gap = 0.1,
		layers = {
			{ assets = WALL, volume = 1, speed = range(0.8, 0.95), length = 2.2 },
			{ assets = SUB, volume = 1, speed = range(0.95, 1.05), length = 1.5 },
			{ assets = ROCK, volume = 0.9, speed = range(0.45, 0.6), length = 2 },
		},
	},
	-- Both fists at once, the last blow of a row.
	SmashFinish = {
		range = 1500,
		gap = 0.2,
		layers = {
			{ assets = WALL, volume = 1.2, speed = range(0.62, 0.7), length = 3 },
			{ assets = DEEP, volume = 1.4, speed = range(0.88, 0.96), length = 3.6 },
			{ assets = CRUNCH, volume = 1.1, speed = range(0.7, 0.8), length = 3 },
			{ assets = { SAND }, volume = 1.2, speed = range(0.6, 0.7), length = 3, delay = 0.15 },
		},
	},
	-- The core of a city being struck: a great bell with something breaking in it. Blows
	-- that follow each other get lower and louder (SoundRules.NextInRow).
	CoreHit = {
		range = 1500,
		gap = 0.16,
		layers = {
			{ assets = HULL, volume = 1.4, speed = range(0.9, 0.98), length = 3 },
			{ assets = SUB, volume = 0.7, speed = range(0.72, 0.8), length = 2.4 },
			{ assets = CRASH, volume = 0.45, speed = range(0.6, 0.7), length = 1.6 },
			{ assets = ZAP, volume = 0.35, speed = range(0.6, 0.7), length = 1 },
		},
	},
	SmashMiss = {
		range = 500,
		gap = 0.1,
		layers = { { assets = ROCK, volume = 0.7, speed = range(0.36, 0.42), length = 2 } },
	},
	Collapse = {
		range = 1600,
		gap = 0.12,
		layers = {
			{ assets = WALL, volume = 1, speed = range(0.55, 0.65), length = 4.2 },
			{ assets = SUB, volume = 1.1, speed = range(0.55, 0.62), length = 4.2 },
			{ assets = { RUBBLE }, volume = 1.1, speed = range(0.55, 0.7), length = 4.2 },
		},
	},
	-- A tall building starts to go over, and lands.
	TimberCreak = {
		range = 900,
		gap = 0.4,
		layers = {
			{ assets = WHALE, volume = 0.8, speed = range(0.5, 0.58), length = 2.6 },
			{ assets = DENT, volume = 0.9, speed = range(0.34, 0.4), length = 1.4 },
			{ assets = WALL, volume = 0.6, speed = range(0.6, 0.7), length = 1.4, delay = 0.7 },
		},
	},
	TimberLand = {
		range = 1800,
		gap = 0.2,
		layers = {
			{ assets = WALL, volume = 1.2, speed = range(0.5, 0.58), length = 3 },
			{ assets = DEEP, volume = 1.4, speed = range(0.66, 0.74), length = 4 },
			{ assets = { RUBBLE }, volume = 1.1, speed = range(0.5, 0.6), length = 4, delay = 0.1 },
			{ assets = { BOOM }, volume = 1.2, speed = range(0.4, 0.46), length = 2 },
		},
	},
	SmallCollapse = {
		range = 700,
		gap = 0.12,
		layers = {
			{ assets = WALL, volume = 0.65, speed = range(0.95, 1.1), length = 2.6 },
			{ assets = { SAND }, volume = 0.7, speed = range(0.8, 1), length = 2.6 },
		},
	},
	Crunch = {
		range = 380,
		gap = 0.12,
		layers = {
			{ assets = CRASH, volume = 0.6, speed = range(0.95, 1.15), length = 1.5 },
		},
	},
	Bump = {
		range = 160,
		gap = 0.2,
		layers = {
			{ assets = DENT, volume = 0.4, speed = range(0.95, 1.15), length = 0.5 },
		},
	},
	BeamStart = {
		range = 1600,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1.2, speed = range(0.5, 0.58), length = 3.5 },
			{ assets = ROAR, volume = 0.9, speed = range(0.55, 0.6) },
		},
	},
	-- A rising whine under a growl while the beam gathers.
	BeamCharge = {
		range = 1200,
		gap = 0.5,
		layers = {
			{ assets = { PULSE }, volume = 1, speed = range(2.1), length = 0.7 },
			{ assets = ROAR, volume = 0.8, speed = range(0.38, 0.42), length = 1.2 },
		},
	},
	Thunder = {
		range = 1700,
		gap = 0.4,
		layers = {
			{ assets = THUNDER, volume = 1.5, speed = range(0.95, 1.05), length = 4.5 },
			{ assets = ZAP, volume = 0.9, speed = range(0.62, 0.72), length = 3 },
			{ assets = { BOOM }, volume = 0.8, speed = range(0.5, 0.56), length = 2 },
		},
	},
	Heave = {
		range = 900,
		gap = 0.4,
		layers = {
			{ assets = ROCK, volume = 1.2, speed = range(0.42, 0.5), length = 2 },
			{ assets = ROAR, volume = 0.9, speed = range(0.58, 0.64), length = 1.2, delay = 0.2 },
		},
	},
	Hurl = {
		range = 700,
		gap = 0.15,
		layers = {
			{ assets = COMET, volume = 0.8, speed = range(0.8, 0.95), length = 1.5 },
		},
	},
	-- Perigon's stars: called up, sent off, and striking.
	StarsCall = {
		range = 1300,
		gap = 0.5,
		layers = {
			{ assets = WHALE, volume = 1, speed = range(1.7, 1.85), length = 2 },
			{ assets = { PULSE }, volume = 0.9, speed = range(0.8, 0.88), length = 2 },
			{ assets = DING, volume = 0.5, speed = range(0.5), length = 1.8, delay = 0.25 },
		},
	},
	StarShot = {
		range = 900,
		gap = 0.08,
		layers = {
			{ assets = COMET, volume = 0.6, speed = range(1.45, 1.75), length = 1 },
			{ assets = { PULSE }, volume = 0.45, speed = range(1.7, 2), length = 0.8 },
		},
	},
	StarHit = {
		range = 1000,
		gap = 0.07,
		layers = {
			{ assets = ZAP, volume = 0.7, speed = range(1.05, 1.25), length = 0.7 },
			{ assets = BLAST, volume = 0.5, speed = range(1.25, 1.4), length = 1.2 },
		},
	},
	-- A blow turned away by the shield over a core, and that shield giving out.
	ShieldHit = {
		range = 900,
		gap = 0.14,
		layers = {
			{ assets = ZAP, volume = 0.6, speed = range(1.3, 1.5), length = 0.5 },
			{ assets = DING, volume = 0.6, speed = range(0.55, 0.62), length = 1 },
		},
	},
	ShieldDown = {
		range = 0,
		gap = 1,
		layers = {
			{ assets = GLASS, volume = 1.1, speed = range(0.62, 0.7), length = 3 },
			{ assets = DEEP, volume = 1.2, speed = range(0.7, 0.76), length = 4 },
			{ assets = { PULSE }, volume = 1, speed = range(0.75), length = 1.8 },
			{ assets = GLASS, volume = 0.7, speed = range(0.44, 0.5), length = 3.4, delay = 0.22 },
		},
	},
	-- Skybreaker's bolt: thunder without the long roll.
	Pulse = {
		range = 1100,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1, speed = range(0.85, 1), length = 2.2 },
			{ assets = THUNDER, volume = 0.9, speed = range(1.2, 1.3), length = 1.6 },
		},
	},
	Evolve = {
		range = 2200,
		gap = 0.5,
		layers = {
			{ assets = DEEP, volume = 1.4, speed = range(0.62, 0.7), length = 4 },
			{ assets = ZAP, volume = 0.8, speed = range(0.5, 0.55), length = 3.5, delay = 0.15 },
			{ assets = { PULSE }, volume = 1.6, speed = range(1.3), length = 1.4 },
			{ assets = BURST, volume = 0.6, speed = range(0.5, 0.55), length = 3.5, delay = 0.1 },
		},
	},
	Upgrade = {
		range = 520,
		gap = 0.2,
		layers = {
			{ assets = CRASH, volume = 0.5, speed = range(1.2, 1.3), length = 0.7 },
			{ assets = DING, volume = 0.8, speed = range(0.95, 1), length = 1.6, delay = 0.2 },
		},
	},
	-- A gun put up: set down, bolted, and on.
	GunBuilt = {
		range = 500,
		gap = 0.3,
		layers = {
			{ assets = DENT, volume = 1, speed = range(0.5, 0.56), length = 0.9 },
			{ assets = DING, volume = 0.7, speed = range(0.75), length = 1.6, delay = 0.42 },
			{ assets = DENT, volume = 0.7, speed = range(0.85, 0.95), length = 0.5, delay = 0.22 },
		},
	},
	-- And one torn apart: metal first, then what was in it.
	GunWreck = {
		range = 1400,
		gap = 0.12,
		layers = {
			{ assets = CRASH, volume = 1.2, speed = range(0.62, 0.72), length = 3 },
			{ assets = BLAST, volume = 0.9, speed = range(0.9, 1.05), length = 2.6 },
			{ assets = HULL, volume = 0.6, speed = range(1, 1.15), length = 1.8, delay = 0.12 },
		},
	},
	-- What this player ordered has rolled out.
	UnitReady = {
		range = 0,
		gap = 1,
		layers = {
			{ assets = DIESEL, volume = 0.8, speed = range(1.6, 1.7), length = 1.4 },
			{ assets = DING, volume = 0.6, speed = range(0.8), length = 1.6, delay = 0.1 },
			{ assets = DENT, volume = 0.5, speed = range(0.7), length = 0.6 },
		},
	},
	-- Something nobody else can have.
	Treasure = {
		range = 600,
		gap = 0.5,
		layers = {
			{ assets = DING, volume = 0.8, speed = range(1), length = 1.8 },
			{ assets = DING, volume = 0.9, speed = range(1.5), length = 2.4, delay = 0.28 },
			{ assets = DING, volume = 0.8, speed = range(1.26), length = 1.8, delay = 0.14 },
			{ assets = BURST, volume = 0.4, speed = range(1), length = 2.4, delay = 0.3 },
		},
	},
	MineBlast = {
		range = 1200,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 1, speed = range(0.82, 0.95), length = 1.4 },
			{ assets = BLAST, volume = 0.8, speed = range(1.05, 1.2), length = 2 },
			{
				assets = { SAND },
				volume = 1.2,
				speed = range(0.9, 1.05),
				length = 2.4,
				delay = 0.1,
			},
		},
	},
	-- A whole vehicle driven into the kaiju, and the bits of it coming down.
	RamHit = {
		range = 1800,
		gap = 0.4,
		layers = {
			{ assets = CRASH, volume = 1.5, speed = range(0.6, 0.68), length = 3.2 },
			{ assets = SUB, volume = 1.5, speed = range(0.76, 0.84), length = 2.6 },
			{ assets = HULL, volume = 1, speed = range(0.6, 0.68), length = 3 },
			{ assets = CRASH, volume = 0.7, speed = range(1, 1.15), length = 1.8, delay = 0.5 },
		},
	},
	-- This player has been hit, on foot or in what they drive.
	Hurt = {
		range = 0,
		gap = 0.35,
		layers = {
			{ assets = DENT, volume = 1, speed = range(1.05, 1.3), length = 0.5 },
			{ assets = SUB, volume = 0.4, speed = range(1.2, 1.35), length = 0.6 },
		},
	},
	BoulderHit = {
		range = 1500,
		gap = 0.2,
		layers = {
			{ assets = { BOOM }, volume = 1, speed = range(0.42, 0.5), length = 1.8 },
			{ assets = ROCK, volume = 1.1, speed = range(0.4, 0.5), length = 2 },
			{ assets = { SAND }, volume = 1, speed = range(0.6, 0.7), length = 3, delay = 0.15 },
		},
	},
	Beam = {
		range = 1600,
		gap = 0,
		layers = {
			{ assets = ARC, volume = 1, speed = range(0.9) },
			{ assets = { PULSE }, volume = 0.9, speed = range(1.7) },
		},
	},
	Blaster = {
		range = 420,
		gap = 0.05,
		layers = {
			{ assets = LASER, volume = 0.6, speed = range(1.1, 1.25), length = 0.6 },
		},
	},
	Longshot = {
		range = 900,
		gap = 0.2,
		layers = {
			{ assets = HEAVY_LASER, volume = 0.9, speed = range(0.85, 0.95), length = 1.2 },
			{ assets = MORTAR, volume = 0.5, speed = range(1.4, 1.5), length = 0.8 },
		},
	},
	Railgun = {
		range = 1300,
		gap = 0.2,
		layers = {
			{ assets = HEAVY_LASER, volume = 1.1, speed = range(0.5, 0.56), length = 2 },
			{ assets = THUNDER, volume = 0.5, speed = range(1.5, 1.7), length = 1 },
			{ assets = { PULSE }, volume = 0.8, speed = range(0.7, 0.78), length = 2 },
		},
	},
	Trident = {
		range = 700,
		gap = 0.1,
		layers = {
			{ assets = ZAP, volume = 1, speed = range(0.85, 1), length = 1 },
			{ assets = ARC, volume = 0.5, speed = range(1.5, 1.8), length = 0.5 },
		},
	},
	RayGun = {
		range = 520,
		gap = 0.05,
		layers = {
			{ assets = { PULSE }, volume = 0.5, speed = range(2.1, 2.5), length = 0.4 },
			{ assets = LASER, volume = 0.55, speed = range(1.7, 1.9), length = 0.4 },
		},
	},
	Jetpack = {
		range = 260,
		gap = 0,
		layers = {
			{ assets = JET, volume = 0.6, speed = range(1.3) },
		},
	},
	Bite = {
		range = 240,
		gap = 0.08,
		layers = {
			{ assets = SNAP, volume = 0.6, speed = range(0.8, 1), length = 0.6 },
		},
	},
	-- One of the young bursting into light.
	HatchlingCry = {
		range = 560,
		gap = 0.12,
		layers = {
			{ assets = SNAP, volume = 0.8, speed = range(1.05, 1.3), length = 0.5 },
			{ assets = GROWL, volume = 0.6, speed = range(1.4, 1.75), length = 0.7 },
			{ assets = BURST, volume = 0.25, speed = range(1.4, 1.6), length = 0.8 },
		},
	},
	Bullet = {
		range = 520,
		gap = 0.07,
		layers = {
			{ assets = GUNSHOT, volume = 0.45, speed = range(0.72, 0.82), length = 0.5 },
		},
	},
	-- Several shots to a sound, or it would take a voice for every bullet.
	Minigun = {
		range = 520,
		gap = 0.1,
		layers = {
			{ assets = GUNSHOT, volume = 0.42, speed = range(1.1, 1.2), length = 0.3 },
			{
				assets = GUNSHOT,
				volume = 0.42,
				speed = range(1.1, 1.2),
				length = 0.3,
				delay = 0.08,
			},
			{
				assets = GUNSHOT,
				volume = 0.42,
				speed = range(1.1, 1.2),
				length = 0.3,
				delay = 0.16,
			},
		},
	},
	MinigunHeavy = {
		range = 700,
		gap = 0.1,
		layers = {
			{ assets = GUNSHOT, volume = 0.4, speed = range(0.86, 0.94), length = 0.3 },
			{
				assets = GUNSHOT,
				volume = 0.4,
				speed = range(0.86, 0.94),
				length = 0.3,
				delay = 0.06,
			},
			{
				assets = GUNSHOT,
				volume = 0.4,
				speed = range(0.86, 0.94),
				length = 0.3,
				delay = 0.12,
			},
			{
				assets = GUNSHOT,
				volume = 0.4,
				speed = range(0.86, 0.94),
				length = 0.3,
				delay = 0.18,
			},
		},
	},
	Flak = {
		range = 900,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 0.5, speed = range(1.7, 1.9), length = 0.5 },
			{ assets = MORTAR, volume = 0.45, speed = range(1.7, 1.9), length = 0.5, delay = 0.22 },
		},
	},
	FlakBurst = {
		range = 700,
		gap = 0.12,
		layers = {
			{ assets = { BOOM }, volume = 0.4, speed = range(1.5, 1.8), length = 0.7 },
		},
	},
	-- A missile thrown out of its cell by gas, before its motor lights.
	SiloPop = {
		range = 1100,
		gap = 0.08,
		layers = {
			{ assets = MORTAR, volume = 0.6, speed = range(1.45, 1.6), length = 0.6 },
			{ assets = JET, volume = 0.4, speed = range(1.3, 1.5), length = 0.5 },
		},
	},
	-- The long one can be heard across the island.
	HeavyCannon = {
		range = 2000,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 0.9, speed = range(0.72, 0.8), length = 2.2 },
			{ assets = BLAST, volume = 0.55, speed = range(1.05, 1.15), length = 1.8 },
			{ assets = { BOOM }, volume = 0.7, speed = range(0.7, 0.8), length = 1.6 },
		},
	},
	AutoCannon = {
		range = 1700,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 0.75, speed = range(1.2, 1.3), length = 0.9 },
			{ assets = BLAST, volume = 0.3, speed = range(1.6, 1.75), length = 0.7 },
		},
	},
	Cannon = {
		range = 1100,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 0.7, speed = range(0.95, 1.1), length = 1.6 },
			{ assets = BLAST, volume = 0.3, speed = range(1.35, 1.5), length = 1 },
		},
	},
	Rocket = {
		range = 1100,
		gap = 0.1,
		layers = {
			{ assets = MISSILE, volume = 0.9, speed = range(0.8, 0.9), length = 1.6 },
			{ assets = { BOOM }, volume = 0.3, speed = range(1.3, 1.5), length = 0.8 },
		},
	},
	-- A core's heart in a fist, and going off.
	Heartbeat = {
		range = 420,
		gap = 0.3,
		layers = {
			{ assets = { BOOM }, volume = 0.45, speed = range(0.42), length = 0.5 },
			{ assets = { BOOM }, volume = 0.3, speed = range(0.5), length = 0.5, delay = 0.2 },
		},
	},
	HeartBurst = {
		range = 3000,
		gap = 0.3,
		layers = {
			{ assets = THUNDER, volume = 1.2, speed = range(0.8, 0.9), length = 3 },
			{ assets = ZAP, volume = 1, speed = range(0.5, 0.6) },
			{ assets = { BOOM }, volume = 1.2, speed = range(0.3, 0.35), length = 2.6 },
		},
	},
	BigExplosion = {
		range = 1500,
		gap = 0.08,
		layers = {
			{ assets = BLAST, volume = 1.05, speed = range(0.85, 1), length = 2.8 },
			{ assets = { BOOM }, volume = 0.8, speed = range(0.5, 0.62), length = 2 },
		},
	},
	Explosion = {
		range = 1200,
		gap = 0.09,
		layers = { { assets = { BOOM }, volume = 0.85, speed = range(0.72, 0.95), length = 2.5 } },
	},
	Rotor = {
		range = 700,
		gap = 0,
		layers = { { assets = HUEY, volume = 1, speed = range(1.04) } },
	},
	-- Four small ones.
	Drone = {
		range = 340,
		gap = 0,
		layers = { { assets = HUEY, volume = 0.6, speed = range(2.3) } },
	},
	-- The same thing under water is a small submarine.
	Screw = {
		range = 480,
		gap = 0,
		layers = { { assets = SCREW, volume = 1, speed = range(0.62) } },
	},
	-- What a moon flyer hums with, carried through its own seat.
	Thrusters = {
		range = 520,
		gap = 0,
		layers = {
			{ assets = POD, volume = 0.8, speed = range(0.82) },
			{ assets = JET, volume = 0.5, speed = range(0.75), rolls = true },
		},
	},
	Bombers = {
		range = 1900,
		gap = 0,
		layers = {
			{ assets = PLANE, volume = 0.9, speed = range(0.62) },
			{ assets = JET, volume = 0.7, speed = range(0.6) },
		},
	},
	-- A great hull under way, a long way off.
	Submarine = {
		range = 1700,
		gap = 0,
		layers = {
			{ assets = DIESEL, volume = 0.8, speed = range(0.42) },
			{ assets = GUSH, volume = 0.35, speed = range(0.5) },
		},
	},
	Sonar = {
		range = 2600,
		gap = 0.6,
		layers = {
			{ assets = DING, volume = 0.9, speed = range(0.62), length = 1.6 },
			{ assets = DING, volume = 0.4, speed = range(0.62), length = 1.6, delay = 0.34 },
		},
	},
	-- A city's own aircraft (AirWing), and what stands in for them under water and in space.
	Jets = {
		range = 1100,
		gap = 0,
		layers = {
			{ assets = JET, volume = 0.75, speed = range(1.05) },
			{ assets = PLANE, volume = 0.35, speed = range(1.3) },
		},
	},
	JetSub = {
		range = 900,
		gap = 0,
		layers = {
			{ assets = DIESEL, volume = 0.45, speed = range(1.7) },
			{ assets = GUSH, volume = 0.4, speed = range(0.9) },
		},
	},
	JetStar = {
		range = 900,
		gap = 0,
		layers = {
			{ assets = JET, volume = 0.45, speed = range(0.7) },
			{ assets = DIESEL, volume = 0.2, speed = range(2.2) },
		},
	},
	-- And a greater one, in orbit.
	Warship = {
		range = 2600,
		gap = 0,
		layers = {
			{ assets = JET, volume = 0.8, speed = range(0.34) },
			{ assets = DIESEL, volume = 0.6, speed = range(0.5) },
		},
	},
	OrbitCannon = {
		range = 3000,
		gap = 0.1,
		layers = {
			{ assets = HEAVY_LASER, volume = 0.9, speed = range(0.4, 0.46), length = 2 },
			{ assets = MORTAR, volume = 1, speed = range(0.5, 0.56), length = 2.4 },
		},
	},
	BombFall = {
		range = 900,
		gap = 0.1,
		layers = {
			{ assets = FALLING, volume = 0.8, speed = range(0.55, 0.62), length = 1.9 },
		},
	},
	-- A commander sent flying: the same whistle a falling bomb has, higher.
	Flung = {
		range = 500,
		gap = 0.15,
		layers = {
			{ assets = FALLING, volume = 0.75, speed = range(1.05, 1.2), length = 1.2 },
			{ assets = SUB, volume = 0.8, speed = range(1.1, 1.2), length = 1.2 },
		},
	},
	BodyThump = {
		range = 420,
		gap = 0.08,
		layers = {
			{ assets = DENT, volume = 1, speed = range(0.6, 0.75), length = 0.6 },
			{ assets = SUB, volume = 0.5, speed = range(1.15, 1.3), length = 1 },
			{ assets = ROCK, volume = 0.45, speed = range(0.7, 0.9), length = 1 },
		},
	},
	-- A factory at work: the press, a piece set down, a torch, and the whole of it running.
	Press = {
		range = 300,
		gap = 0.2,
		layers = {
			{ assets = DENT, volume = 0.9, speed = range(0.5, 0.56), length = 1 },
			{ assets = WALL, volume = 0.5, speed = range(0.7, 0.8), length = 0.8 },
		},
	},
	WorksClank = {
		range = 220,
		gap = 0.1,
		layers = {
			{ assets = DENT, volume = 0.7, speed = range(0.85, 1), length = 0.6 },
		},
	},
	WorksReady = {
		range = 260,
		gap = 0.2,
		layers = {
			{ assets = DING, volume = 0.5, speed = range(0.8), length = 1.8 },
		},
	},
	Weld = {
		range = 150,
		gap = 0.35,
		layers = {
			{ assets = ARC, volume = 0.28, speed = range(1.3, 1.6), length = 0.5 },
		},
	},
	WorksHum = {
		range = 200,
		gap = 0,
		layers = {
			{ assets = DIESEL, volume = 0.3, speed = range(0.62) },
		},
	},
	EngineTank = {
		range = 380,
		gap = 0,
		layers = {
			{ assets = DIESEL, volume = 1, speed = range(0.78) },
			{ assets = TRACKS, volume = 0.45, speed = range(0.62), rolls = true },
		},
	},
	EngineCar = {
		range = 300,
		gap = 0,
		layers = { { assets = CART, volume = 1, speed = range(1.12) } },
	},
	-- Electric: there is nothing to burn it with on the moon.
	EngineRover = {
		range = 300,
		gap = 0,
		layers = { { assets = POD, volume = 1, speed = range(1.5) } },
	},
	-- This player gets into something, and it starts.
	Board = {
		range = 160,
		gap = 0.4,
		layers = {
			{ assets = DOOR, volume = 1, speed = range(0.92, 1), length = 0.8 },
		},
	},
	StartCar = {
		range = 220,
		gap = 0.4,
		layers = {
			{ assets = IGNITION, volume = 1, speed = range(1.05, 1.1), length = 1.5 },
		},
	},
	StartTank = {
		range = 260,
		gap = 0.4,
		layers = {
			{ assets = IGNITION, volume = 1, speed = range(0.58, 0.62), length = 2.4 },
			{ assets = DENT, volume = 0.5, speed = range(0.6), length = 0.8 },
		},
	},
	StartRotor = {
		range = 300,
		gap = 0.4,
		layers = {
			{ assets = WIND_UP, volume = 1, speed = range(0.92), length = 3.6 },
		},
	},
	-- The young on the move, and now and then one that has something to say.
	PackSteps = {
		range = 240,
		gap = 0.09,
		layers = {
			{ assets = ROCK, volume = 0.3, speed = range(1.5, 1.9), length = 0.3 },
		},
	},
	PackCall = {
		range = 460,
		gap = 1.2,
		layers = {
			{ assets = GROWL, volume = 0.6, speed = range(1.45, 1.9), length = 0.9 },
			{ assets = SNAP, volume = 0.3, speed = range(0.7, 0.9), length = 0.4, delay = 0.5 },
		},
	},
	-- A sky nest coming round: something very old draws breath.
	NestWake = {
		range = 1500,
		gap = 1,
		layers = {
			{ assets = DEEP, volume = 1.2, speed = range(0.6, 0.66), length = 4 },
			{ assets = LION, volume = 0.9, speed = range(0.6, 0.66), length = 2.4 },
			{ assets = GROAN, volume = 0.8, speed = range(0.7, 0.8), length = 2.6, delay = 0.2 },
		},
	},
	EggHatch = {
		range = 620,
		gap = 0.3,
		layers = {
			{ assets = CRUNCH, volume = 0.9, speed = range(1.25, 1.4), length = 0.9 },
			{ assets = SNAP, volume = 0.6, speed = range(0.8, 0.95), length = 0.5, delay = 0.08 },
			{ assets = LION, volume = 0.6, speed = range(1.5, 1.65), length = 1.1, delay = 0.3 },
		},
	},
	EggBreak = {
		range = 620,
		gap = 0.1,
		layers = {
			{ assets = CRUNCH, volume = 1, speed = range(0.95, 1.1), length = 1.1 },
			{ assets = GLASS, volume = 0.3, speed = range(0.6, 0.7), length = 1.2 },
			{ assets = SUB, volume = 0.7, speed = range(1, 1.1), length = 1.2 },
		},
	},
	RazorCall = {
		range = 820,
		gap = 1.6,
		layers = {
			{ assets = LION, volume = 0.7, speed = range(1.45, 1.7), length = 1.2 },
			{ assets = GROWL, volume = 0.45, speed = range(1.7, 1.9), length = 0.9, delay = 0.1 },
		},
	},
	-- What one spits at something it goes past.
	RazorSpit = {
		range = 520,
		gap = 0.05,
		layers = {
			{ assets = LASER, volume = 0.4, speed = range(1.7, 1.95), length = 0.3 },
			{ assets = SNAP, volume = 0.3, speed = range(1.3, 1.5), length = 0.2 },
		},
	},
	Wings = {
		range = 320,
		gap = 0.4,
		layers = {
			{ assets = WINGS, volume = 0.7, speed = range(0.95, 1.1), length = 2.6 },
		},
	},
	CoreDestroyed = {
		range = 6000,
		gap = 1,
		layers = {
			{ assets = BLAST, volume = 1.5, speed = range(0.6, 0.65), length = 5 },
			{ assets = DEEP, volume = 1.7, speed = range(0.56, 0.62), length = 6 },
			{
				assets = DEMOLITION,
				volume = 1.2,
				speed = range(0.76, 0.82),
				length = 13,
				delay = 0.35,
			},
			{ assets = BURST, volume = 1.1, speed = range(0.5, 0.55), length = 6, delay = 0.1 },
		},
	},
	Capture = {
		range = 500,
		gap = 0.3,
		layers = {
			{ assets = DENT, volume = 0.35, speed = range(1.2, 1.3), length = 0.4 },
			{ assets = DING, volume = 0.7, speed = range(1, 1.02), length = 1.8 },
		},
	},
	-- The sights have taken hold of something.
	LockOn = {
		range = 0,
		gap = 0.07,
		layers = {
			{ assets = TICK, volume = 0.5, speed = range(1.5, 1.6), length = 0.35 },
			{ assets = ROCK, volume = 0.18, speed = range(2.6, 2.8), length = 0.35 },
		},
	},
	WeakSpotHit = {
		range = 0,
		gap = 0.06,
		layers = {
			{ assets = TICK, volume = 0.6, speed = range(1, 1.08), length = 0.5 },
		},
	},
	WeakSpotBreak = {
		range = 1400,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1.2, speed = range(0.6, 0.7), length = 3 },
			{ assets = ROCK, volume = 1.2, speed = range(0.8, 0.95), length = 1.3 },
			{ assets = ROAR, volume = 0.9, speed = range(0.95, 1.05), length = 1.4 },
		},
	},
	-- A city's siren.
	Alarm = {
		range = 0,
		gap = 5,
		layers = {
			{ assets = SIREN, volume = 0.6, speed = range(1), length = 5 },
		},
	},
	-- The core of this player's own city has a quarter left: two quick howls and a bell.
	CoreCritical = {
		range = 0,
		gap = 4,
		layers = {
			{ assets = SIREN, volume = 0.65, speed = range(1.28), length = 1.2 },
			{ assets = HULL, volume = 0.9, speed = range(0.7), length = 2.4 },
			{ assets = SIREN, volume = 0.65, speed = range(1.28), length = 1.4, delay = 1.15 },
		},
	},
	-- Something is about to happen to this very player: short, or it would be over first.
	Danger = {
		range = 0,
		gap = 1,
		layers = {
			{ assets = SIREN, volume = 0.6, speed = range(1.6), length = 0.45 },
			{ assets = SUB, volume = 0.45, speed = range(1), length = 0.9 },
			{ assets = SIREN, volume = 0.6, speed = range(1.75), length = 0.55, delay = 0.36 },
		},
	},
	-- The kaiju has got something out of it. It is not at the door.
	BadNews = {
		range = 0,
		gap = 2.5,
		layers = {
			{ assets = GROWL, volume = 0.7, speed = range(0.6, 0.66), length = 2.2 },
			{ assets = DEEP, volume = 0.7, speed = range(0.78, 0.84), length = 2.6 },
			{ assets = SIREN, volume = 0.25, speed = range(0.8), length = 2.4, delay = 0.1 },
		},
	},
	-- Every siren there is, one after another, over a great bell.
	LastStand = {
		range = 0,
		gap = 5,
		layers = {
			{ assets = SIREN, volume = 0.55, speed = range(0.9), length = 5.5 },
			{ assets = HULL, volume = 1.1, speed = range(0.56), length = 3.4 },
			{ assets = SIREN, volume = 0.45, speed = range(1.18), length = 4.4, delay = 0.9 },
			{ assets = DEEP, volume = 1, speed = range(0.6), length = 4.5 },
		},
	},
	-- Two strokes of that bell.
	LastMinute = {
		range = 0,
		gap = 5,
		layers = {
			{ assets = HULL, volume = 1, speed = range(0.62), length = 2.4 },
			{ assets = HULL, volume = 1.1, speed = range(0.62), length = 3, delay = 0.8 },
			{ assets = DING, volume = 0.5, speed = range(0.42), length = 2.4 },
			{ assets = DING, volume = 0.6, speed = range(0.42), length = 3, delay = 0.8 },
		},
	},
	-- Each of the last ten seconds.
	ClockTick = {
		range = 0,
		gap = 0.5,
		layers = {
			{ assets = TICK, volume = 0.9, speed = range(0.95), length = 0.4 },
			{ assets = SUB, volume = 0.5, speed = range(1.15), length = 0.5 },
		},
	},
	-- A mine that has been trodden on, in the half second that is left.
	MineBeep = {
		range = 600,
		gap = 0.1,
		layers = {
			{ assets = TICK, volume = 1.1, speed = range(2.1, 2.15), length = 0.12 },
		},
	},
	-- Somebody leans on the horn of whatever they are about to drive into the kaiju.
	Horn = {
		range = 900,
		gap = 0.6,
		layers = {
			{ assets = DIESEL, volume = 1.1, speed = range(2.5, 2.6), length = 0.7 },
			{ assets = SIREN, volume = 0.8, speed = range(1.9, 2), length = 0.7 },
		},
	},
	Click = {
		range = 0,
		gap = 0.03,
		layers = { { assets = ROCK, volume = 0.22, speed = range(3.4, 3.6), length = 0.35 } },
	},
}

-- What gives way when there is no room for everything (SoundRules.Voice). Whatever is not
-- here is 2: the rest of the fight.
local RANKS: { [string]: number } = {}
for rank, names in
	{
		{
			"Crunch",
			"Bump",
			"Splash",
			"Wings",
			"Weld",
			"Press",
			"WorksClank",
			"WorksReady",
			"WorksHum",
			"SmallCollapse",
			"WhaleSong",
			"ReefBubbles",
			"WreckGroan",
			"Bullet",
			"FlakBurst",
			"Submarine",
			"Warship",
			"PackSteps",
			"PackCall",
			"RazorCall",
			"RazorSpit",
		},
		{},
		{
			"Footstep",
			"Land",
			"KaijuHurt",
			"HealStart",
			"Reward",
			"SmashSwing",
			"SmashHit",
			"SmashMiss",
			"TimberCreak",
			"QuakeWindup",
			"Charge",
			"BeamStart",
			"BeamCharge",
			"Beam",
			"Thunder",
			"Pulse",
			"Heave",
			"Hurl",
			"BoulderHit",
			"StarsCall",
			"StarHit",
			"WhirlpoolStart",
			"WhirlpoolBurst",
			"LiftUp",
			"LiftDrop",
			"Flung",
			"BodyThump",
			"Blaster",
			"Longshot",
			"Railgun",
			"Trident",
			"RayGun",
			"WeakSpotHit",
			"LockOn",
			"Click",
			"Hurt",
			"MineBeep",
			"MineBlast",
			"Horn",
			"Heartbeat",
			"Capture",
			"Upgrade",
			"GunBuilt",
			"GunWreck",
			"UnitReady",
			"Bombers",
			"Board",
			"StartCar",
			"StartTank",
			"StartRotor",
			"Rotor",
			"Drone",
			"Screw",
			"Thrusters",
			"EngineTank",
			"EngineCar",
			"EngineRover",
			"Jetpack",
		},
		{
			"SmashFinish",
			"Slam",
			"Quake",
			"Roar",
			"RoarTecton",
			"RoarMaelgrim",
			"RoarPerigon",
			"TimberLand",
			"WeakSpotBreak",
			"RamHit",
			"KaijuDown",
			"HeartBurst",
			"CoreHit",
			"CoreDestroyed",
			"Evolve",
			"Treasure",
			"DomeBreak",
			"NestWake",
			"ShieldDown",
			"Alarm",
			"Danger",
			"BadNews",
			"CoreCritical",
			"LastStand",
			"LastMinute",
			"ClockTick",
		},
	} :: { { string } }
do
	for _, name in names do
		RANKS[name] = rank
	end
end

-- How many of the same there may be at once, where it is not MOST_OF_ONE.
local MOST_OF_ONE = 3
local MOST: { [string]: number } = {
	SmallCollapse = 2,
	Bump = 2,
	Bullet = 4,
	WhaleSong = 1,
	RazorCall = 2,
	RazorSpit = 4,
	WreckGroan = 1,
	Blaster = 5,
	RayGun = 5,
	Minigun = 4,
	MinigunHeavy = 4,
	Cannon = 4,
	Rocket = 4,
	Explosion = 4,
	StarShot = 6,
	StarHit = 5,
	Click = 5,
	LockOn = 5,
	WeakSpotHit = 5,
}

-- These are the kaiju's own, and get lower and louder as it grows.
local GROWS: { [string]: boolean } = {
	Footstep = true,
	Splash = true,
	Roar = true,
	RoarTecton = true,
	RoarMaelgrim = true,
	RoarPerigon = true,
	SmashHit = true,
	SmashMiss = true,
	SmashFinish = true,
	SmashSwing = true,
	Slam = true,
	Land = true,
	KaijuHurt = true,
	KaijuDown = true,
	Quake = true,
	QuakeWindup = true,
	Charge = true,
	CoreHit = true,
}

-- What can be heard in the first minute, and so is fetched first.
local FIRST = {
	"Click",
	"Capture",
	"Footstep",
	"Splash",
	"Roar",
	"RoarTecton",
	"RoarMaelgrim",
	"RoarPerigon",
	"SmashSwing",
	"SmashHit",
	"SmashMiss",
	"SmashFinish",
	"Land",
	"SmallCollapse",
	"Crunch",
	"Bump",
	"Alarm",
	"EngineCar",
	"EngineTank",
	"Rotor",
	"Blaster",
	"Cannon",
}
-- The rest follows a few at a time, once that has had time to arrive.
local REST_AFTER = 12
local REST_EVERY = 0.4

local AUDIBLE_FLOOR = 0.02

-- What brings each of them to the loudness it should have (SoundLevels).
local TRIM: { [string]: number } = {}
for name in DEFINITIONS do
	local level = SoundLevels.Of[name]
	TRIM[name] = SoundRules.VolumeFor(level.measured, level.wanted)
end

local voices = {} :: { Voice }
local loopVoices = 0
local lastPlayed = {} :: { [string]: number }
local playing = {} :: { [string]: { SoundRules.Same } }
local random = Random.new()
local flat: AudioFader? = nil
local hushedUntil = 0
-- Until when small things make way for a big one, and how far they have done so.
local roomUntil, roomMade = 0, 0
local looping = {} :: { [Voice]: boolean }
local lastClip = {} :: { [Layer]: number }
local onMoment: ((cue: SoundRules.Cue) -> ())? = nil

local function curve(reach: number): { [number]: number }
	local points = {}
	for _, point in SoundRules.Tail do
		points[reach * point.at] = point.loud
	end
	return points
end

local function wire(source: Instance, target: Instance, parent: Instance): Wire
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = parent
	return link
end

local function createVoice(): Voice
	local attachment = Instance.new("Attachment")
	attachment.Name = "SfxVoice"
	attachment.Parent = workspace.Terrain
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = attachment
	local player = Instance.new("AudioPlayer")
	player.Parent = attachment
	local voice: Voice = {
		attachment = attachment,
		player = player,
		emitter = emitter,
		link = wire(player, emitter, player),
		gain = 1,
		volume = 0,
		token = 0,
		freeAt = 0,
		rank = 0,
		loud = 0,
	}
	-- Most are over before their time is up.
	player.Ended:Connect(function()
		if not player.IsPlaying then
			voice.freeAt = 0
		end
	end)
	return voice
end

-- One that is free, one more, or that of something that matters less. Nothing at all when
-- there is no room and everything else matters more.
local function takeVoice(now: number, rank: number, loud: number): Voice?
	local picked = SoundRules.Pick(voices :: any, SoundRules.Room(loopVoices), rank, loud, now)
	if not picked then
		return nil
	end
	local voice = voices[picked]
	if not voice then
		voice = createVoice()
		table.insert(voices, voice)
	end
	voice.rank = rank
	voice.loud = loud
	return voice
end

local function setVolume(voice: Voice, volume: number)
	voice.volume = volume
	voice.player.Volume = math.clamp(volume * voice.gain, 0, SoundRules.Loudest)
		* SoundRules.Under(voice.rank, roomMade)
end

local function makeWay(way: number)
	roomMade = way
	for _, voice in voices do
		setVolume(voice, voice.volume)
	end
	for voice in looping do
		setVolume(voice, voice.volume)
	end
end

-- Everything small goes down at once, under the blow itself, and comes back bit by bit.
local function makeRoom(seconds: number)
	local now = os.clock()
	local isMade = now < roomUntil
	roomUntil = math.max(roomUntil, now + seconds)
	if isMade then
		return
	end
	makeWay(1)
	task.spawn(function()
		while os.clock() < roomUntil do
			task.wait(roomUntil - os.clock())
		end
		for step = 3, 0, -1 do
			-- Another one may have come in between.
			if os.clock() < roomUntil then
				return
			end
			makeWay(step / 4)
			task.wait(0.07)
		end
	end)
end

-- Without a place it is heard the same wherever the camera goes, and through anything.
local function start(
	voice: Voice,
	layer: Layer,
	reach: number,
	position: Vector3?,
	volume: number,
	pitch: number
)
	voice.token += 1
	local player = voice.player
	player:Stop()
	if position then
		voice.attachment.WorldPosition = position
		voice.emitter:SetDistanceAttenuation(curve(reach))
		voice.link.TargetInstance = voice.emitter
	else
		voice.link.TargetInstance = flat
	end
	local which = SoundRules.NextClip(#layer.assets, lastClip[layer], random:NextNumber(0, 1))
	lastClip[layer] = which
	local chosen = layer.assets[which]
	local from = 0
	voice.gain = 1
	if type(chosen) == "table" then
		player.Asset = chosen.asset
		from = chosen.from
		voice.gain = chosen.gain
		if player.Looping and chosen.round then
			player.LoopRegion = chosen.round
			-- Three helicopters that start together would beat as one, and be as loud as one
			-- that is much too near.
			from = random:NextNumber(chosen.round.Min, chosen.round.Max)
		end
	else
		player.Asset = chosen
	end
	player.PlaybackSpeed = random:NextNumber(layer.speed.Min, layer.speed.Max) * pitch
	setVolume(voice, volume)
	player.TimePosition = from
	player:Play()
end

-- `size` is that of whatever makes the sound, where 1 is a kaiju that has just woken. What
-- the kaiju does itself is played by its own size anyway.
-- `tuned` is for a voice that is not what it was recorded as: below 1 is deeper.
function Sfx.Play(
	name: string,
	position: Vector3?,
	intensity: number?,
	size: number?,
	tuned: number?
)
	local definition = DEFINITIONS[name]
	local camera = workspace.CurrentCamera
	if not definition or not camera then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or -math.huge) < definition.gap then
		return
	end
	local where = if definition.range > 0 then position else nil
	local distance = if where then (where - camera.CFrame.Position).Magnitude else 0
	if where and distance > definition.range * (1 - AUDIBLE_FLOOR) then
		return
	end
	local strength = intensity or 1
	local near = if where then SoundRules.LoudAt(distance / definition.range) else 1
	local others = playing[name] or {}
	playing[name] = others
	if not SoundRules.MayStart(others, MOST[name] or MOST_OF_ONE, strength * near, now) then
		return
	end
	lastPlayed[name] = now
	local rank = RANKS[name] or 2
	local big = SoundRules.Big[name]
	if big and strength * near >= SoundRules.BigFrom then
		hushedUntil = math.max(hushedUntil, now + big.hush)
		makeRoom(big.room)
	end
	local weight, louder = size or 1, 1
	if GROWS[name] then
		local scale = KaijuForm.Of(KaijuLocator.Character()).scale
		weight *= SoundRules.SizeOf(scale, KaijuForm.Stature)
		louder = SoundRules.KaijuLouder
	end
	louder *= TRIM[name]
	louder *= SoundRules.Vary(rank, where ~= nil, random:NextNumber(0, 1))
	local pitch = SoundRules.PitchOf(weight) * (tuned or 1)
	local room = SoundRules.Room(loopVoices)
	local layers =
		SoundRules.LayersFor(#definition.layers, SoundRules.Busy(voices :: any, now), room, rank)
	local over = now
	for index = 1, layers do
		local layer = definition.layers[index]
		local length = layer.length or 5
		over = math.max(over, now + (layer.delay or 0) + length * SoundRules.CountsFor)
		local function fire()
			local clock = os.clock()
			local volume = layer.volume * strength * math.max(weight, 0.5) * louder
			local voice = takeVoice(clock, rank, volume * near)
			if not voice then
				return
			end
			voice.freeAt = clock + length
			start(voice, layer, definition.range, where, volume, pitch)
			local token = voice.token
			task.delay(length - 0.25, function()
				-- A short fade hides the cut on clipped layers.
				for step = 1, 5 do
					if voice.token ~= token then
						return
					end
					setVolume(voice, volume * (1 - step / 5))
					task.wait(0.05)
				end
				if voice.token == token then
					voice.player:Stop()
				end
			end)
		end
		if layer.delay then
			task.delay(layer.delay, fire)
		else
			fire()
		end
	end
	table.insert(others, { over = over, loud = strength * near })
end

local LoopHandle = {}
LoopHandle.__index = LoopHandle

function LoopHandle.MoveTo(self: LoopHandle, position: Vector3)
	for _, voice in self.layers do
		voice.attachment.WorldPosition = position
	end
end

function LoopHandle.SetVolume(self: LoopHandle, scale: number)
	self.scale = scale
	for index, voice in self.layers do
		local share = if self.rolls[index] then self.rolling else 1
		setVolume(voice, self.volumes[index] * scale * share)
	end
end

-- How fast whatever it belongs to is going, from 0 to 1. Goes for the next SetVolume.
function LoopHandle.SetRolling(self: LoopHandle, share: number)
	self.rolling = share
end

-- What it gives way to while something big goes on (RANKS).
function LoopHandle.SetRank(self: LoopHandle, rank: number)
	for _, voice in self.layers do
		voice.rank = rank
	end
end

-- Higher for an engine working harder. 1 is how it was recorded for this game.
function LoopHandle.SetPitch(self: LoopHandle, pitch: number)
	for index, voice in self.layers do
		voice.player.PlaybackSpeed = self.speeds[index] * pitch
	end
end

function LoopHandle.Stop(self: LoopHandle)
	if self.stopped then
		return
	end
	self.stopped = true
	task.spawn(function()
		local from = self.scale
		for step = 1, if from > 0 then 6 else 0 do
			self:SetVolume(from * (1 - step / 6))
			task.wait(0.04)
		end
		for _, voice in self.layers do
			looping[voice] = nil
			voice.attachment:Destroy()
		end
		loopVoices -= #self.layers
	end)
end

export type LoopHandle = typeof(setmetatable({} :: Loop, LoopHandle))

-- A continuous sound with its own voices. The caller owns it and must Stop it. Nothing when
-- there are too many of them already. `ranked` is for one that matters less than its kind.
function Sfx.Loop(name: string, position: Vector3, ranked: number?): LoopHandle?
	local definition = DEFINITIONS[name]
	local rank = ranked or RANKS[name] or 2
	if not definition or not SoundRules.MayLoop(loopVoices, #definition.layers, rank) then
		return nil
	end
	loopVoices += #definition.layers
	local loop: Loop = {
		layers = {},
		volumes = {},
		speeds = {},
		rolls = {},
		scale = 1,
		rolling = 1,
		stopped = false,
	}
	for _, layer in definition.layers do
		local voice = createVoice()
		voice.player.Looping = true
		voice.rank = rank
		looping[voice] = true
		local volume = layer.volume * TRIM[name]
		start(voice, layer, definition.range, position, volume, 1)
		table.insert(loop.layers, voice)
		table.insert(loop.volumes, volume)
		table.insert(loop.rolls, layer.rolls == true)
		table.insert(loop.speeds, voice.player.PlaybackSpeed)
	end
	return setmetatable(loop, LoopHandle)
end

-- Each kaiju has a voice of its own.
function Sfx.Roar(kaijuId: string, position: Vector3, intensity: number?, tuned: number?)
	Sfx.Play(
		if kaijuId == "tecton"
			then "RoarTecton"
			elseif kaijuId == "maelgrim" then "RoarMaelgrim"
			elseif kaijuId == "perigon" then "RoarPerigon"
			else "Roar",
		position,
		intensity,
		nil,
		tuned
	)
end

-- Fetches recordings early so the first stomp is not silent: what the first minute needs at
-- once, then the rest bit by bit with `later`, so that the game itself does not wait for it.
function Sfx.Preload(later: { string })
	local seen = {} :: { [string]: boolean }
	local holder = Instance.new("Folder")
	holder.Name = "SfxPreload"
	holder.Parent = SoundService
	local function fetch(asset: string)
		seen[asset] = true
		local player = Instance.new("AudioPlayer")
		player.Asset = asset
		player.Parent = holder
	end
	local function each(definition: Definition, visit: (asset: string) -> ())
		for _, layer in definition.layers do
			for _, source in layer.assets do
				local asset = if type(source) == "table" then source.asset else source
				if not seen[asset] then
					visit(asset)
				end
			end
		end
	end
	for _, name in FIRST do
		each(DEFINITIONS[name], fetch)
	end
	task.delay(REST_AFTER, function()
		local waiting = table.clone(later)
		for _, definition in DEFINITIONS do
			each(definition, function(asset)
				table.insert(waiting, asset)
			end)
		end
		for _, asset in waiting do
			if not seen[asset] then
				fetch(asset)
				task.wait(REST_EVERY)
			end
		end
	end)
end

-- Where sounds without a place go: straight to the output, past the listener.
function Sfx.SetMaster(fader: AudioFader?)
	flat = fader
end

-- Something for AudioController to play from the start to the end, silent until it is
-- turned up. Music and places go on and on.
function Sfx.Bed(asset: string, bus: AudioFader, speed: number?, once: boolean?): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Looping = not once
	player.PlaybackSpeed = speed or 1
	player.Volume = 0
	player.Parent = bus
	wire(player, bus, player)
	return player
end

-- Until when music and places are kept down for an alarm or a big moment (os.clock).
function Sfx.HushedUntil(): number
	return hushedUntil
end

-- A moment that is worth a few seconds of music. AudioController decides whether it is
-- heard.
function Sfx.Moment(cue: SoundRules.Cue)
	if onMoment then
		onMoment(cue)
	end
end

function Sfx.SetMoments(handler: ((cue: SoundRules.Cue) -> ())?)
	onMoment = handler
end

-- How many recordings this is playing. For looking at in Studio.
function Sfx.Count(): number
	return SoundRules.Busy(voices :: any, os.clock()) + loopVoices
end

-- What there is, for the tests and for listening in Studio.
Sfx.Definitions = DEFINITIONS
Sfx.Ranks = RANKS
Sfx.Grows = GROWS
Sfx.Most = MOST

return table.freeze(Sfx)
