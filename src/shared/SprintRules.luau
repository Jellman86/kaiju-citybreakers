--!strict

-- A commander's run. Quick enough to cross a street under fire, never as quick as a
-- kaiju, and not while they shoot or aim. All numbers are provisional.
local SprintRules = {}

SprintRules.Speed = 28
-- A stick or a thumb that lets off this far has stopped running.
SprintRules.LetOff = 0.45
-- On a touch screen, pushing the stick right over for this long starts a run.
SprintRules.FullStick = 0.93
SprintRules.FullStickSeconds = 0.55

export type Ask = {
	-- How far the player is pushing, 0 to 1.
	stick: number,
	-- The key is down.
	held: boolean,
	touch: boolean,
	-- Shooting or aiming.
	busy: boolean,
	dt: number,
}
export type State = {
	-- Pressing the stick in starts a run that lasts until the stick is let off.
	latched: boolean,
	fullFor: number,
}

function SprintRules.New(): State
	return { latched = false, fullFor = 0 }
end

function SprintRules.Press(state: State)
	state.latched = not state.latched
end

-- Whether they run this step.
function SprintRules.Step(state: State, ask: Ask): boolean
	if ask.stick < SprintRules.LetOff then
		state.latched, state.fullFor = false, 0
		return false
	end
	if ask.touch then
		state.fullFor = if ask.stick >= SprintRules.FullStick
			then state.fullFor + ask.dt
			else state.fullFor
		if state.fullFor >= SprintRules.FullStickSeconds then
			state.latched = true
		end
	end
	return (ask.held or state.latched) and not ask.busy
end

return table.freeze(SprintRules)
