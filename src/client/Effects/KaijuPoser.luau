--!strict

-- Attack poses for a kaiju's visible body. Roblox's own animation drives the
-- hidden avatar underneath; this bends the shell on top of it at the waist, neck,
-- shoulders and elbows, carrying every plate, fin and claw along with its limb.
-- It works from the avatar's joints rather than part names, so any body fits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local Config = require(ReplicatedStorage.Shared.Config)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local WakeShot = require(ReplicatedStorage.Shared.WakeShot)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

-- Degrees. +X lifts an arm forward or tips the body back; +Z opens the arms.
-- Arms are written for the right side and mirrored for the left.
type Pose = {
	waist: Vector3,
	neck: Vector3,
	shoulder: Vector3,
	elbow: Vector3,
	wrist: Vector3,
	-- How far the left arm stays out of it, from 0 to 1. Below 0 it is the right arm.
	spare: number,
	-- Off its feet: how much of the height of its hips is gone, from 0 to 1, and how far
	-- the hips tip back (X), the thighs come forward (Y) and the knees bend (Z).
	drop: number,
	legs: Vector3,
}
type Key = { at: number, pose: Pose, ease: (alpha: number) -> number }
type Clip = { keys: { Key }, impactAt: number?, holdAt: number? }
type Limb = { part: BasePart, motors: { Motor6D } }
type Rig = {
	character: Model,
	scale: number,
	shell: Instance,
	limbs: { [string]: Limb },
	head: Motor6D?,
}

export type ClipName =
	"Smash"
	| "SmashRight"
	| "SmashLeft"
	| "SmashFinish"
	| "Slam"
	| "Charge"
	| "Beam"
	| "Quake"
	| "Roar"
	| "Wake"
	| "Clap"
	| "Whirl"
	| "Lift"
	| "Raise"
	| "Stars"
	| "TossLeft"
	| "TossRight"
	| "Grab"
	| "Hurl"
	| "Leap"
	| "Meteor"
	| "Thrown"
	| "FallBack"
	| "FallForward"
	| "Reel"
	| "BellowBrontide"
	| "BellowTecton"
	| "BellowMaelgrim"
	| "BellowPerigon"
	| "WinBrontide"
	| "WinTecton"
	| "WinMaelgrim"
	| "WinPerigon"

local KaijuPoser = {}
KaijuPoser.__index = KaijuPoser

local RENDER_STEP_PREFIX = "KaijuPose"
local LIMBS = {
	"UpperTorso",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LowerTorso",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local function pose(
	waist: Vector3,
	neck: Vector3,
	shoulder: Vector3,
	elbow: Vector3,
	wrist: Vector3?,
	spare: number?,
	drop: number?,
	legs: Vector3?
): Pose
	return table.freeze({
		spare = spare or 0,
		drop = drop or 0,
		legs = legs or Vector3.zero,
		waist = waist,
		neck = neck,
		shoulder = shoulder,
		elbow = elbow,
		wrist = wrist or Vector3.zero,
	})
end

local function easeIn(alpha: number): number
	return alpha * alpha * alpha
end
local function easeOut(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end
local function smooth(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

local v3 = Vector3.new
local REST = pose(Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero)

local combat = Config.Combat
local smashStrike = combat.SmashWindupSeconds + combat.SmashStrikeSeconds
local smashHold = smashStrike + combat.SmashImpactHoldSeconds
local quakeHold = combat.QuakeWindupSeconds + 0.42

local SMASH_UP = pose(v3(14, 0, 0), v3(6, 0, 0), v3(132, 0, 14), v3(30, 0, 0), v3(-16, 0, 0))
local SMASH_DOWN = pose(v3(-30, 0, 0), v3(20, 0, 0), v3(48, 0, -8), v3(6, 0, 0), v3(18, 0, 0))
local QUAKE_UP = pose(v3(22, 0, 0), v3(14, 0, 0), v3(138, 0, 16), v3(16, 0, 0), v3(-20, 0, 0))
local QUAKE_DOWN = pose(v3(-46, 0, 0), v3(34, 0, 0), v3(42, 0, 10), v3(0, 0, 0), v3(20, 0, 0))

local LIFTED = pose(v3(12, 0, 0), v3(8, 0, 0), v3(120, 0, 34), v3(34, 0, 0))
-- A car up on one fist, beside its head.
local CARRYING = pose(v3(5, -8, 0), v3(2, 6, 0), v3(150, 0, 16), v3(22, 0, 0), v3(-20, 0, 0), 0.9)
-- One shoulder, then the other: thrown from the waist, then back up for the next.
local function toss(side: number): Clip
	return {
		holdAt = 0.33,
		keys = {
			{
				at = 0.1,
				pose = pose(
					v3(-24, 34 * side, 0),
					v3(14, -20 * side, 0),
					v3(66, 0, 2),
					v3(4, 0, 0)
				),
				ease = easeOut,
			},
			{ at = 0.33, pose = LIFTED, ease = smooth },
			{ at = 0.8, pose = REST, ease = smooth },
		},
	}
end

-- One fist from over its shoulder, thrown from the waist. Lands when both together do.
local function punch(side: number): Clip
	local down = pose(
		v3(-34, 40 * side, 0),
		v3(22, -26 * side, 0),
		v3(56, 0, -18),
		v3(2, 0, 0),
		v3(18, 0, 0),
		0.8 * side
	)
	return {
		impactAt = combat.SmashWindupSeconds + combat.SmashStrikeSeconds * 0.72,
		keys = {
			{
				at = combat.SmashWindupSeconds,
				pose = pose(
					v3(12, -36 * side, 0),
					v3(6, 24 * side, 0),
					v3(142, 0, 24),
					v3(44, 0, 0),
					v3(-18, 0, 0),
					0.75 * side
				),
				ease = easeOut,
			},
			{ at = smashStrike, pose = down, ease = easeIn },
			{ at = smashHold, pose = down, ease = smooth },
			{ at = smashHold + combat.SmashRecoverySeconds, pose = REST, ease = smooth },
		},
	}
end

-- Both fists and all its weight, down on one knee.
local HAMMER_UP = pose(v3(26, 0, 0), v3(14, 0, 0), v3(152, 0, 12), v3(34, 0, 0), v3(-24, 0, 0))
local HAMMER_DOWN = pose(
	v3(-46, 0, 0),
	v3(34, 0, 0),
	v3(44, 0, -8),
	v3(0, 0, 0),
	v3(20, 0, 0),
	0,
	0.2,
	v3(-12, 44, -66)
)

-- On its backside with its legs out in front, propped on its arms.
local function sitting(shake: number): Pose
	return pose(
		v3(-6, shake * 0.4, 0),
		v3(-8, shake, 0),
		v3(-52, 0, 30),
		v3(8, 0, 0),
		nil,
		nil,
		0.66,
		v3(20, 74, -14)
	)
end
-- On its hands and knees.
local function kneeling(shake: number): Pose
	return pose(
		v3(-30, shake * 0.4, 0),
		v3(8, shake, 0),
		v3(96, 0, 12),
		v3(6, 0, 0),
		nil,
		nil,
		0.46,
		v3(-34, 40, -96)
	)
end
local GETTING_UP =
	pose(v3(-24, 0, 0), v3(14, 0, 0), v3(24, 0, 14), v3(20, 0, 0), nil, nil, 0.28, v3(-10, 56, -80))
-- The same place on the ground, with its head hanging.
local ASLEEP =
	pose(v3(-30, 0, 0), v3(-26, 0, 0), v3(96, 0, 12), v3(6, 0, 0), nil, nil, 0.46, v3(-34, 40, -96))
-- Reels, goes down with a thud, shakes its head clear and gets up.
local function fall(reel: Pose, down: (shake: number) -> Pose, up: Pose): Clip
	local seconds = WeakSpotContract.FallSeconds
	return {
		impactAt = 0.5,
		keys = {
			{ at = 0.16, pose = reel, ease = easeOut },
			{ at = 0.5, pose = down(0), ease = easeIn },
			{ at = 0.95, pose = down(-26), ease = smooth },
			{ at = 1.25, pose = down(26), ease = smooth },
			{ at = 1.55, pose = down(-12), ease = smooth },
			{ at = seconds - 0.45, pose = up, ease = smooth },
			{ at = seconds, pose = REST, ease = smooth },
		},
	}
end

-- A roar of its own: draws its breath, throws its head up and lets go of all of it, with the
-- whole of it shaking one way and the other. Its legs are left to walk with.
local function bellow(breath: Pose, out: Pose, shake: Vector3, seconds: number): Clip
	local keys: { Key } = {
		{ at = 0.3, pose = breath, ease = smooth },
		{ at = 0.55, pose = out, ease = easeOut },
	}
	local beats = math.floor(seconds / 0.24)
	for beat = 1, beats do
		local side = (if beat % 2 == 0 then -1 else 1) * (1 - 0.5 * beat / beats)
		table.insert(keys, {
			at = 0.55 + seconds * beat / beats,
			pose = pose(
				out.waist + shake * side * 0.4,
				out.neck + shake * side,
				out.shoulder,
				out.elbow,
				out.wrist
			),
			ease = smooth,
		})
	end
	table.insert(keys, { at = 1.05 + seconds, pose = REST, ease = smooth })
	return { keys = keys }
end
local BREATH = pose(v3(-14, 0, 0), v3(-10, 0, 0), v3(16, 0, 8), v3(40, 0, 0))
local STOOP = pose(v3(-24, 0, 0), v3(-4, 0, 0), v3(30, 0, 6), v3(56, 0, 0))
-- Brontide throws its chest out and its arms back.
local PROUD = pose(v3(18, 0, 0), v3(24, 0, 0), v3(-30, 0, 56), v3(38, 0, 0))
local PROUDER = pose(v3(20, 0, 0), v3(26, 0, 0), v3(116, 0, 58), v3(30, 0, 0))
-- Tecton leans into it with both fists up, like a bull.
local BULLISH = pose(v3(-12, 0, 0), v3(34, 0, 0), v3(58, 0, 46), v3(84, 0, 0))
local BEATING = pose(v3(8, 0, 0), v3(26, 0, 0), v3(138, 0, 34), v3(48, 0, 0))
-- Maelgrim sings, and sways to it with its arms trailing.
local SWAYING = pose(v3(12, 0, 0), v3(20, 0, 0), v3(34, 0, 72), v3(20, 0, 0), v3(-28, 0, 0))
local CROWNED = pose(v3(16, 0, 0), v3(24, 0, 0), v3(96, 0, 78), v3(16, 0, 0), v3(-34, 0, 0))
-- Perigon hardly moves: palms up, and a hum that goes on and on.
local CALLING = pose(v3(6, 0, 0), v3(14, 0, 0), v3(54, 0, 44), v3(48, 0, 0), v3(-46, 0, 0))
local OPENED = pose(v3(10, 0, 0), v3(18, 0, 0), v3(112, 0, 66), v3(24, 0, 0), v3(-46, 0, 0))

local CLIPS: { [string]: Clip } = {
	-- Something has driven into it: knocked back on its heels, and it shakes that off.
	Reel = {
		keys = {
			{
				at = 0.14,
				pose = pose(
					v3(34, 14, 0),
					v3(26, 0, 0),
					v3(72, 0, 66),
					v3(26, 0, 0),
					nil,
					nil,
					0.08
				),
				ease = easeOut,
			},
			{
				at = 0.55,
				pose = pose(
					v3(-26, -12, 0),
					v3(18, -20, 0),
					v3(34, 0, 34),
					v3(30, 0, 0),
					nil,
					nil,
					0.12
				),
				ease = smooth,
			},
			{
				at = 0.9,
				pose = pose(v3(8, 6, 0), v3(-4, 18, 0), v3(20, 0, 22), v3(18, 0, 0)),
				ease = smooth,
			},
			{ at = RamRules.StaggerSeconds, pose = REST, ease = smooth },
		},
	},
	BellowBrontide = bellow(BREATH, PROUD, v3(4, 9, 0), 1.4),
	WinBrontide = bellow(BREATH, PROUDER, v3(4, 11, 0), 2.4),
	BellowTecton = bellow(STOOP, BULLISH, v3(9, 5, 0), 1.3),
	WinTecton = bellow(STOOP, BEATING, v3(10, 6, 0), 2.3),
	BellowMaelgrim = bellow(BREATH, SWAYING, v3(0, 22, 0), 1.7),
	WinMaelgrim = bellow(BREATH, CROWNED, v3(0, 26, 0), 2.7),
	BellowPerigon = bellow(STOOP, CALLING, v3(2, 0, 0), 2),
	WinPerigon = bellow(STOOP, OPENED, v3(3, 0, 0), 3),
	FallBack = fall(
		pose(v3(32, 0, 0), v3(20, 0, 0), v3(84, 0, 70), v3(24, 0, 0), nil, nil, 0.08),
		sitting,
		pose(
			v3(-30, 0, 0),
			v3(16, 0, 0),
			v3(20, 0, 16),
			v3(20, 0, 0),
			nil,
			nil,
			0.3,
			v3(-14, 62, -84)
		)
	),
	FallForward = fall(
		pose(v3(-34, 0, 0), v3(26, 0, 0), v3(-30, 0, 60), v3(20, 0, 0), nil, nil, 0.08),
		kneeling,
		GETTING_UP
	),
	Smash = {
		impactAt = combat.SmashWindupSeconds + combat.SmashStrikeSeconds * 0.72,
		keys = {
			{ at = combat.SmashWindupSeconds, pose = SMASH_UP, ease = easeOut },
			{ at = smashStrike, pose = SMASH_DOWN, ease = easeIn },
			{ at = smashHold, pose = SMASH_DOWN, ease = smooth },
			{ at = smashHold + combat.SmashRecoverySeconds, pose = REST, ease = smooth },
		},
	},
	SmashRight = punch(1),
	SmashLeft = punch(-1),
	SmashFinish = {
		impactAt = combat.SmashWindupSeconds + combat.SmashStrikeSeconds * 0.72,
		keys = {
			{ at = combat.SmashWindupSeconds, pose = HAMMER_UP, ease = easeOut },
			{ at = smashStrike, pose = HAMMER_DOWN, ease = easeIn },
			{ at = smashHold + 0.16, pose = HAMMER_DOWN, ease = smooth },
			{ at = smashHold + 0.62, pose = REST, ease = smooth },
		},
	},
	-- Fists over its head for as long as it falls, then into the ground with everything.
	Slam = {
		holdAt = 0.2,
		keys = {
			{ at = 0.16, pose = HAMMER_UP, ease = easeOut },
			{ at = 0.2, pose = HAMMER_UP, ease = smooth },
			{ at = 0.27, pose = HAMMER_DOWN, ease = easeIn },
			{ at = 0.56, pose = HAMMER_DOWN, ease = smooth },
			{ at = 1.05, pose = REST, ease = smooth },
		},
	},
	-- Head down, arms swept back, shoulders first.
	Charge = {
		keys = {
			{
				at = 0.12,
				pose = pose(v3(-40, 0, 0), v3(34, 0, 0), v3(-34, 0, 24), v3(26, 0, 0)),
				ease = easeOut,
			},
			{
				at = combat.ChargeDurationSeconds,
				pose = pose(v3(-44, 0, 0), v3(38, 0, 0), v3(-42, 0, 28), v3(20, 0, 0)),
				ease = smooth,
			},
			{ at = combat.ChargeDurationSeconds + 0.35, pose = REST, ease = smooth },
		},
	},
	-- Sinks and rears back as the beam gathers, is thrown forward as it lets go, then
	-- braces against it until told to stop.
	Beam = {
		holdAt = combat.BeamWindupSeconds + 0.3,
		keys = {
			{
				at = combat.BeamWindupSeconds * 0.8,
				pose = pose(v3(20, 0, 0), v3(16, 0, 0), v3(-34, 0, 26), v3(48, 0, 0)),
				ease = easeOut,
			},
			{
				at = combat.BeamWindupSeconds + 0.09,
				pose = pose(v3(-24, 0, 0), v3(18, 0, 0), v3(-30, 0, 52), v3(64, 0, 0)),
				ease = easeIn,
			},
			{
				at = combat.BeamWindupSeconds + 0.3,
				pose = pose(v3(-13, 0, 0), v3(10, 0, 0), v3(-26, 0, 46), v3(56, 0, 0)),
				ease = smooth,
			},
			{
				at = combat.BeamWindupSeconds + 0.6,
				pose = pose(v3(-20, 0, 0), v3(2, 0, 0), v3(8, 0, 14), v3(18, 0, 0)),
				ease = smooth,
			},
			{ at = combat.BeamWindupSeconds + 1.05, pose = REST, ease = smooth },
		},
	},
	-- Arms flung wide, then brought together in front.
	Clap = {
		impactAt = combat.ClapWindupSeconds,
		keys = {
			{
				at = combat.ClapWindupSeconds - 0.12,
				pose = pose(v3(16, 0, 0), v3(10, 0, 0), v3(78, 0, 74), v3(12, 0, 0)),
				ease = easeOut,
			},
			{
				at = combat.ClapWindupSeconds,
				pose = pose(v3(-20, 0, 0), v3(16, 0, 0), v3(88, 0, -24), v3(10, 0, 0)),
				ease = easeIn,
			},
			{
				at = combat.ClapWindupSeconds + 0.26,
				pose = pose(v3(-22, 0, 0), v3(18, 0, 0), v3(86, 0, -20), v3(10, 0, 0)),
				ease = smooth,
			},
			{ at = combat.ClapWindupSeconds + 0.7, pose = REST, ease = smooth },
		},
	},
	-- Winds both arms up round its head, then throws the water down and leans on it.
	Whirl = {
		impactAt = combat.WhirlpoolWindupSeconds,
		keys = {
			{
				at = combat.WhirlpoolWindupSeconds * 0.45,
				pose = pose(v3(14, 38, 0), v3(12, -20, 0), v3(104, 0, 52), v3(40, 0, 0)),
				ease = easeOut,
			},
			{
				at = combat.WhirlpoolWindupSeconds,
				pose = pose(
					v3(-22, -30, 0),
					v3(16, 16, 0),
					v3(74, 0, 8),
					v3(6, 0, 0),
					v3(24, 0, 0)
				),
				ease = easeIn,
			},
			{
				at = combat.WhirlpoolWindupSeconds + 0.7,
				pose = pose(
					v3(-16, -8, 0),
					v3(12, 4, 0),
					v3(66, 0, 18),
					v3(12, 0, 0),
					v3(18, 0, 0)
				),
				ease = smooth,
			},
			{ at = combat.WhirlpoolWindupSeconds + 1.3, pose = REST, ease = smooth },
		},
	},
	-- Palms up from its knees to over its head, trembling with the weight, then
	-- everything thrown at the ground.
	Lift = {
		impactAt = LiftRules.Whole,
		keys = {
			{
				at = combat.LiftWindupSeconds,
				pose = pose(
					v3(-34, 0, 0),
					v3(26, 0, 0),
					v3(18, 0, 40),
					v3(46, 0, 0),
					v3(-30, 0, 0)
				),
				ease = easeOut,
			},
			{
				at = combat.LiftWindupSeconds + 0.75,
				pose = pose(
					v3(18, 0, 0),
					v3(20, 0, 0),
					v3(118, 0, 62),
					v3(34, 0, 0),
					v3(-34, 0, 0)
				),
				ease = smooth,
			},
			{
				at = LiftRules.Whole - LiftRules.DropSeconds,
				pose = pose(
					v3(24, 0, 0),
					v3(26, 0, 0),
					v3(136, 0, 50),
					v3(26, 0, 0),
					v3(-34, 0, 0)
				),
				ease = smooth,
			},
			{ at = LiftRules.Whole, pose = QUAKE_DOWN, ease = easeIn },
			{ at = LiftRules.Whole + 0.3, pose = QUAKE_DOWN, ease = smooth },
			{ at = LiftRules.Whole + 0.8, pose = REST, ease = smooth },
		},
	},
	-- Digs both hands in and hauls the street up with them, then holds it there.
	Raise = {
		holdAt = combat.BarrageWindupSeconds,
		keys = {
			{
				at = combat.BarrageWindupSeconds * 0.4,
				pose = pose(v3(-44, 0, 0), v3(30, 0, 0), v3(46, 0, 6), v3(8, 0, 0)),
				ease = easeOut,
			},
			{ at = combat.BarrageWindupSeconds, pose = LIFTED, ease = smooth },
			{ at = combat.BarrageWindupSeconds + 0.6, pose = REST, ease = smooth },
		},
	},
	-- Perigon opens both arms to the sky and looks up into it. The stars do the rest.
	Stars = {
		holdAt = VolleyRules.Stars.windup,
		keys = {
			{
				at = VolleyRules.Stars.windup * 0.45,
				pose = pose(
					v3(-22, 0, 0),
					v3(24, 0, 0),
					v3(24, 0, 20),
					v3(58, 0, 0),
					v3(-24, 0, 0),
					nil,
					0.5
				),
				ease = easeOut,
			},
			{
				at = VolleyRules.Stars.windup,
				-- Any further back and its own player sees nothing but chin.
				pose = pose(v3(5, 0, 0), v3(8, 0, 0), v3(104, 0, 74), v3(22, 0, 0), v3(-46, 0, 0)),
				ease = smooth,
			},
			{ at = VolleyRules.Stars.windup + 0.6, pose = REST, ease = smooth },
		},
	},
	TossLeft = toss(-1),
	-- Stoops for a car and brings it up in one hand, then carries it like that.
	Grab = {
		holdAt = CarryRules.LiftSeconds,
		keys = {
			{
				at = CarryRules.LiftSeconds * 0.38,
				pose = pose(v3(-50, 26, 0), v3(32, -14, 0), v3(62, 0, 4), v3(4, 0, 0), nil, 0.6),
				ease = easeOut,
			},
			{ at = CarryRules.LiftSeconds, pose = CARRYING, ease = smooth },
			{ at = CarryRules.LiftSeconds + 0.4, pose = REST, ease = smooth },
		},
	},
	-- Off it goes, with everything from the waist up.
	Hurl = {
		keys = {
			{
				at = 0.07,
				pose = pose(v3(18, -26, 0), v3(8, 18, 0), v3(164, 0, 18), v3(40, 0, 0), nil, 0.7),
				ease = easeOut,
			},
			{
				at = 0.2,
				pose = pose(v3(-32, 36, 0), v3(20, -22, 0), v3(62, 0, 0), v3(2, 0, 0), nil, 0.9),
				ease = easeIn,
			},
			{
				at = 0.36,
				pose = pose(v3(-30, 34, 0), v3(18, -20, 0), v3(50, 0, 4), v3(4, 0, 0), nil, 0.9),
				ease = smooth,
			},
			{ at = 0.8, pose = REST, ease = smooth },
		},
	},
	-- Sinks, throws its arms up, hangs like that, and folds as its feet hit the street.
	-- Meteor Leap: right down, a spring with its arms flung back, and fists first to earth.
	Meteor = {
		holdAt = MoonRules.LeapWindup + 0.4,
		keys = {
			{
				at = MoonRules.LeapWindup * 0.6,
				pose = pose(v3(-38, 0, 0), v3(30, 0, 0), v3(-58, 0, 20), v3(18, 0, 0)),
				ease = easeOut,
			},
			{
				at = MoonRules.LeapWindup,
				pose = pose(v3(-42, 0, 0), v3(34, 0, 0), v3(-64, 0, 22), v3(18, 0, 0)),
				ease = smooth,
			},
			{
				at = MoonRules.LeapWindup + 0.4,
				pose = pose(v3(14, 0, 0), v3(-8, 0, 0), v3(140, 0, 34), v3(36, 0, 0)),
				ease = easeOut,
			},
			{
				at = MoonRules.LeapWindup + 0.5,
				pose = pose(v3(-44, 0, 0), v3(30, 0, 0), v3(42, 0, 22), v3(10, 0, 0)),
				ease = easeIn,
			},
			{ at = MoonRules.LeapWindup + 1.2, pose = REST, ease = smooth },
		},
	},
	Leap = {
		holdAt = 0.32,
		keys = {
			{
				at = LeapRules.CrouchSeconds,
				pose = pose(v3(-26, 0, 0), v3(22, 0, 0), v3(-34, 0, 16), v3(26, 0, 0)),
				ease = easeOut,
			},
			{
				at = 0.32,
				pose = pose(v3(10, 0, 0), v3(2, 0, 0), v3(92, 0, 46), v3(30, 0, 0)),
				ease = easeOut,
			},
			{
				at = 0.42,
				pose = pose(v3(-28, 0, 0), v3(20, 0, 0), v3(24, 0, 34), v3(22, 0, 0)),
				ease = easeOut,
			},
			{ at = 0.9, pose = REST, ease = smooth },
		},
	},
	-- Blown off its feet: bent over backwards, arms anywhere, then down in a heap.
	Thrown = {
		holdAt = 0.34,
		keys = {
			{
				at = 0.12,
				pose = pose(v3(46, 18, 0), v3(30, 0, 0), v3(60, 0, 84), v3(20, 0, 0)),
				ease = easeOut,
			},
			{
				at = 0.34,
				pose = pose(v3(34, -22, 0), v3(38, 12, 0), v3(128, 0, 62), v3(44, 0, 0)),
				ease = smooth,
			},
			{
				at = 0.46,
				pose = pose(v3(-52, 0, 0), v3(30, 0, 0), v3(40, 0, 30), v3(18, 0, 0)),
				ease = easeOut,
			},
			{
				at = 0.95,
				pose = pose(v3(-44, 0, 0), v3(26, 0, 0), v3(34, 0, 26), v3(16, 0, 0)),
				ease = smooth,
			},
			{ at = 1.5, pose = REST, ease = smooth },
		},
	},
	TossRight = toss(1),
	Quake = {
		impactAt = combat.QuakeWindupSeconds,
		keys = {
			{ at = combat.QuakeWindupSeconds - 0.14, pose = QUAKE_UP, ease = easeOut },
			{ at = combat.QuakeWindupSeconds, pose = QUAKE_DOWN, ease = easeIn },
			{ at = quakeHold, pose = QUAKE_DOWN, ease = smooth },
			{ at = quakeHold + 0.5, pose = REST, ease = smooth },
		},
	},
	-- Asleep on its hands and knees until told to get up. The roar takes over from there.
	Wake = {
		holdAt = 0.05,
		keys = {
			{ at = 0.02, pose = ASLEEP, ease = smooth },
			{ at = 0.05, pose = ASLEEP, ease = smooth },
			{ at = 0.05 + WakeShot.RiseSeconds, pose = GETTING_UP, ease = smooth },
			{ at = 0.45 + WakeShot.RiseSeconds, pose = REST, ease = smooth },
		},
	},
	Roar = {
		keys = {
			{
				at = 0.3,
				pose = pose(v3(-8, 0, 0), v3(-6, 0, 0), v3(-10, 0, 10), v3(20, 0, 0)),
				ease = smooth,
			},
			{
				at = 0.62,
				pose = pose(v3(18, 0, 0), v3(24, 0, 0), v3(-20, 0, 46), v3(46, 0, 0)),
				ease = easeOut,
			},
			{
				at = 1.7,
				pose = pose(v3(14, 0, 0), v3(26, 0, 0), v3(-16, 0, 42), v3(40, 0, 0)),
				ease = smooth,
			},
			{ at = 2.2, pose = REST, ease = smooth },
		},
	},
}

local function blend(from: Pose, to: Pose, alpha: number): Pose
	return {
		spare = from.spare + (to.spare - from.spare) * alpha,
		drop = from.drop + (to.drop - from.drop) * alpha,
		legs = from.legs:Lerp(to.legs, alpha),
		waist = from.waist:Lerp(to.waist, alpha),
		neck = from.neck:Lerp(to.neck, alpha),
		shoulder = from.shoulder:Lerp(to.shoulder, alpha),
		elbow = from.elbow:Lerp(to.elbow, alpha),
		wrist = from.wrist:Lerp(to.wrist, alpha),
	}
end

local function turn(degrees: Vector3, side: number): CFrame
	return CFrame.Angles(
		math.rad(degrees.X),
		math.rad(degrees.Y) * side,
		math.rad(degrees.Z) * side
	)
end

-- A rotation about a point given in a part's own space.
local function about(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

-- Every shell motor's rest offset, remembered from before it was first posed, and how
-- big the kaiju was then: it grows, and what is remembered has to grow with it.
type Rest = { offset: CFrame, scale: number }
local restOffsets = setmetatable({} :: { [Motor6D]: Rest }, { __mode = "k" })

local function restOf(motor: Motor6D, scale: number): CFrame
	local rest = restOffsets[motor]
	return if rest.scale == scale
		then rest.offset
		else rest.offset.Rotation + rest.offset.Position * (scale / rest.scale)
end

local function findRig(character: Model): Rig?
	local shell = character:FindFirstChild(KaijuRoster.ShellName)
	if not shell then
		return nil
	end
	local scale = character:GetScale()
	local limbs = {} :: { [string]: Limb }
	local byPart = {} :: { [Instance]: Limb }
	for _, name in LIMBS do
		local part = character:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			return nil
		end
		local limb: Limb = { part = part, motors = {} }
		limbs[name] = limb
		byPart[part] = limb
	end
	local head: Motor6D? = nil
	for _, descendant in shell:GetDescendants() do
		if not descendant:IsA("Motor6D") then
			continue
		end
		if descendant.Name == "HeadAimMotor" then
			head = descendant
		else
			local limb = if descendant.Part0 then byPart[descendant.Part0] else nil
			if limb then
				if not restOffsets[descendant] then
					restOffsets[descendant] = { offset = descendant.C0, scale = scale }
				end
				table.insert(limb.motors, descendant)
			end
		end
	end
	return { character = character, scale = scale, shell = shell, limbs = limbs, head = head }
end

-- Everything back where it hangs when it is not posed.
local function settle(rig: Rig)
	for _, limb in rig.limbs do
		for _, motor in limb.motors do
			if motor.Parent then
				motor.C0 = restOf(motor, rig.character:GetScale())
			end
		end
	end
	if rig.head then
		rig.head.C1 = CFrame.identity
	end
end

local instanceCount = 0

function KaijuPoser.new()
	local self = setmetatable({}, KaijuPoser)
	instanceCount += 1
	self._stepName = `{RENDER_STEP_PREFIX}{instanceCount}`
	self._rig = nil :: Rig?
	self._clip = nil :: Clip?
	self._from = REST
	self._current = REST
	self._elapsed = 0
	self._pace = 1
	self._holding = false
	self._onImpact = nil :: (() -> ())?
	self._wasLow = false
	return self
end

function KaijuPoser:_apply(rig: Rig, current: Pose)
	local function move(name: string, posed: CFrame)
		local limb = rig.limbs[name]
		local shift = limb.part.CFrame:ToObjectSpace(posed)
		for _, motor in limb.motors do
			motor.C0 = shift * restOf(motor, rig.scale)
		end
	end
	local function frame(name: string): CFrame
		return rig.limbs[name].part.CFrame
	end
	local function joint(name: string, height: number): Vector3
		return Vector3.new(0, rig.limbs[name].part.Size.Y * height, 0)
	end
	local function carried(posedParent: CFrame, parent: string, child: string): CFrame
		return posedParent * frame(parent):ToObjectSpace(frame(child))
	end

	-- Down from the hips, with the legs folding under or out in front of it.
	local chest = frame("UpperTorso")
	local isLow = current.drop > 0 or current.legs ~= Vector3.zero
	if isLow or self._wasLow then
		self._wasLow = isLow
		local function lowest(name: string): number
			return frame(name).Position.Y - rig.limbs[name].part.Size.Y / 2
		end
		local hips = frame("LowerTorso")
		local ground = math.min(lowest("LeftFoot"), lowest("RightFoot"))
		local sunk = current.drop * math.max(0, hips.Position.Y - ground)
		local lean, thigh, knee = current.legs.X, current.legs.Y, current.legs.Z
		local low = CFrame.new(0, -sunk, 0) * hips * turn(v3(lean, 0, 0), 1)
		move("LowerTorso", low)
		chest = carried(low, "LowerTorso", "UpperTorso")
		for _, side in { "Left", "Right" } do
			local sign = if side == "Left" then -1 else 1
			local upperName, lowerName, footName = `{side}UpperLeg`, `{side}LowerLeg`, `{side}Foot`
			-- The thighs are measured from where they hang, not from the tipped hips.
			local upper = carried(low, "LowerTorso", upperName)
				* about(
					joint(upperName, 0.45),
					turn(v3(thigh - lean, 0, math.abs(thigh) * 0.12), sign)
				)
			move(upperName, upper)
			local lower = carried(upper, upperName, lowerName)
				* about(joint(lowerName, 0.45), turn(v3(knee, 0, 0), sign))
			move(lowerName, lower)
			move(footName, carried(lower, lowerName, footName))
		end
	end

	local torso = chest * about(joint("UpperTorso", -0.5), turn(current.waist, 1))
	move("UpperTorso", torso)

	local headMotor = rig.head
	if headMotor then
		local head = carried(torso, "UpperTorso", "Head")
			* about(joint("Head", -0.5), turn(current.neck, 1))
		-- The aim controller owns this motor's C0, so the pose goes in C1.
		local shift = frame("Head"):ToObjectSpace(head)
		local aim = headMotor.C0
		headMotor.C1 = (aim:Inverse() * shift * aim):Inverse()
	end

	for _, side in { "Left", "Right" } do
		local sign = if side == "Left" then -1 else 1
		local share = 1 - math.max(0, if side == "Left" then current.spare else -current.spare)
		local upperName, lowerName, handName = `{side}UpperArm`, `{side}LowerArm`, `{side}Hand`
		local upper = carried(torso, "UpperTorso", upperName)
			* about(joint(upperName, 0.4), turn(current.shoulder * share, sign))
		move(upperName, upper)
		local lower = carried(upper, upperName, lowerName)
			* about(joint(lowerName, 0.45), turn(current.elbow * share, sign))
		move(lowerName, lower)
		local hand = carried(lower, lowerName, handName)
			* about(joint(handName, 0.5), turn(current.wrist * share, sign))
		move(handName, hand)
	end
end

function KaijuPoser:_sample(clip: Clip, elapsed: number): (Pose, boolean)
	local from, startedAt = self._from, 0
	for _, key in clip.keys do
		if elapsed < key.at then
			local alpha = math.clamp((elapsed - startedAt) / (key.at - startedAt), 0, 1)
			return blend(from, key.pose, key.ease(alpha)), false
		end
		from, startedAt = key.pose, key.at
	end
	return REST, true
end

function KaijuPoser:_step(dt: number)
	local rig, clip = self._rig, self._clip
	if rig and rig.shell.Parent and rig.scale ~= rig.character:GetScale() then
		-- It evolved in the middle of this. The new body carries on from here: a blow
		-- that has been swung still lands. What it carried, the server takes from it.
		settle(rig)
		rig = findRig(rig.character)
		self._rig = rig
	end
	if not rig or not clip or not rig.shell.Parent or not rig.character.Parent then
		self:Reset()
		return
	end
	self._elapsed += dt * self._pace
	if self._holding and clip.holdAt then
		self._elapsed = math.min(self._elapsed, clip.holdAt - 0.0001)
	end
	local impactAt = clip.impactAt
	if impactAt and self._elapsed >= impactAt then
		local onImpact = self._onImpact
		self._onImpact = nil
		if onImpact then
			onImpact()
		end
		-- The callback may have started something else.
		if self._clip ~= clip or self._rig ~= rig then
			return
		end
	end
	local current, finished = self:_sample(clip, self._elapsed)
	if finished then
		self:Reset()
		return
	end
	self._current = current
	self:_apply(rig, current)
end

-- Returns false, and runs the impact at once, if this body cannot be posed. `pace` is how
-- many times as fast as usual it goes.
function KaijuPoser:Play(
	character: Model,
	clipName: ClipName,
	onImpact: (() -> ())?,
	pace: number?
): boolean
	local rig = self._rig
	if
		not rig
		or rig.character ~= character
		or not rig.shell.Parent
		-- It has evolved: bigger, and with pieces that were not there before.
		or rig.scale ~= character:GetScale()
	then
		self:Reset()
		rig = findRig(character)
	end
	if not rig then
		if onImpact then
			onImpact()
		end
		return false
	end
	local clip = CLIPS[clipName]
	-- Start from wherever the last pose had got to, so blows flow together.
	self._from = self._current
	self._rig = rig
	self._clip = clip
	self._elapsed = 0
	self._pace = pace or 1
	self._holding = clip.holdAt ~= nil
	self._onImpact = onImpact
	character:SetAttribute("ClientPose", clipName)
	RunService:UnbindFromRenderStep(self._stepName)
	-- After the aim controller has turned the head for this frame.
	RunService:BindToRenderStep(self._stepName, Enum.RenderPriority.Camera.Value + 6, function(dt)
		self:_step(dt)
	end)
	return true
end

-- The pose for one blow of a row of them, as the server names it.
function KaijuPoser.Blow(blow: any): ClipName
	return if blow == "Right"
		then "SmashRight"
		elseif blow == "Left" then "SmashLeft"
		elseif blow == "Finish" then "SmashFinish"
		else "Smash"
end

local BELLOWS: { [string]: string } =
	{ brontide = "Brontide", tecton = "Tecton", maelgrim = "Maelgrim", perigon = "Perigon" }

-- How this one roars when its player tells it to, and when it has just beaten something.
function KaijuPoser.Bellow(kindId: string, isVictory: boolean): ClipName
	local name = BELLOWS[kindId] or "Brontide"
	return (if isVictory then `Win{name}` else `Bellow{name}`) :: any
end

-- Lets a held pose, such as the beam, finish.
function KaijuPoser:Release()
	self._holding = false
end

function KaijuPoser:Reset()
	RunService:UnbindFromRenderStep(self._stepName)
	local rig = self._rig
	if rig then
		settle(rig)
		if rig.character.Parent then
			rig.character:SetAttribute("ClientPose", nil)
		end
	end
	self._rig = nil
	self._clip = nil
	self._onImpact = nil
	self._holding = false
	self._current = REST
	self._from = REST
end

function KaijuPoser:Destroy()
	self:Reset()
end

return KaijuPoser
