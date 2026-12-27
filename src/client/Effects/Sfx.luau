--!strict

-- Pooled 3D sound effects on the Roblox Audio API. Every recording comes from
-- Roblox's licensed Creator Store partners or ships with the client; see
-- assets/ASSET_REGISTER.md. Huge things are ordinary recordings slowed right
-- down and layered, which is what gives the kaiju its weight.
local SoundService = game:GetService("SoundService")

local Sfx = {}

-- `from` skips the quiet before the sound, so it lands on the frame it belongs to.
-- `gain` brings recordings made at different levels to about the same loudness.
type Clip = { asset: string, from: number, gain: number }
type Layer = {
	assets: { string | Clip },
	volume: number,
	speed: NumberRange,
	length: number?,
	delay: number?,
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
	gain: number,
	token: number,
	freeAt: number,
}
type Loop = {
	layers: { Voice },
	volumes: { number },
	speeds: { number },
	scale: number,
	stopped: boolean,
}

local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local ROCK = { "rbxassetid://9118617342", "rbxassetid://9118617328", "rbxassetid://9118617344" }
local ZAP = { "rbxassetid://9116272374", "rbxassetid://9116277954", "rbxassetid://9116277062" }
local ROAR = { "rbxassetid://9113980319", "rbxassetid://9113980512" }
local RUBBLE = "rbxassetid://9114221752"
local SAND = "rbxassetid://9118770617"
local function clip(id: number, from: number, gain: number): Clip
	return { asset = `rbxassetid://{id}`, from = from, gain = gain }
end

local STOMP = { clip(9125404769, 0, 1.8), clip(9125404774, 0, 1.7) }
local THUNDER = { clip(9120021794, 0.2, 2), clip(9120021237, 6.4, 1.5) }
local LASER = { clip(9118792593, 0.19, 2), clip(9118793089, 0.2, 2), clip(9118792577, 0.2, 2.2) }
local HEAVY_LASER = { clip(9118795907, 0.14, 2), clip(9118795909, 0.15, 2.4) }
local MORTAR = { clip(9114361755, 0.03, 2.6), clip(9114363398, 0.02, 2.6) }
local GUNSHOT = { clip(9113176384, 0, 0.8), clip(9113176480, 0, 0.8), clip(9113176321, 0, 0.8) }
local MISSILE = { clip(9126009951, 0.12, 2.6), clip(9126010171, 0.24, 2.6) }
local BLAST = { clip(9117876706, 0.12, 1.4), clip(9117876319, 0.36, 1.2) }
local WALL = { clip(9120479801, 0, 0.7), clip(9120479831, 0.4, 0.9) }
local CRASH = { clip(9116546593, 0.2, 1.5), clip(9116546968, 0.2, 1.2) }
local DENT = { clip(9120387061, 0.6, 0.8) }
local JET = { clip(9119414082, 0.9, 3) }
local PLANE = { clip(9112812185, 0.2, 2) }
local FALLING = { clip(9125693640, 0.95, 3) }
local SIREN = { clip(9113073742, 2.4, 2.2) }
local GROWL = { clip(9113980507, 0.55, 1.6), clip(9113980507, 5.1, 1.6) }
local LION = { clip(9116302323, 0.05, 1.5), clip(9116302511, 0.1, 1.2) }
local SNAP =
	{ clip(9125466463, 0.02, 0.9), clip(9125466992, 0.02, 0.9), clip(9125467223, 0.04, 0.9) }
local DING = { clip(9126073318, 0.1, 3) }
local TICK = { clip(9126073001, 0.12, 3), clip(9126073026, 0.12, 3) }
local COMET = { clip(9125445726, 0.7, 1.3) }
local ARC = { clip(9114524356, 0.2, 1.1) }
local DIESEL = { clip(9114776377, 2, 2.4) }
local WINGS = { clip(9125738421, 0.8, 3) }
local GLASS = { clip(9114590265, 0, 1.4), clip(9113966327, 0, 1.2) }
local WHALE = { clip(9126210261, 0, 1.6), clip(9126210253, 0, 1.6), clip(9126210358, 0, 1.6) }
local SEA_WAVE = { clip(9120610532, 0, 1.4) }
local TORRENT = { clip(9120559990, 1, 1.3) }
local GUSH = { clip(9120549564, 1, 1.4) }
local BUBBLE = { clip(9113604121, 0, 2), clip(9113604075, 0, 2) }
local PULSE = "rbxassetid://9119845261"
local ROTOR = "rbxassetid://9117114723"

local function range(low: number, high: number?): NumberRange
	return NumberRange.new(low, high or low)
end

local DEFINITIONS: { [string]: Definition } = {
	Footstep = {
		range = 900,
		gap = 0.16,
		layers = {
			{ assets = STOMP, volume = 1.1, speed = range(0.8, 0.95), length = 1.8 },
			{ assets = ROCK, volume = 0.6, speed = range(0.34, 0.42) },
		},
	},
	Splash = {
		range = 500,
		gap = 0.2,
		layers = { { assets = { SPLASH }, volume = 0.9, speed = range(0.5, 0.62) } },
	},
	Roar = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = ROAR, volume = 1.5, speed = range(0.62, 0.72) },
			{ assets = ROAR, volume = 0.9, speed = range(0.4, 0.46) },
		},
	},
	-- Tecton is lower and shorter of breath than Brontide.
	RoarTecton = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = LION, volume = 1.5, speed = range(0.42, 0.48), length = 4 },
			{ assets = ROAR, volume = 0.7, speed = range(0.34, 0.38) },
			{ assets = STOMP, volume = 0.6, speed = range(0.5), length = 3 },
		},
	},
	-- Maelgrim sings before it roars.
	RoarMaelgrim = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = WHALE, volume = 1.4, speed = range(0.62, 0.7), length = 4.5 },
			{ assets = ROAR, volume = 1, speed = range(0.5, 0.55), delay = 0.35 },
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
			{ assets = { PULSE }, volume = 0.7, speed = range(0.4, 0.46), delay = 0.2 },
			{ assets = GROWL, volume = 0.6, speed = range(0.5, 0.55), delay = 0.4 },
		},
	},
	-- Gravity turned off, and turned back on.
	LiftUp = {
		range = 1500,
		gap = 0.4,
		layers = {
			{ assets = { PULSE }, volume = 1.2, speed = range(0.5, 0.55) },
			{ assets = WHALE, volume = 0.8, speed = range(0.7), length = 3 },
			{ assets = { RUBBLE }, volume = 0.5, speed = range(0.6), length = 2.2 },
		},
	},
	LiftDrop = {
		range = 1900,
		gap = 0.4,
		layers = {
			{ assets = BLAST, volume = 1.2, speed = range(0.7, 0.8), length = 3 },
			{ assets = STOMP, volume = 1.2, speed = range(0.5), length = 3 },
			{ assets = WALL, volume = 0.9, speed = range(0.7, 0.8) },
		},
	},
	WhaleSong = {
		range = 1700,
		gap = 10,
		layers = { { assets = WHALE, volume = 0.7, speed = range(0.8, 0.95), length = 9 } },
	},
	-- The glass over a city coming down.
	DomeBreak = {
		range = 2200,
		gap = 0.3,
		layers = {
			{ assets = GLASS, volume = 1.5, speed = range(0.62, 0.72) },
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
			{ assets = { BOOM }, volume = 1.3, speed = range(0.24, 0.28), length = 2.6 },
			{ assets = ROCK, volume = 1.2, speed = range(0.28, 0.34) },
			{ assets = { RUBBLE }, volume = 1, speed = range(0.5, 0.6), length = 3, delay = 0.15 },
		},
	},
	SmashHit = {
		range = 800,
		gap = 0.1,
		layers = {
			{ assets = WALL, volume = 1, speed = range(0.8, 0.95), length = 2.2 },
			{ assets = ROCK, volume = 0.9, speed = range(0.45, 0.6) },
			{ assets = { BOOM }, volume = 0.5, speed = range(0.6, 0.7), length = 0.9 },
		},
	},
	SmashMiss = {
		range = 500,
		gap = 0.1,
		layers = { { assets = ROCK, volume = 0.7, speed = range(0.36, 0.42) } },
	},
	Collapse = {
		range = 1600,
		gap = 0.12,
		layers = {
			{ assets = WALL, volume = 1.1, speed = range(0.55, 0.65), length = 4.2 },
			{ assets = { BOOM }, volume = 0.9, speed = range(0.36, 0.46) },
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
			{ assets = { BOOM }, volume = 1.3, speed = range(0.28, 0.33), length = 2.4 },
			{ assets = ROCK, volume = 1.2, speed = range(0.36, 0.42) },
			{ assets = WALL, volume = 1.1, speed = range(0.5, 0.58), length = 3 },
			{ assets = { RUBBLE }, volume = 1.1, speed = range(0.5, 0.6), length = 4, delay = 0.1 },
		},
	},
	SmallCollapse = {
		range = 700,
		gap = 0.12,
		layers = {
			{ assets = WALL, volume = 0.9, speed = range(0.95, 1.1), length = 2.6 },
			{ assets = { SAND }, volume = 0.7, speed = range(0.8, 1) },
		},
	},
	Crunch = {
		range = 380,
		gap = 0.12,
		layers = {
			{ assets = CRASH, volume = 0.7, speed = range(0.95, 1.15), length = 1.5 },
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
			{ assets = ZAP, volume = 1.2, speed = range(0.5, 0.58) },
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
			{ assets = ZAP, volume = 0.9, speed = range(0.62, 0.72) },
			{ assets = { BOOM }, volume = 0.8, speed = range(0.5, 0.56), length = 2 },
		},
	},
	Heave = {
		range = 900,
		gap = 0.4,
		layers = {
			{ assets = ROCK, volume = 1.2, speed = range(0.42, 0.5) },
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
			{ assets = { PULSE }, volume = 0.9, speed = range(0.8, 0.88) },
			{ assets = DING, volume = 0.5, speed = range(0.5), length = 1.8, delay = 0.25 },
		},
	},
	StarShot = {
		range = 900,
		gap = 0.08,
		layers = {
			{ assets = COMET, volume = 0.6, speed = range(1.45, 1.75), length = 1 },
			{ assets = { PULSE }, volume = 0.45, speed = range(1.7, 2) },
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
			{ assets = { PULSE }, volume = 0.7, speed = range(0.75), length = 1.6 },
			{ assets = GLASS, volume = 0.5, speed = range(0.6, 0.7), delay = 0.1 },
		},
	},
	-- Skybreaker's bolt: thunder without the long roll.
	Pulse = {
		range = 1100,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1, speed = range(0.85, 1) },
			{ assets = THUNDER, volume = 0.9, speed = range(1.2, 1.3), length = 1.6 },
		},
	},
	Evolve = {
		range = 2200,
		gap = 0.5,
		layers = {
			{ assets = { PULSE }, volume = 1, speed = range(1.3), length = 1.4 },
			{ assets = { BOOM }, volume = 1, speed = range(0.34, 0.38), length = 2.2 },
			{ assets = ZAP, volume = 0.8, speed = range(0.5, 0.55), delay = 0.15 },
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
	BoulderHit = {
		range = 1500,
		gap = 0.2,
		layers = {
			{ assets = { BOOM }, volume = 1, speed = range(0.42, 0.5), length = 1.8 },
			{ assets = ROCK, volume = 1.1, speed = range(0.4, 0.5) },
			{ assets = { SAND }, volume = 1, speed = range(0.6, 0.7), delay = 0.15 },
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
			{ assets = LASER, volume = 0.42, speed = range(1.1, 1.25), length = 0.6 },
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
			{ assets = { PULSE }, volume = 0.8, speed = range(0.7, 0.78) },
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
			{ assets = { PULSE }, volume = 0.5, speed = range(2.1, 2.5) },
			{ assets = LASER, volume = 0.3, speed = range(1.7, 1.9), length = 0.4 },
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
	HatchlingCry = {
		range = 420,
		gap = 0.25,
		layers = {
			{ assets = GROWL, volume = 0.55, speed = range(1.35, 1.6), length = 0.8 },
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
			{ assets = GUNSHOT, volume = 0.3, speed = range(1.1, 1.2), length = 0.3 },
			{ assets = GUNSHOT, volume = 0.3, speed = range(1.1, 1.2), length = 0.3, delay = 0.08 },
			{ assets = GUNSHOT, volume = 0.3, speed = range(1.1, 1.2), length = 0.3, delay = 0.16 },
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
			{ assets = MORTAR, volume = 1.3, speed = range(0.72, 0.8), length = 2.2 },
			{ assets = { BOOM }, volume = 0.7, speed = range(0.7, 0.8), length = 1.6 },
		},
	},
	AutoCannon = {
		range = 1700,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 1.1, speed = range(1.2, 1.3), length = 0.9 },
			{ assets = { BOOM }, volume = 0.45, speed = range(1.2, 1.3), length = 0.7 },
		},
	},
	Cannon = {
		range = 1100,
		gap = 0.1,
		layers = {
			{ assets = MORTAR, volume = 1, speed = range(0.95, 1.1), length = 1.6 },
			{ assets = { BOOM }, volume = 0.35, speed = range(1.05, 1.25), length = 1 },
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
			{ assets = BLAST, volume = 1.3, speed = range(0.85, 1), length = 2.8 },
			{ assets = { BOOM }, volume = 0.8, speed = range(0.5, 0.62), length = 2 },
		},
	},
	Explosion = {
		range = 1200,
		gap = 0.09,
		layers = { { assets = { BOOM }, volume = 0.85, speed = range(0.72, 0.95) } },
	},
	Rotor = {
		range = 420,
		gap = 0,
		layers = { { assets = { ROTOR }, volume = 0.4, speed = range(1.15) } },
	},
	-- What a moon flyer hums with, carried through its own seat.
	Thrusters = {
		range = 340,
		gap = 0,
		layers = {
			{ assets = JET, volume = 0.24, speed = range(0.55) },
			{ assets = DIESEL, volume = 0.16, speed = range(1.9) },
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
			{ assets = MORTAR, volume = 1.2, speed = range(0.5, 0.56), length = 2.4 },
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
			{ assets = FALLING, volume = 0.5, speed = range(1.05, 1.2), length = 1.2 },
		},
	},
	BodyThump = {
		range = 420,
		gap = 0.08,
		layers = {
			{ assets = DENT, volume = 0.6, speed = range(0.6, 0.75), length = 0.6 },
			{ assets = ROCK, volume = 0.45, speed = range(0.7, 0.9) },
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
			{ assets = DING, volume = 0.5, speed = range(0.8) },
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
	Engine = {
		range = 260,
		gap = 0,
		layers = {
			{ assets = DIESEL, volume = 0.55, speed = range(1) },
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
			{ assets = { BOOM }, volume = 1.2, speed = range(0.28) },
			{ assets = { RUBBLE }, volume = 1, speed = range(0.45), length = 6 },
		},
	},
	Capture = {
		range = 500,
		gap = 0.3,
		layers = {
			{ assets = DENT, volume = 0.35, speed = range(1.2, 1.3), length = 0.4 },
			{ assets = DING, volume = 0.9, speed = range(1, 1.02), length = 1.8 },
		},
	},
	-- The sights have taken hold of something.
	LockOn = {
		range = 0,
		gap = 0.07,
		layers = {
			{ assets = TICK, volume = 0.5, speed = range(1.5, 1.6), length = 0.35 },
			{ assets = ROCK, volume = 0.18, speed = range(2.6, 2.8) },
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
			{ assets = ZAP, volume = 1.2, speed = range(0.6, 0.7) },
			{ assets = ROCK, volume = 1.2, speed = range(0.8, 0.95) },
			{ assets = ROAR, volume = 0.9, speed = range(0.95, 1.05), length = 1.4 },
		},
	},
	-- A city's siren.
	Alarm = {
		range = 0,
		gap = 5,
		layers = {
			{ assets = SIREN, volume = 0.5, speed = range(1), length = 5 },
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
		layers = { { assets = ROCK, volume = 0.22, speed = range(3.4, 3.6) } },
	},
}

local MAXIMUM_VOICES = 26
local AUDIBLE_FLOOR = 0.02

local voices = {} :: { Voice }
local lastPlayed = {} :: { [string]: number }
local random = Random.new()
local flat: AudioFader? = nil

-- Loud up close, then a long tail, so distant fights still rumble.
local function curve(reach: number): { [number]: number }
	return {
		[0] = 1,
		[reach * 0.08] = 0.82,
		[reach * 0.3] = 0.4,
		[reach * 0.6] = 0.13,
		[reach] = 0,
	}
end

local function wire(source: Instance, target: Instance, parent: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = parent
end

local function createVoice(): Voice
	local attachment = Instance.new("Attachment")
	attachment.Name = "SfxVoice"
	attachment.Parent = workspace.Terrain
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = attachment
	local player = Instance.new("AudioPlayer")
	player.Parent = attachment
	wire(player, emitter, player)
	return {
		attachment = attachment,
		player = player,
		emitter = emitter,
		gain = 1,
		token = 0,
		freeAt = 0,
	}
end

local function takeVoice(now: number): Voice?
	local oldest: Voice? = nil
	for _, voice in voices do
		if voice.freeAt <= now then
			return voice
		end
		if voice.freeAt < math.huge and (not oldest or voice.freeAt < oldest.freeAt) then
			oldest = voice
		end
	end
	if #voices < MAXIMUM_VOICES then
		local voice = createVoice()
		table.insert(voices, voice)
		return voice
	end
	return oldest
end

local LOUDEST = 3

local function setVolume(voice: Voice, volume: number)
	voice.player.Volume = math.clamp(volume * voice.gain, 0, LOUDEST)
end

local function start(
	voice: Voice,
	layer: Layer,
	reach: number,
	position: Vector3,
	volume: number,
	pitch: number?
)
	voice.token += 1
	voice.attachment.WorldPosition = position
	voice.emitter:SetDistanceAttenuation(curve(reach))
	local player = voice.player
	local chosen = layer.assets[random:NextInteger(1, #layer.assets)]
	local from = 0
	voice.gain = 1
	player:Stop()
	if type(chosen) == "table" then
		player.Asset = chosen.asset
		from = chosen.from
		voice.gain = chosen.gain
	else
		player.Asset = chosen
	end
	player.PlaybackSpeed = random:NextNumber(layer.speed.Min, layer.speed.Max) * (pitch or 1)
	setVolume(voice, volume)
	player.TimePosition = from
	player:Play()
end

-- `pitch` is 1 for how it was recorded for this game, and lower for something bigger.
function Sfx.Play(name: string, position: Vector3?, intensity: number?, pitch: number?)
	local definition = DEFINITIONS[name]
	local camera = workspace.CurrentCamera
	if not definition or not camera then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or -math.huge) < definition.gap then
		return
	end
	local ears = camera.CFrame.Position
	local where = position or ears
	local distance = (where - ears).Magnitude
	if definition.range > 0 and distance > definition.range * (1 - AUDIBLE_FLOOR) then
		return
	end
	lastPlayed[name] = now
	local strength = intensity or 1
	for _, layer in definition.layers do
		local function fire()
			local clock = os.clock()
			local voice = takeVoice(clock)
			if not voice then
				return
			end
			local length = layer.length or 5
			voice.freeAt = clock + length
			if definition.range == 0 then
				-- Interface sounds ride along with the listener.
				start(voice, layer, 100, camera.CFrame.Position, layer.volume * strength, pitch)
			else
				start(voice, layer, definition.range, where, layer.volume * strength, pitch)
			end
			local token = voice.token
			task.delay(length - 0.25, function()
				-- A short fade hides the cut on clipped layers.
				for step = 1, 5 do
					if voice.token ~= token then
						return
					end
					setVolume(voice, layer.volume * strength * (1 - step / 5))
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
		setVolume(voice, self.volumes[index] * scale)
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
			voice.attachment:Destroy()
		end
	end)
end

export type LoopHandle = typeof(setmetatable({} :: Loop, LoopHandle))

-- A continuous sound with its own voices. The caller owns it and must Stop it.
function Sfx.Loop(name: string, position: Vector3): LoopHandle?
	local definition = DEFINITIONS[name]
	if not definition then
		return nil
	end
	local loop: Loop = { layers = {}, volumes = {}, speeds = {}, scale = 1, stopped = false }
	for _, layer in definition.layers do
		local voice = createVoice()
		voice.player.Looping = true
		start(voice, layer, definition.range, position, layer.volume)
		table.insert(loop.layers, voice)
		table.insert(loop.volumes, layer.volume)
		table.insert(loop.speeds, voice.player.PlaybackSpeed)
	end
	return setmetatable(loop, LoopHandle)
end

-- Each kaiju has a voice of its own.
function Sfx.Roar(kaijuId: string, position: Vector3, intensity: number?, pitch: number?)
	Sfx.Play(
		if kaijuId == "tecton"
			then "RoarTecton"
			elseif kaijuId == "maelgrim" then "RoarMaelgrim"
			elseif kaijuId == "perigon" then "RoarPerigon"
			else "Roar",
		position,
		intensity,
		pitch
	)
end

-- Fetches every recording early so the first stomp is not silent.
function Sfx.Preload()
	local seen = {} :: { [string]: boolean }
	local holder = Instance.new("Folder")
	holder.Name = "SfxPreload"
	holder.Parent = SoundService
	for _, definition in DEFINITIONS do
		for _, layer in definition.layers do
			for _, source in layer.assets do
				local asset = if type(source) == "table" then source.asset else source
				if not seen[asset] then
					seen[asset] = true
					local player = Instance.new("AudioPlayer")
					player.Asset = asset
					player.Parent = holder
				end
			end
		end
	end
end

-- Non-positional beds (music, ambience) feed the master fader directly.
function Sfx.SetMaster(fader: AudioFader?)
	flat = fader
end

function Sfx.Bed(asset: string, speed: number?): AudioPlayer?
	local master = flat
	if not master then
		return nil
	end
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Looping = true
	player.PlaybackSpeed = speed or 1
	player.Volume = 0
	player.Parent = master
	wire(player, master, player)
	return player
end

return table.freeze(Sfx)
