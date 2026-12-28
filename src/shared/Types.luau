--!strict

local FinishRules = require(script.Parent.FinishRules)
local RoundTally = require(script.Parent.RoundTally)
local RunRules = require(script.Parent.RunRules)
local VoteRules = require(script.Parent.VoteRules)

export type RoundPhase = "Waiting" | "Countdown" | "Active" | "Results"
export type RoundStage = "Mobilization" | "Siege"
export type WinnerTeam = "Kaiju" | "Defenders" | "None"
export type DestructionState = "Intact" | "Damaged" | "Collapsed"
export type PlayerRole = "Kaiju" | "Human" | "Spectator"
export type DamageAttackType = "Smash" | "Charge" | "Beam"

export type StructureDamageContext = {
	attackType: DamageAttackType,
	position: Vector3,
	normal: Vector3?,
	-- A plain blow of the fist, which a core or a power station stands up to best.
	isPlain: boolean?,
	-- Walked through on a rampage or blown up by what stood next to it. It counts, but it
	-- feeds nobody.
	isWaste: boolean?,
	-- However tall it is, it goes straight down and not over (TimberService).
	fallsStraight: boolean?,
	-- What it goes down as if it is the end of the last city (FinishRules).
	by: string?,
	-- What a falling building does to the ones beside it (CityCoreService).
	isRipple: boolean?,
}

-- A power station that still stands, and so holds up its city's shield.
-- Locked while the kaiju has not evolved: nothing it does gets through.
export type PowerSnapshot = {
	position: Vector3,
	health: number,
	maxHealth: number,
	locked: boolean,
}

export type CoreSnapshot = {
	cityId: string,
	displayName: string,
	coreId: string,
	coreDisplayName: string,
	perk: string,
	ownerUserId: number,
	state: string,
	health: number,
	maxHealth: number,
	position: Vector3?,
	-- Nil once the station is down, and with it the shield.
	power: PowerSnapshot?,
	-- Server time from which this city can be repaired again.
	repairReadyAt: number?,
	-- In Total Destruction: whether anything damaged still stands.
	mendable: boolean?,
	-- Server time at which it was lost.
	fellAt: number?,
}

export type RoundSnapshot = {
	phase: RoundPhase,
	serverNow: number,
	endsAt: number?,
	sequence: number,
	roundNumber: number?,
	stage: RoundStage?,
	winnerTeam: WinnerTeam?,
	winReason: string?,
	-- In the results: nobody won it before the time was up.
	isTimeUp: boolean?,
	-- And the last blow, if there was one.
	finish: FinishRules.Finish?,
	kaijuUserId: number?,
	kaijuName: string?,
	-- Which kaiju it is, as opposed to who is playing it.
	kaijuKind: string?,
	kaijuHealth: number?,
	kaijuMaxHealth: number?,
	isSoloAiCity: boolean?,
	mapId: string?,
	-- In a countdown: whether the sides have been drawn yet, or players are still
	-- joining in, and who asked to be the kaiju.
	drawn: boolean?,
	diceCandidates: { string }?,
	-- How the map and the mode were chosen, once they are.
	vote: { map: VoteRules.Result, mode: VoteRules.Result, fill: VoteRules.Result }?,
	assignedCities: { [string]: string }?,
	coreSnapshots: { CoreSnapshot }?,
	-- In the results: what whoever this is sent to did, if they played to the end, and who
	-- was the best of each side.
	card: RoundTally.Card?,
	stars: RoundTally.Stars?,
	-- And how far the run is with it, and what comes next.
	run: RunRules.View?,
	-- They walked out of it, so there is nothing to show them.
	hasQuit: boolean?,
	-- Something to add under the result.
	notice: string?,
}

export type PlayerSettingsPayload = {
	-- What somebody chose in the lobby, or that they would rather stay there.
	play: {
		map: string?,
		mode: string?,
		fill: string?,
		side: string,
		kaiju: string?,
		city: string?,
		swap: boolean?,
	}?,
	-- What they have just voted for, while they are still answering the rest.
	vote: { map: string?, mode: string?, fill: string? }?,
	sitOut: boolean?,
	-- They have played on another day (RunBook.Claim).
	knowsGame: boolean?,
	-- They have put the card of the last round away.
	done: boolean?,
	-- Out of the battle and back to the lobby.
	leave: boolean?,
	-- Whether the chooser is open, and whether the tutorial is.
	choosing: boolean?,
	reading: boolean?,
}

export type AbilityRequest = {
	abilityId: string,
	sequence: number,
	aimDirection: Vector3?,
	aimPoint: Vector3?,
	-- What a kaiju's sights have hold of (LockRules).
	locks: { Model }?,
}

export type AbilityResult = {
	accepted: boolean,
	abilityId: string,
	sequence: number,
	hitCount: number,
	reason: string?,
	effectOrigin: Vector3?,
	effectTarget: Vector3?,
	effectVelocity: Vector3?,
	effectSeconds: number?,
	-- What a rock or a car follows on its way, and where that was going.
	effectLock: Model?,
	effectLead: Vector3?,
	-- Which weapon a commander's shot came from, and where it jumped on to from there.
	weapon: string?,
	effectChain: { Vector3 }?,
}

export type DestructionEvent = {
	structureId: string,
	state: DestructionState,
	stateSequence: number,
	impactSequence: number,
	position: Vector3,
	normal: Vector3,
	attackType: DamageAttackType,
	zoneIndex: number,
	zoneState: string,
	materialProfile: string,
}

return {}
