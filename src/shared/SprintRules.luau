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
-- Pressing the stick in just before pushing it counts as well.
SprintRules.EarlySeconds = 0.4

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
	-- For how much longer a press waits for the push.
	early: number,
}

function SprintRules.New(): State
	return { latched = false, fullFor = 0, early = 0 }
end

function SprintRules.Press(state: State)
	state.latched = not state.latched
	state.early = if state.latched then SprintRules.EarlySeconds else 0
end

-- Whether they run this step.
function SprintRules.Step(state: State, ask: Ask): boolean
	if ask.stick < SprintRules.LetOff then
		state.early -= ask.dt
		state.latched, state.fullFor = state.latched and state.early > 0, 0
		return false
	end
	state.early = 0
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
