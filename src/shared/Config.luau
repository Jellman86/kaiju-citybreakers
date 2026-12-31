--!strict

local KAIJU_PROTOTYPE_SCALE = 10
local KAIJU_METRIC_SCALE = KAIJU_PROTOTYPE_SCALE / 4

local Config = {
	World = {
		-- The generated four-city island. Turn off to load the original feel lab.
		LivingIsland = true,
	},

	Round = {
		MinimumPlayers = 1,
		MaxPlayers = 6,
		MaxDefenders = 4,
		-- From the first player asking to play, for the others to decide.
		GatherSeconds = 30,
		-- Left at least while somebody is still choosing, but not for longer in all
		-- than the second number when others are waiting for them.
		ChoosingSeconds = 10,
		GatherMaxSeconds = 120,
		-- And one player alone cannot hold up those in line for more than this.
		HoldSeconds = 75,
		-- Everybody here is in: no need to wait any longer. With friends there is a moment to
		-- see what they voted for, and to change your mind. Provisional.
		AllInSeconds = 1.5,
		AllInTogetherSeconds = 6,
		-- To see who drew the kaiju and what your own side has to do.
		RevealSeconds = 7,
		-- Nothing pressed for this long: a warning, and then back to the lobby, so that
		-- nobody has to wait for a kaiju whose player has put the iPad down.
		IdleWarnSeconds = 60,
		IdleLeaveSeconds = 85,
		-- Too late to be worth joining a round that is under way.
		LateJoinSeconds = 20,
		-- Breaking a core takes two steps since the power stations (CoreShield), and
		-- each further city is another walk. With all four cities it is a quarter of an
		-- hour, which leaves time for the wild places as well. Provisional.
		ActiveSeconds = 11 * 60,
		SecondsPerCity = 60,
		-- PREPARE lasts this long, or until the first blow on a power station if that is
		-- sooner. It sets the music and how often crates fall, and protects nothing.
		Stage1MobilizationSeconds = 150,
		ResultsSeconds = 20,
		-- The battlefield stays on screen this long after the last blow.
		FinaleSeconds = 5,
		SpawnProtectionSeconds = 3,
		-- A city with five basic guns and five tanks does about 150 damage a second when they
		-- can all see it, so it is brought down in just over a minute if it only stands there,
		-- and in half that by a city that has upgraded them all. Called too soft three times, and
		-- a tenth too tough after that (10,500 and 3,000). Provisional.
		KaijuHealthBase = 9450,
		KaijuHealthPerExtraCity = 2700,
		KaijuCoreKillHealFraction = 0.17,
		KaijuPowerStationHealFraction = 0.08,
		SoloAiCityCount = 3,
		-- What a lone kaiju player takes from cities the computer runs. Their guns
		-- sit behind buildings and nobody aims for the weak spots, so more than one. At 1.2 an
		-- evolved kaiju could stand still in a fully armed city for five minutes; now it is
		-- about two. This is for a first round, which is meant to be won; SoloTuning makes more of
		-- it with every round that is. Provisional.
		SoloAiDamageScale = 2,
	},

	CityCore = {
		DefaultMaxHealth = 600,
		BeaconHeight = 160,
		BeaconRadius = 5.5,
	},

	Lobby = {
		-- In the clear air between Storm Peak and Azure Harbour, turned so that the
		-- viewing deck on its right looks at the city.
		OverlookPosition = Vector3.new(1560, 330, -60),
		OverlookYawDegrees = 31.7,
		StatueScale = 4,
		CameraMinZoom = 8,
		CameraMaxZoom = 40,
		CameraFieldOfView = 70,
		CameraFocusHeight = 1.5,
		CameraPitchMinDegrees = -20,
		CameraPitchMaxDegrees = 35,
		CameraZoomStep = 4,
		MouseCameraSensitivity = 0.003,
		CameraShoulderOffset = 0,
	},

	Combat = {
		MaximumAimDistance = 250,
		AimQueryRange = 800,
		KaijuReticleHeightFraction = 0.4,
		DesktopReticleHorizontalOffsetFraction = 0.055,
		ReticleSafeMarginFraction = 0.08,
		AbilityRequestRatePerSecond = 8,
		HumanFireCooldownSeconds = 0.35,
		-- A sidearm, not an artillery piece: held on target it does about half
		-- the damage of one emplacement. Provisional.
		HumanFireDamage = 6,
		HumanFireRange = 320,
		HumanFireMaximumAimAngleDegrees = 100,
		HumanFireOriginHeight = 1.4,
		BasicAttackCooldownSeconds = 0.65,
		BasicAttackDamage = 5,
		BasicAttackHumanDamage = 100,
		BasicAttackHitboxSize = Vector3.new(30, 24, 26) * KAIJU_METRIC_SCALE,
		BasicAttackForwardOffset = 13 * KAIJU_METRIC_SCALE,
		SmashWindupSeconds = 0.32,
		SmashStrikeSeconds = 0.16,
		SmashImpactHoldSeconds = 0.09,
		SmashRecoverySeconds = 0.3,
		MaximumStructuresPerAttack = 3,
		-- Low buildings give way underfoot instead of blocking the kaiju.
		TrampleIntervalSeconds = 0.18,
		TrampleSize = Vector3.new(34, 40, 34),
		TrampleDamage = 40,
		MaximumTramplesPerStep = 2,
		ChargeCooldownSeconds = 2.5,
		ChargeDurationSeconds = 0.6,
		ChargeVerticalVelocity = 2,
		ChargeImpactDamage = 8,
		ChargeHumanDamage = 100,
		ChargeImpactHitboxSize = Vector3.new(26, 24, 22) * KAIJU_METRIC_SCALE,
		ChargeImpactForwardOffset = 11 * KAIJU_METRIC_SCALE,
		MaximumChargeStructures = 4,
		BeamCooldownSeconds = 7.5,
		BeamDurationSeconds = 4,
		BeamSampleIntervalSeconds = 0.2,
		BeamAimUpdateIntervalSeconds = 0.15,
		BeamDamage = 2.3,
		-- The beam builds up, then lands with a shove and swings like something heavy.
		BeamWindupSeconds = 0.55,
		BeamSwingDegreesPerSecond = 62,
		BeamBodyTurnDegreesPerSecond = 105,
		BeamWalkScale = 0.35,
		-- Whatever stands close to where it lands is scorched as well.
		BeamSplashRadius = 15,
		BeamSplashStructures = 2,
		BeamSplashShare = 0.6,
		-- More forgiving against small moving things than against walls.
		BeamUnitCastRadius = 9,
		-- Tecton's second special. Three rings, each wider and weaker than the last; a
		-- commander who is off the ground when one passes is not hurt by it. Every one of
		-- these big attacks sends a wave of air out after it, much further (ShoveRules), so
		-- none of them hurts a commander much: they are flung.
		QuakeCooldownSeconds = 8.5,
		QuakeWindupSeconds = 0.62,
		QuakeRingIntervalSeconds = 0.16,
		QuakeRings = {
			{ radius = 42, damage = 10, turretDamage = 170, vehicleDamage = 100, humanDamage = 45 },
			{ radius = 74, damage = 7, turretDamage = 130, vehicleDamage = 70, humanDamage = 32 },
			{ radius = 112, damage = 4.5, turretDamage = 95, vehicleDamage = 45, humanDamage = 22 },
		},
		QuakeStructuresPerRing = 9,
		QuakeChunksPerRing = 3,
		-- Brontide's second special: a clap of thunder that knocks out guns and units
		-- for a moment. It frees a surrounded kaiju; it does not level a street.
		ClapCooldownSeconds = 11,
		ClapWindupSeconds = 0.42,
		ClapRadius = 110,
		ClapDamage = 3,
		ClapStructures = 8,
		ClapVehicleDamage = 55,
		ClapTurretDamage = 55,
		ClapHumanDamage = 22,
		ClapStunSeconds = 3.2,
		-- Maelgrim's: a whirlpool wherever its sights are. It takes hold of everything
		-- around it, drags whoever is on foot to the middle, then throws it all out
		-- again. There is time to run for the edge, or fly over it with the jetpack.
		WhirlpoolCooldownSeconds = 12,
		WhirlpoolWindupSeconds = 0.5,
		WhirlpoolSeconds = 2.6,
		WhirlpoolRange = 200,
		WhirlpoolRadius = 72,
		-- What the burst reaches: whoever got this far out only gets wet.
		WhirlpoolBurstRadius = 46,
		-- How high it reaches somebody on a jetpack. For gunships see WhirlpoolAirReach.
		WhirlpoolHeight = 95,
		-- Slower than somebody running, at the edge; faster than them near the middle.
		WhirlpoolPull = 26,
		WhirlpoolDamage = 5,
		WhirlpoolStructures = 7,
		WhirlpoolVehicleDamage = 70,
		WhirlpoolTurretDamage = 80,
		WhirlpoolHumanDamage = 35,
		WhirlpoolStunSeconds = 1.6,
		-- Perigon's: everything round it floats up, helpless, and is thrown back down.
		-- It stands still for all of it, so it is for when it is surrounded.
		LiftCooldownSeconds = 12,
		LiftWindupSeconds = 0.45,
		LiftSeconds = 1.65,
		LiftRadius = 104,
		LiftDamage = 5,
		LiftStructures = 10,
		LiftVehicleDamage = 62,
		LiftTurretDamage = 70,
		LiftHumanDamage = 30,
		LiftStunSeconds = 1.4,
		-- Tecton's answer to the beam: rocks torn out of the ground and hurled one
		-- after another at wherever the sights are. All of them on one building do
		-- about what a whole beam does to it.
		BarrageCooldownSeconds = 7.5,
		BarrageWindupSeconds = 0.72,
		BarrageRocks = 9,
		BarrageIntervalSeconds = 0.36,
		-- With the Focused Power upgrade.
		BarrageExtraRocks = 4,
		BarrageSpread = 8,
		BoulderRange = 420,
		BoulderSpeed = 185,
		BoulderGravity = 110,
		BoulderSplash = 20,
		BoulderDamage = 5,
		BoulderStructures = 3,
		BoulderVehicleDamage = 95,
		BoulderTurretDamage = 120,
		BoulderHumanDamage = 50,
		-- How far off the ground counts as out of reach.
		QuakeClearanceStuds = 6,
		BeamHumanDamage = 100,
		-- Per sample, five a second: a tank lasts about a second in the beam.
		BeamVehicleDamage = 52,
		-- A direct beam or rock takes this much of a whole gunship. A beam held on
		-- one counts again after the rest.
		FlierHitShare = 0.5,
		-- And what each area attack takes off one that is over it, whatever its tier:
		-- exactly this, not more because the same blow would hurt a tank more.
		-- Smashes have no cooldown to speak of, so they take three; the shock round
		-- them, five. All provisional.
		SmashFlierShare = 0.34,
		-- Skybreaker Pulse makes them this much worse, but never a kill in one.
		FlierPulseScale = 1.5,
		ShockFlierShare = 0.2,
		ChargeFlierShare = 0.5,
		ClapFlierShare = 0.34,
		QuakeFlierShares = { 0.5, 0.4, 0.25 },
		WhirlpoolFlierShare = 0.5,
		LiftFlierShare = 0.5,
		-- How far up they reach, from the kaiju's middle: a smash catches what is as
		-- low as its head, the big ones anything a commander can fly over a street.
		SmashAirReach = 56,
		ClapAirReach = 150,
		-- From near its soles.
		QuakeAirReach = 150,
		-- From the ground.
		WhirlpoolAirReach = 190,
		LiftAirReach = 180,
		FlierBeamRestSeconds = 0.9,
		BeamHumanCastRadius = 7,
		BeamRange = 480,
		-- With the Overbeam upgrade.
		OverbeamRangeScale = 1.3,
		BeamOriginHeight = 18,
		BeamMouthForwardOffset = 6.5 * KAIJU_METRIC_SCALE,
		BeamMouthVerticalOffset = -1.1 * KAIJU_METRIC_SCALE,
		BeamCastRadius = 4,
		BeamVisualSeconds = 0.3,
		BeamTurretDamage = 52,
		BasicAttackTurretDamage = 150,
		ChargeTurretDamage = 190,
	},

	Destruction = {
		MaximumCosmeticDebris = 100,
		CosmeticDebrisPrewarmCount = 10,
		CosmeticDebrisLifetimeSeconds = 5,
		FragmentsPerCollapse = 10,
		FragmentsPerImpact = 5,
		MaximumEffectDistance = 600,
		MaximumPersistentMarksPerStructure = 2,
		SmashMarkDiameter = 26,
		ChargeMarkDiameter = 30,
		BeamMarkDiameter = 20,
	},

	MixedScale = {
		Enabled = true,
		MaximumKaijuPlayers = 1,
		ProvisionalMinimumHeightRatio = 10,
		HumanScaleGeometryTag = "HumanScaleGeometry",
		ContactHullSize = Vector3.new(42, 20, 20),
		ContactHullOffset = Vector3.new(0, 0, 0),
		ContactQueryPadding = Vector3.new(4, 4, 4),
		ContactDamage = 25,
		ContactDamageCooldownSeconds = 1,
		ContactQueryIntervalSeconds = 0.1,
		ContactKnockbackHorizontalSpeed = 22,
		ContactKnockbackVerticalSpeed = 7,
		MaximumContactVelocity = 28,
	},

	Turrets = {
		-- All three maps' own guns (84), and four cities full of built ones.
		-- tests/lune/world_plan.luau counts them.
		MaximumActive = 144,
		-- In one city, besides the three that come with it and those of its power station and its
		-- airbase. So few that each one matters: with eight, a good commander won by building
		-- alone (tools/balance/guns.luau). Whoever goes to help in another city has as many there,
		-- on top of what its own commander has: room for two who help (TurretPlacementRules).
		MaximumPlacedPerPlayer = 5,
		MaximumPlacedPerCity = 15,
		MaximumHealth = 300,
		SampleIntervalSeconds = 0.2,
		MaximumCaptureVerticalDistance = 65,
		ProjectileSampleIntervalSeconds = 0.05,
		MaximumActiveProjectiles = 60,
		-- Provisional tactics thresholds for lead prediction, scoring and idle sweeps.
		MaxLeadSeconds = 2.9,
		TargetStickinessBonus = 0.18,
		OverkillPenalty = 0.75,
		IdleScanIntervalSeconds = 2.6,
		IdleScanAngleDegrees = 42,
		IdleRestFraction = 0.35,
		AimLeadBlendRate = 0.45,
		-- How long an idle gun goes on watching the side it last saw the kaiju on.
		KaijuMemorySeconds = 12,
	},

	-- What computer-run units and guns see, hear and tell each other (PerceptionRules).
	-- All of it is provisional: nobody has played against it yet.
	Perception = {
		-- How often each unit looks: about three times a second, never all at once.
		LookMinSeconds = 0.28,
		LookMaxSeconds = 0.38,
		-- Half the width of what a crew sees, in degrees. A scout looks nearly all round.
		HalfAngleDegrees = 65,
		ScoutHalfAngleDegrees = 120,
		-- Seconds to be sure of a kaiju walking past in the middle distance. The rates
		-- below multiply it, so at the edge of sight it takes about four times as long.
		NoticeSeconds = 1.6,
		-- Within this it is noticed from behind as well.
		NearStuds = 90,
		NearRate = 2,
		EdgeRate = 0.45,
		ConeEdgeRate = 0.55,
		BehindRate = 0.4,
		StillRate = 0.6,
		RunningRate = 1.4,
		-- A kaiju walks at 46.
		RunningSpeed = 80,
		AttackingRate = 1.8,
		-- For whoever is already looking for it.
		LookingRate = 1.5,
		AlertSightShare = 1.15,
		-- From full to nothing, out of sight.
		DrainSeconds = 6,
		CuriousAt = 0.4,
		SearchAwareness = 0.6,
		-- Out of sight for this long and it is lost.
		LoseSeconds = 3.5,
		LookAroundSeconds = 2.5,
		SpotSeconds = 8,
		CuriousSeconds = 26,
		SearchSeconds = 18,
		SearchRingStuds = 95,
		-- Near enough to a spot to have looked at it.
		TankArrival = 45,
		AircraftArrival = 150,
		RadioDelaySeconds = 2.5,
		RadioRepeatSeconds = 5,
		RadioStuds = 320,
		ScoutRadioStuds = 620,
		-- How far each thing is heard.
		HearHit = 170,
		HearFall = 300,
		HearGun = 260,
		HearWreck = 240,
		HearCharge = 200,
		HearQuake = 340,
		HearBeam = 380,
		HearRoar = 560,
		-- Two noises this close together are one.
		SameNoiseStuds = 60,
		MostNoises = 8,
		-- The kaiju counts as attacking for this long after a noise this near it.
		AttackingSeconds = 2,
		AttackingStuds = 200,
		-- Something that hurts a unit with the kaiju further off than this is its pack.
		HitStuds = 520,
		-- Total Destruction: how much is left of a city when all of it turns out.
		RuinAlarmShare = 0.8,
		-- Another city helps after an attack has lasted this long, and stops this long
		-- after the last of it. No more than this many units go, in all.
		HelpAfterSeconds = 22,
		FightGapSeconds = 14,
		HelpMost = 2,
		-- A unit on patrol stops at a junction and looks about.
		PatrolPauseMinSeconds = 1.5,
		PatrolPauseMaxSeconds = 4.5,
		-- A gun nobody sits at, before its first shot at a kaiju it has just seen: beside
		-- it and at the end of its range. None if it fired or was hit this recently.
		GunReactionNearSeconds = 0.5,
		GunReactionFarSeconds = 2.4,
		GunReadySeconds = 6,
		GunHitSeconds = 5,
		-- The marks over units, on the kaiju's own screen.
		MarkStuds = 700,
		MostMarks = 12,
	},

	Enemies = {
		MaximumActive = 1,
		SampleIntervalSeconds = 0.2,
		PerceptionRange = 240,
		HearingRange = 70,
		SightFieldOfViewDegrees = 170,
		TargetMemorySeconds = 4,
		CurrentTargetScoreMultiplier = 0.78,
		MoveSpeed = 18,
		EnragedMoveSpeedMultiplier = 1.22,
		EnragedHealthFraction = 0.35,
		PatrolRadius = 54,
		PatrolArrivalDistance = 7,
		PatrolPauseSeconds = 1.15,
		AttackRange = 24,
		AttackDamage = 24,
		AttackTelegraphSeconds = 0.75,
		AttackRecoverySeconds = 1.1,
		LungeRange = 58,
		LungeDistance = 23,
		LungeDamage = 31,
		LungeTelegraphSeconds = 1.05,
		LungeRecoverySeconds = 1.35,
		EnragedRecoveryMultiplier = 0.78,
		MaximumHealth = 280,
		StaggerDamageThreshold = 58,
		StaggerSeconds = 0.7,
		StaggerCooldownSeconds = 4.5,
		GroundProbeHeight = 80,
		GroundProbeDistance = 220,
		PathRecomputeSeconds = 1.5,
		PathMinimumSeconds = 0.5,
		PathTargetMovementThreshold = 14,
		PathAgentRadius = 5,
		PathAgentHeight = 18,
		PathWaypointSpacing = 10,
		StuckSampleSeconds = 1.2,
		StuckDistanceThreshold = 1.5,
		-- Provisional rogue tactics thresholds for flanking, search and backing off.
		FlankAngleDegrees = 52,
		FlankSwitchSeconds = 3.2,
		AttackJitterMinSeconds = 0.25,
		AttackJitterMaxSeconds = 0.95,
		BackoffHealthFraction = 0.3,
		BackoffDistance = 36,
		BackoffDurationSeconds = 1.5,
		SearchSweepDistance = 38,
		SearchSweepCount = 3,
		-- How far from where it lives it goes to see what a noise was.
		InvestigateStuds = 260,
	},

	Factories = {
		MaximumActiveFactories = 12,
		SampleIntervalSeconds = 0.1,
		DefaultSpawnIntervalSeconds = 12,
		MinimumSpawnIntervalSeconds = 5,
		DefaultCaptureRadius = 38,
		DefaultCaptureSeconds = 8,
		MaximumCaptureVerticalDistance = 55,
		VehicleTargetMemorySeconds = 2.5,
		VehicleCurrentTargetScoreMultiplier = 0.78,
		VehicleMaximumLeadSeconds = 1.1,
		-- Fast enough to go where the sights are, with just a little arc to it (see
		-- ShellArc.Shoot).
		TankProjectileSpeed = 340,
		TankProjectileLifetimeSeconds = 1.6,
		-- What a shell that bursts beside something still does to it.
		TankSplashShare = 0.5,
		-- Against the crew's own shooting: harder and twice as often.
		TankDriverDamageMultiplier = 1.7,
		TankDriverIntervalMultiplier = 0.5,
		TankPlayerReverseSpeedMultiplier = 0.62,
		TankPlayerTurnSpeedDegrees = 72,
		TankDriverEntryDistance = 20,
		TankDriverGroundProbeHeight = 46,
		TankDriverGroundProbeDistance = 120,
		TankDriverGroundClearance = 0.25,
		TankDriverObstacleProbeHeight = 3.5,
		TankDriverObstaclePadding = 5,
		VehicleControlSendIntervalSeconds = 0.05,
		VehicleControlMinimumIntervalSeconds = 0.025,
		VehicleFireRequestMinimumIntervalSeconds = 0.05,
		-- A commander at the stick flies faster than the crew and sees further ahead.
		GunshipPlayerSpeedMultiplier = 1.5,
		GunshipPlayerClimbSpeed = 38,
		-- How quickly something flown by hand takes up the speed asked of it, when it
		-- is pushed, let go, and sent up or down. Provisional.
		FlightThrust = 1.8,
		FlightCoast = 1.15,
		FlightLift = 3,
		GunshipPlayerTurnDegrees = 215,
		-- Over its roofs, and still within what the kaiju's great blows reach (Combat.QuakeAirReach).
		GunshipPlayerCeiling = 160,
		GunshipPlayerFloor = 9,
		GunshipDamageMultiplier = 2.6,
		GunshipMissileSeconds = 4,
		GunshipMissileDamage = 64,
		GunshipMissileUnitDamage = 70,
		GunshipMissileSplash = 18,
		-- What the crew sends by itself: less often than a pilot, and lighter, so a
		-- commander at the stick is still worth more. Provisional.
		GunshipCrewMissileSeconds = 8,
		GunshipCrewMissileDamage = 18,
		HelicopterProjectileSpeed = 700,
		HelicopterProjectileLifetimeSeconds = 0.45,
		-- How far off a crew's shot at one of the kaiju's young can be.
		GunshipCrewSpreadDegrees = 4,
		RouteArrivalDistance = 8,
		MaximumActiveProjectiles = 48,
		-- Provisional unit tactics thresholds for squad slots, retreat, dodging and AI cities.
		DecisionIntervalMinSeconds = 0.35,
		DecisionIntervalMaxSeconds = 0.55,
		SlotMinimumSeparation = 64,
		SlotBeamCorridorRadians = 0.28,
		TankStandoffMinShare = 0.66,
		TankStandoffMaxShare = 0.84,
		SiegeStandoffMinShare = 0.8,
		SiegeStandoffMaxShare = 0.93,
		TankReverseDistance = 128,
		SiegeReverseDistance = 185,
		SlotRelocateShots = 3,
		-- A tank under fire shoots, then moves for this long before settling again.
		TankScootSeconds = 2.5,
		TankUnderFireSeconds = 4,
		-- How long a tank waits behind a parked one before it pulls out to pass.
		TankQueueSeconds = 1.2,
		TankPassSeconds = 3,
		StrikeRallyMaxWaitSeconds = 5,
		StrikeRallyDistance = 360,
		StrikeRallyRadius = 115,
		RetreatEnterHealthFraction = 0.32,
		RetreatExitHealthFraction = 0.85,
		-- What a unit gets back each second at its own factory, once nothing has hit
		-- it for a while. The kaiju being this near keeps units from going there.
		RepairShare = 0.05,
		RepairRadius = 95,
		RepairDelaySeconds = 5,
		RepairKaijuDistance = 260,
		-- A tank the kaiju is running at drives off instead of backing away.
		FleeSeconds = 5,
		FleeReplanSeconds = 1.2,
		FleeSafeDistance = 230,
		-- A kaiju this near a core is met with everything, standing still.
		LastStandDistance = 170,
		RetreatMinHoldSeconds = 3.5,
		RetreatFollowCommitDistance = 150,
		RetreatFollowReleaseDistance = 235,
		CoreDangerDistance = 280,
		CoreSafeDistance = 370,
		CoreDangerHealthFraction = 0.55,
		DodgeDelayMinSeconds = 0.4,
		DodgeDelayMaxSeconds = 0.8,
		DodgeFailChance = 0.28,
		DodgeDurationSeconds = 1.7,
		-- Wide enough to go round the kaiju rather than through it.
		GunshipKeepOut = 95,
		GunshipPassSeconds = 3.2,
		GunshipBreakAwaySeconds = 2.2,
		GunshipClearanceMin = 42,
		GunshipClearanceMax = 76,
		GunshipBreakAwayClimb = 28,
		-- Just past where the AI kaiju bothers to fire its beam at them.
		ScoutStandoffShare = 0.87,
		ScoutHurtStandoffShare = 0.96,
		ScoutHurtMemorySeconds = 12,
		ScoutSearchGoalSpacing = 260,
		SquadFocusBonus = 0.28,
		AiFastKaijuSpeed = 36,
		AiCoreThreatDistance = 420,
		AiNeighbourThreatMargin = 360,
		AiSaveWindowSeconds = 22,
		AiHomeGuardCount = 1,
	},

	Vehicle = {
		CameraMinZoom = 26,
		CameraMaxZoom = 56,
		CameraFieldOfView = 74,
		-- High enough for the sights to pass over the turret.
		CameraFocusHeight = 16,
		CameraPitchMinDegrees = -34,
		CameraPitchMaxDegrees = 38,
		CameraCollisionPadding = 0.75,
		CameraZoomStep = 3,
		MouseCameraSensitivity = 0.003,
		CameraShoulderOffset = 0,
	},

	-- Flying needs to see the ground below, so it can look a long way down.
	HelicopterCamera = {
		CameraMinZoom = 26,
		CameraMaxZoom = 62,
		CameraFieldOfView = 74,
		CameraFocusHeight = 15,
		CameraPitchMinDegrees = -62,
		CameraPitchMaxDegrees = 40,
		CameraCollisionPadding = 0.75,
		CameraZoomStep = 4,
		MouseCameraSensitivity = 0.003,
		CameraShoulderOffset = 0,
	},

	TurretCamera = {
		CameraMinZoom = 24,
		CameraMaxZoom = 52,
		CameraFieldOfView = 68,
		CameraFocusHeight = 21,
		CameraPitchMinDegrees = -30,
		CameraPitchMaxDegrees = 48,
		CameraCollisionPadding = 0.75,
		CameraZoomStep = 3,
		MouseCameraSensitivity = 0.0024,
		-- Off to one side: a long barrel would stand up in front of the sight.
		CameraShoulderOffset = 9,
	},

	Human = {
		MaxHealth = 100,
		WalkSpeed = 16,
		CameraMinZoom = 6,
		CameraMaxZoom = 18,
		CameraStartZoom = 11,
		CameraFieldOfView = 70,
		CameraFocusHeight = 1.8,
		-- Far enough up to find the head of a kaiju standing over them, and far
		-- enough down to shoot from a roof. Provisional.
		CameraPitchMinDegrees = -65,
		CameraPitchMaxDegrees = 65,
		CameraCollisionPadding = 0.5,
		CameraZoomStep = 2,
		MouseCameraSensitivity = 0.003,
		-- Over the right shoulder, so that the player never hides their own target.
		CameraShoulderOffset = 2.6,
		-- Taking careful aim. Provisional.
		SightedZoom = 7,
		SightedShoulderOffset = 2.7,
		SightedFieldOfView = 48,
		SightedSensitivity = 0.55,
		SightedSeconds = 0.09,
		-- Added while running.
		SprintFieldOfView = 8,
	},

	-- Any kaiju strides out between settlements and slows down to fight inside
	-- them. Provisional: it keeps the walk to a city under half a minute.
	KaijuStride = {
		OpenCountryMultiplier = 1.45,
		SettlementMargin = 70,
	},

	-- The computer-run kaiju. Every value below is a provisional starting point.
	AiKaiju = {
		WalkSpeed = 31,
		ThinkIntervalSeconds = 0.15,
		LandfallPauseSeconds = 18,
		SmashIntervalSeconds = 1.7,
		SmashHumanDamage = 55,
		BeamCooldownSeconds = 14,
		QuakeCooldownSeconds = 15,
		BeamSeconds = 3,
		-- Audio and pose warning before the first beam damage tick lands.
		BeamWindupSeconds = 0.45,
		-- Maximum angular speed (rad/s) when sweeping the beam across targets.
		BeamSweepRate = 1.35,
		-- How far ahead Brontide leads a moving gunship or tank before scaling.
		BeamMaxLeadSeconds = 0.45,
		-- Tracking lag so players can juke a sweeping beam.
		BeamReactionLagSeconds = 0.28,
		-- Deliberate angular aim spread so the beam is never laser-perfect.
		BeamAimErrorRadians = 0.055,
		-- Slight angular error on AI charge so commanders can sidestep it.
		ChargeAimErrorRadians = 0.08,
		ChargeCooldownSeconds = 11,
		-- The computer waits this much longer between leaps than a player has to.
		LeapCooldownScale = 1.4,
		-- How long it stays angry with an emplacement that hurt it.
		GrudgeSeconds = 9,
		-- Just past the longest gun, so nothing can shell it unanswered.
		TurretNoticeRange = 340,
		CommanderNoticeRange = 95,
		-- Somebody further off than that who keeps hitting it is called out: it
		-- turns and roars at them, they are told, and it answers where they stood.
		-- The seconds are for them to move in, and are longer for a lone commander.
		CallOutRange = 370,
		CallOutGrudge = 40,
		CallOutSeconds = 1.5,
		CallOutCooldownSeconds = 26,
		-- How fast its aim follows them afterwards, in studs a second. Slower than
		-- a commander walks, so keeping moving is enough and standing still is not.
		CallOutChaseSpeed = 12,
		CommanderAttackCooldownSeconds = 7,
		-- Extra pause between commander swipes when only one player defends.
		SoloCommanderCooldownMultiplier = 1.35,
		-- How long it stays to wreck each stop. This sets the pace of a round:
		-- four stops, the walk between them and the core.
		RampageSeconds = 34,
		RampageStops = 3,
		-- Cap on the early town raid so the kaiju reaches a city promptly.
		TownRampageSeconds = 22,
		-- Cap on rampaging inside one city before pushing its core.
		MaxCityRampageSeconds = 75,
		-- With less of the round left than this for every city that stands, it is in a hurry: it
		-- wrecks one stop in a city and no more, and leaves no city for another.
		HurrySeconds = 170,
		-- Boss health phases; downward transitions trigger a warning roar.
		PhaseAngryHealthFraction = 0.6,
		PhaseDesperateHealthFraction = 0.25,
		-- Must heal this far past a threshold before stepping back up a phase.
		PhaseHysteresisFraction = 0.12,
		AngryCooldownMultiplier = 0.86,
		DesperateCooldownMultiplier = 0.72,
		-- Gentle difficulty scaling from a lone beginner up to a full squad.
		SoloDifficultyScale = 0.9,
		MaxDifficultyScale = 1.15,
		-- Threat scoring weights and target commitment hysteresis.
		ThreatDpsWeight = 1.85,
		ThreatBurstWeight = 1.0,
		ThreatDamageMemoryWeight = 0.55,
		DamageMemoryHalfLifeSeconds = 7.5,
		ThreatPilotedMultiplier = 1.45,
		ThreatLowHealthMultiplier = 1.25,
		ThreatDistanceScale = 160,
		FocusCommitSeconds = 3.2,
		FocusStickinessMultiplier = 1.38,
		FocusPreemptRatio = 1.55,
		-- Strategy, city selection, and core finish thresholds.
		FinishCoreHealthFraction = 0.35,
		CoreFinishScore = 155,
		CoreBaseScore = 50,
		CoreUrgencyPerSecond = 0.7,
		RampageBuildingScore = 38,
		TravelBaseScore = 22,
		CityDistancePenalty = 0.0127,
		CityDefencePenalty = 0.32,
		CityCommanderPenalty = 14,
		CityDamagedCoreWeight = 95,
		CityFinishCoreBonus = 110,
		CityAbandonedPenalty = 95,
		CityScoreRandomness = 18,
		-- Abandonment, flanking, and tall-building cover under heavy fire.
		RetreatWindowSeconds = 8,
		RetreatDamageFraction = 0.1,
		-- Losing this share of its health inside the retreat window counts as full
		-- pressure, which multiplies the pull of whoever is shooting by 1 + boost.
		PressureDamageFraction = 0.08,
		PressureThreatBoost = 1.0,
		-- Full pressure also makes it run at units, this much faster than it walks.
		-- A tank reverses at 34 studs a second, so at a walk it never catches one.
		HuntPaceBoost = 0.55,
		HeavyCrossfireDps = 95,
		AbandonedCityCooldownSeconds = 45,
		AbandonCooldownSeconds = 22,
		FlankDurationSeconds = 6.5,
		CoverMinBuildingHeight = 42,
		CoverDurationSeconds = 3.8,
		CoverCooldownSeconds = 15,
		-- Tecton quake patience, strafing, feints, and weak-spot reactions.
		QuakeImmediateThreshold = 2.2,
		QuakeMaxHoldSeconds = 5.0,
		StrafeFlipSeconds = 3.2,
		FeintCooldownSeconds = 18,
		FeintDurationSeconds = 1.1,
		WeakSpotReactionCooldownSeconds = 11,
		WeakSpotGuardSeconds = 2.8,
	},

	-- What breaking things one after another is worth, and the small goals the player of a
	-- kaiju is set (RampageRules, ChallengeRules). Every number here is provisional;
	-- docs/DECISIONS.md has the sum and says how they are to be measured.
	Rampage = {
		-- Break something else within this, or the chain is gone.
		ChainSeconds = 5,
		-- What its pack breaks counts for this much of a hit.
		PackShare = 0.5,
		-- The counts at which the word grows, and what each step pays. The last one is a
		-- rampage.
		Steps = { 5, 10, 16 },
		StepEnergy = { 5, 9, 15 },
		-- And what share of its health a player's kaiju gets back with each. Going off to rest
		-- heals more, but whoever stays and keeps smashing should be glad of it as well.
		StepHeal = { 0.01, 0.02, 0.04 },
		Seconds = 8,
		RestSeconds = 45,
		Speed = 1.3,
		-- Enough to save a blow on every kind of building.
		Strength = 1.7,
		-- For as long as it lasts, whatever it walks into comes down: any building but a core
		-- or a power station, and a gun in well under a second. None of that is food, or one
		-- rampage would be half an evolution.
		StompSize = Vector3.new(48, 70, 40),
		StompDamage = 200,
		StompsPerStep = 3,
		StompTurretDamage = 90,
		StompVehicleDamage = 90,
		-- What Bad Temper makes of it. Still only this many times in a round.
		Temper = {
			Steps = { 4, 7, 10 },
			Seconds = 12,
			RestSeconds = 28,
		},
		-- Commanders this near are told to run.
		WarnRange = 620,
		-- What a player's kaiju gets for beating a commander: some of its health, energy, its
		-- two big attacks ready at once, and a good push towards a rampage. The computer's
		-- gets nothing, as somebody who plays alone has already lost their time.
		Trophy = {
			HealShare = 0.06,
			Energy = 30,
			ChainHits = 3,
			-- Nothing for whoever has only been back this long, or it would pay to wait
			-- for them where they come back.
			FreshSeconds = 25,
			-- The kaiju did it if it or its pack hit them this short a time ago.
			StruckSeconds = 6,
		},
		-- Chains and challenges together pay no more than this share of the energy an
		-- evolution takes, so that nobody evolves much sooner for them.
		BonusShare = 0.2,
		-- What there is for hitting back. HealShare is of all its health, and some make its big
		-- attacks ready at once. Together they pay no
		-- more than this share of an evolution before the next one.
		FeatShare = 0.35,
		Feats = {
			Batted = { Energy = 12, ChainHits = 2, HealShare = 0, Readies = false },
			Sunk = { Energy = 25, ChainHits = 4, HealShare = 0.05, Readies = true },
			Shaken = { Energy = 15, ChainHits = 3, HealShare = 0.02, Readies = true },
			-- A power station or a core has cracked, twice each (CityRuin.StageOf).
			Cracked = { Energy = 4, ChainHits = 2, HealShare = 0, Readies = true },
		},
		Challenge = {
			FirstAfterSeconds = 60,
			-- It has found its feet by now, even if it never tried one of its attacks.
			LearntAnywaySeconds = 120,
			PauseSeconds = 25,
			-- None this close to the end of a round.
			LastCallSeconds = 60,
			Energy = 8,
			-- In place of the energy when there is none left to give.
			HealShare = 0.03,
			-- Below this share of its health a core that can be hit is all that matters.
			CoreNearlyBroken = 0.35,
			-- How many it takes and how long there is for it. A whole town takes as many as
			-- are still standing in it.
			Goals = {
				Cars = { count = 2, seconds = 50 },
				Guns = { count = 3, seconds = 75 },
				Untouched = { count = 4, seconds = 50 },
				Flier = { count = 1, seconds = 50 },
				Wild = { count = 1, seconds = 75 },
				Missile = { count = 1, seconds = 50 },
				Town = { count = 0, seconds = 80 },
				TankLanding = { count = 1, seconds = 60 },
				Chain = { count = 10, seconds = 60 },
			},
			-- How near things have to be for a goal to be fair, in studs.
			CarReach = 160,
			GunReach = 420,
			BuildingReach = 260,
			FlierReach = 380,
			TankReach = 400,
			-- Seconds of walking to a wild place, at most.
			WildWalkSeconds = 40,
			-- A town is offered with this many buildings left.
			TownLeast = 3,
			TownMost = 12,
		},
	},

	StarterKaiju = {
		Id = "brontide",
		DisplayName = "Brontide",
		MaxHealth = 1000,
		WalkSpeed = 46,
		ChargeSpeed = 120,
		PrototypeScale = KAIJU_PROTOTYPE_SCALE,
		ShellReferenceScale = 4,
		-- Back and up far enough to see over its shoulders. From 130 studs and 16 up its own
		-- back filled the middle of the screen, and hid what it was breaking.
		CameraMinZoom = 96,
		CameraMaxZoom = 220,
		CameraFieldOfView = 67,
		CameraFocusHeight = 58,
		-- Far enough to look straight at a gunship overhead, or at its own feet.
		CameraPitchMinDegrees = -72,
		CameraPitchMaxDegrees = 68,
		CameraCollisionPadding = 1.5,
		CameraZoomStep = 6,
		MouseCameraSensitivity = 0.003,
		CameraShoulderOffset = 0,
		-- Further still while a city comes down near it, and a little on a rampage.
		CameraAweDistance = 150,
		CameraAweRise = 72,
		CameraAweRange = 1100,
		CameraRageShare = 0.3,
	},

	Prototype = {
		WorldName = "KaijuFeelLab",
		WallStructureId = "feel_lab_wall",
		WallMaxHealth = 2,
		Structures = {
			Warehouse = {
				Id = "north_warehouse",
				MaxHealth = 3,
				EnergyValue = 15,
			},
			Tower = {
				Id = "north_tower",
				MaxHealth = 4,
				EnergyValue = 25,
			},
			Substation = {
				Id = "harbour_substation",
				MaxHealth = 3,
				EnergyValue = 20,
			},
		},
	},
}

return table.freeze(Config)
