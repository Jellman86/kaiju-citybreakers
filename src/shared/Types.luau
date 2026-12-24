--!strict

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
	-- Server time from which this core can be repaired again.
	repairReadyAt: number?,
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
	kaijuUserId: number?,
	kaijuName: string?,
	-- Which kaiju it is, as opposed to who is playing it.
	kaijuKind: string?,
	kaijuHealth: number?,
	kaijuMaxHealth: number?,
	isSoloAiCity: boolean?,
	diceCandidates: { string }?,
	assignedCities: { [string]: string }?,
	coreSnapshots: { CoreSnapshot }?,
	mvpCallouts: { [string]: string }?,
	-- Something to add under the result.
	notice: string?,
}

export type PlayerSettingsPayload = {
	kaijuOptOut: boolean?,
	kaijuChoice: string?,
	startNow: boolean?,
	-- Whether the tutorial is open.
	reading: boolean?,
}

export type AbilityRequest = {
	abilityId: string,
	sequence: number,
	aimDirection: Vector3?,
	aimPoint: Vector3?,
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
	-- Which weapon a commander's shot came from.
	weapon: string?,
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
