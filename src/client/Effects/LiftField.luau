--!strict

-- Where on this device a Lift is going on, so that whatever is drawn inside one can be
-- drawn off the ground. The server moves nothing: a tank that hangs in the air here is
-- still parked where it was.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)

export type Field = {
	character: Model,
	center: Vector3,
	startedAt: number,
	-- The kaiju fell or the round ended: everything comes down, but nothing is thrown.
	cancelled: boolean,
}

local LiftField = {}

local current: Field? = nil

local function isOver(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return not humanoid
		or humanoid.Health <= 0
		or not character:IsDescendantOf(workspace)
		or Players.LocalPlayer:GetAttribute("RoundActive") ~= true
end

function LiftField.Begin(character: Model, center: Vector3): Field
	local field = {
		character = character,
		center = center,
		startedAt = os.clock(),
		cancelled = false,
	}
	current = field
	return field
end

-- How long it has been going, or nil once it is over.
function LiftField.Elapsed(field: Field): number?
	local elapsed = os.clock() - field.startedAt
	if not field.cancelled and not LiftRules.IsDropping(elapsed) and isOver(field.character) then
		field.cancelled = true
		field.startedAt = os.clock() - (LiftRules.Whole - LiftRules.DropSeconds)
		elapsed = os.clock() - field.startedAt
	end
	return if elapsed < LiftRules.Whole then elapsed else nil
end

-- How far off the ground something that stands here is to be drawn: 0 for nearly
-- everything, nearly always. And how long the lift has been going, while there is one.
function LiftField.HeightAt(position: Vector3, seed: number): (number, number?)
	local field = current
	if not field then
		return 0, nil
	end
	local elapsed = LiftField.Elapsed(field)
	if not elapsed then
		current = nil
		return 0, nil
	end
	local offset = position - field.center
	if math.abs(offset.Y) > Config.Combat.LiftAirReach then
		return 0, elapsed
	end
	return LiftRules.Height(elapsed, Vector3.new(offset.X, 0, offset.Z).Magnitude, seed), elapsed
end

return table.freeze(LiftField)
