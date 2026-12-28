--!strict

-- How far somebody new to the game is with their first round (FirstRound). GuideController
-- moves it on; whoever puts up markers and lines across the screen asks here first.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FirstRound = require(ReplicatedStorage.Shared.FirstRound)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RunRules = require(ReplicatedStorage.Shared.RunRules)

local player = Players.LocalPlayer

local FirstRoundStage = {}

local stage: FirstRound.Stage = "First"
local isKaiju: boolean? = nil
local beganAt, stageAt = 0, 0
local treasuresBefore = 0
-- What has been the goal on the card this round.
local onCard = {} :: { [string]: boolean }

-- Until the end of their first round here. Whoever switches the card off knows their way.
function FirstRoundStage.IsNewcomer(): boolean
	return player:GetAttribute(RunRules.VeteranAttribute) ~= true
		and player:GetAttribute("GuideOff") ~= true
end

-- Nothing for somebody who knows the game.
function FirstRoundStage.Get(): FirstRound.Stage?
	return if FirstRoundStage.IsNewcomer() then stage else nil
end

function FirstRoundStage.Shows(thing: FirstRound.Thing): boolean
	return FirstRound.Shows(FirstRoundStage.Get(), thing)
end

-- The first minute of a new commander.
function FirstRoundStage.IsQuiet(): boolean
	return FirstRoundStage.IsNewcomer()
		and PlayerRole.IsHuman(player)
		and (isKaiju ~= false or os.clock() - beganAt < FirstRound.QuietSeconds)
end

function FirstRoundStage.Carded(id: string)
	onCard[id] = true
end

-- Whether there is a button for it yet, on any device.
function FirstRoundStage.HasButton(id: string): boolean
	local level = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
	return FirstRound.HasButton(
		FirstRoundStage.Get(),
		id,
		type(level) == "number" and level > 0,
		onCard[id] == true
	)
end

export type Facts = {
	factoryOpen: boolean,
	isArmed: boolean,
	raidAgo: number?,
	youngNear: boolean,
	hasEvolved: boolean,
	treasures: number,
	treasureDistance: number?,
}

-- Several times a second while a round is on.
function FirstRoundStage.Step(plays: boolean, facts: Facts)
	local now = os.clock()
	if isKaiju ~= plays then
		isKaiju = plays
		stage = "First"
		beganAt, stageAt = now, now
		treasuresBefore = facts.treasures
	end
	local after = FirstRound.Next(stage, {
		isKaiju = plays,
		elapsed = now - beganAt,
		stageSeconds = now - stageAt,
		factoryOpen = facts.factoryOpen,
		isArmed = facts.isArmed,
		raidAgo = facts.raidAgo,
		youngNear = facts.youngNear,
		hasEvolved = facts.hasEvolved,
		treasures = facts.treasures,
		treasuresBefore = treasuresBefore,
		treasureDistance = facts.treasureDistance,
	})
	if after ~= stage then
		stage, stageAt = after, now
		treasuresBefore = facts.treasures
	end
end

-- Between two rounds.
function FirstRoundStage.Clear()
	stage, isKaiju = "First", nil
	table.clear(onCard)
end

return table.freeze(FirstRoundStage)
