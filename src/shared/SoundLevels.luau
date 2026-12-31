--!strict

-- How loud every sound of Sfx is, line by line, so that they can be compared. In LUFS: the
-- loudest moment of it at its own place, with nothing in the way, and for what goes on and on
-- its average. Three less is clearly quieter, ten less is half as loud.
--
-- `measured` is what it comes to as Sfx has it, and `tablet` the same through a loudspeaker
-- that plays next to nothing below 250 Hz. Both are written by tools/sound/measure.sh. More
-- than twelve between the two and it is lost on an iPad: that is how helicopters came to make
-- no sound there. `wanted` is how loud it should be, and is set by hand here.
-- Music and places are in SoundBeds, on the same scale.
export type Level = { measured: number, tablet: number, wanted: number }

local function level(measured: number, tablet: number, wanted: number): Level
	return table.freeze({ measured = measured, tablet = tablet, wanted = wanted })
end

local SoundLevels = {}

SoundLevels.Of = table.freeze({
	-- Once or twice a round, and nothing else is as loud.
	CoreDestroyed = level(-2.8, -6.2, -7),
	KaijuDown = level(-0.2, -5.0, -7.5),
	HeartBurst = level(-5.9, -7.6, -9),
	DomeBreak = level(-8.2, -10.2, -9.5),
	Evolve = level(-7.7, -10.0, -10),
	NestWake = level(-8.5, -15.6, -12),
	ShieldDown = level(-8.9, -12.4, -10.5),
	-- The kaiju throwing its weight about.
	Slam = level(-0.3, -6.3, -8),
	Quake = level(-1.9, -6.2, -8),
	SmashFinish = level(-1.4, -4.0, -8.5),
	RamHit = level(-1.5, -5.6, -9),
	TimberLand = level(-3.9, -6.0, -9.5),
	Roar = level(-7.9, -8.9, -9.5),
	RoarTecton = level(-5.2, -9.7, -9.5),
	RoarMaelgrim = level(-8.9, -11.7, -9.5),
	RoarPerigon = level(-9.4, -14.7, -9.5),
	LiftDrop = level(-5.9, -9.7, -10),
	WeakSpotBreak = level(-5.4, -5.7, -10.5),
	SmashHit = level(-3.1, -4.8, -10.5),
	CoreHit = level(-4.9, -10.8, -10.5),
	WhirlpoolBurst = level(-8.4, -11.4, -11),
	Thunder = level(-5.6, -8.3, -11),
	BoulderHit = level(-6.1, -9.0, -11.5),
	BeamStart = level(-6.3, -6.3, -12),
	Land = level(-3.1, -8.9, -12.5),
	Pulse = level(-7.6, -8.2, -13),
	-- What falls down and what blows up.
	Collapse = level(-5.6, -7.2, -11),
	BigExplosion = level(-7.4, -10.3, -11),
	GunWreck = level(-4.0, -6.3, -11),
	FloodCrash = level(-7.5, -10.8, -11),
	MineBlast = level(-7.7, -12.1, -11.5),
	OrbitCannon = level(-7.4, -9.8, -11.5),
	Explosion = level(-12.9, -18.0, -13.5),
	StarHit = level(-11.7, -13.1, -14),
	SmallCollapse = level(-9.4, -10.6, -14.5),
	-- What it does between blows. A step comes twice a second, so it stays under the guns.
	Footstep = level(-6.1, -10.1, -14.5),
	Heave = level(-6.1, -8.7, -15),
	Hurl = level(-10.0, -13.1, -15),
	Charge = level(-13.7, -13.7, -15),
	KaijuHurt = level(-11.1, -13.6, -15),
	WhirlpoolStart = level(-12.8, -14.0, -15),
	TimberCreak = level(-11.7, -13.8, -15),
	SmashMiss = level(-9.3, -11.8, -15.5),
	QuakeWindup = level(-16.4, -16.8, -15.5),
	StarsCall = level(-14.2, -14.4, -15.5),
	StarShot = level(-12.9, -14.7, -16),
	LiftUp = level(-19.4, -21.6, -16.5),
	Splash = level(-14.2, -15.3, -16.5),
	BeamCharge = level(-23.7, -25.7, -17),
	SmashSwing = level(-16.5, -20.2, -18.5),
	HealStart = level(-18.5, -19.0, -18.5),
	-- News. It has to come through all of the above.
	LastStand = level(-8.6, -10.8, -12.5),
	CoreCritical = level(-10.9, -13.5, -13),
	LastMinute = level(-8.3, -12.3, -13.5),
	Danger = level(-13.3, -15.2, -13.5),
	Treasure = level(-7.4, -7.5, -14),
	Alarm = level(-10.9, -11.3, -14.5),
	BadNews = level(-12.8, -17.8, -14.5),
	Hurt = level(-13.4, -18.5, -15),
	ClockTick = level(-13.6, -17.3, -16),
	Upgrade = level(-10.6, -11.0, -16),
	Reward = level(-13.8, -14.4, -16.5),
	UnitReady = level(-11.8, -12.8, -16.5),
	Capture = level(-12.9, -13.1, -17),
	GunBuilt = level(-12.2, -12.5, -17),
	-- Guns, from the one that is heard across the island to the smallest.
	HeavyCannon = level(-8.8, -13.9, -12.5),
	Railgun = level(-7.0, -7.8, -13),
	Longshot = level(-8.4, -9.3, -14),
	Trident = level(-9.5, -9.5, -14.5),
	Rocket = level(-11.1, -11.8, -14.5),
	Cannon = level(-12.7, -18.5, -14.5),
	AutoCannon = level(-12.5, -17.8, -15),
	SiloPop = level(-15.1, -19.4, -15.5),
	MinigunHeavy = level(-17.0, -17.7, -16.5),
	RayGun = level(-16.3, -16.5, -17),
	Blaster = level(-13.9, -14.2, -17),
	Flak = level(-15.9, -20.7, -17),
	Minigun = level(-18.2, -18.7, -17.5),
	FlakBurst = level(-17.8, -22.5, -18.5),
	Bullet = level(-20.7, -21.7, -17.5),
	-- What goes on and on: the average of it.
	Bombers = level(-12.7, -19.0, -15.5),
	FloodRun = level(-12.9, -17.0, -17),
	Warship = level(-16.2, -21.6, -17),
	Jets = level(-15.0, -17.5, -17.5),
	Beam = level(-17.0, -19.5, -18),
	Submarine = level(-19.1, -24.8, -19),
	Rotor = level(-16.2, -20.0, -19),
	JetSub = level(-20.3, -22.2, -20),
	JetStar = level(-20.9, -23.0, -20),
	EngineTank = level(-16.1, -19.6, -20),
	Jetpack = level(-18.0, -19.2, -20.5),
	EngineCar = level(-15.8, -17.8, -21),
	Screw = level(-19.1, -20.2, -21.5),
	Thrusters = level(-16.9, -18.6, -21.5),
	Drone = level(-19.8, -21.1, -24),
	EngineRover = level(-15.8, -17.3, -22),
	WorksHum = level(-27.7, -32.3, -28),
	-- Round about.
	BodyThump = level(-10.2, -15.3, -14),
	Horn = level(-10.0, -10.7, -14.5),
	Flung = level(-10.7, -15.5, -15.5),
	Sonar = level(-9.7, -9.7, -15.5),
	ShieldHit = level(-12.4, -12.4, -16),
	BombFall = level(-15.0, -15.1, -16.5),
	WindowsBreak = level(-16.8, -18.3, -17),
	Crunch = level(-12.0, -13.6, -17),
	HatchlingCry = level(-14.9, -16.5, -18),
	StartTank = level(-10.5, -10.9, -18),
	Press = level(-12.5, -16.4, -18.5),
	StartCar = level(-10.6, -10.8, -18.5),
	StartRotor = level(-11.3, -11.3, -19),
	MineBeep = level(-20.9, -20.9, -19),
	PackCall = level(-17.3, -18.4, -20),
	Bite = level(-20.3, -21.1, -20),
	WorksReady = level(-15.5, -15.5, -20),
	Board = level(-15.1, -18.7, -20),
	Heartbeat = level(-21.6, -27.7, -20),
	Wings = level(-17.3, -18.3, -20),
	WorksClank = level(-17.6, -21.6, -22),
	WhaleSong = level(-20.6, -22.4, -22),
	EggHatch = level(-9.5, -12.5, -17),
	EggBreak = level(-7.4, -12.3, -17),
	Bump = level(-22.8, -26.5, -24),
	WreckGroan = level(-24.4, -34.4, -25),
	RazorCall = level(-15.2, -16.8, -20),
	RazorSpit = level(-20.4, -20.6, -23.5),
	PackSteps = level(-24.7, -25.7, -26),
	ReefBubbles = level(-25.8, -31.0, -26),
	Weld = level(-27.7, -29.9, -28),
	-- In the hand.
	WeakSpotHit = level(-21.1, -21.1, -20),
	LockOn = level(-22.4, -22.7, -23),
	Click = level(-24.6, -25.0, -25),
}) :: { [string]: Level }

return table.freeze(SoundLevels)
