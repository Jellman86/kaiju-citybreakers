--!strict

-- A kaiju's run: short, fast and then spent for a while. It is for getting out of a street
-- that has become too hot, and it works at any time on any ground. The kaiju's own device and
-- the server both go through this, so the meter on the screen says what the server will allow.
-- All numbers are provisional.
local KaijuSprint = {}

-- On the kaiju, for as long as it runs.
KaijuSprint.Attribute = "Sprinting"
-- On its Humanoid: how fast it goes as far as the server is concerned.
KaijuSprint.PaceAttribute = "Pace"
KaijuSprint.Boost = 1.55
-- From full to spent, and back.
KaijuSprint.Seconds = 6
KaijuSprint.RefillSeconds = 11
-- Far from every city a run lasts three times as long: nobody is in its way there, and
-- walking from one place to the next is the dullest part of its round.
KaijuSprint.OpenShare = 1 / 3
-- Slower than this and it is standing still, whatever the button says.
KaijuSprint.Moving = 6
-- It gets its breath back only this long after it has stopped.
KaijuSprint.BreathSeconds = 0.7
-- It takes this much of the whole to set off, so an empty one does not stutter.
KaijuSprint.LeastToStart = 0.2

export type State = { left: number, running: boolean, restedFor: number }

function KaijuSprint.New(): State
	return { left = 1, running = false, restedFor = 0 }
end

-- Whether it runs this step. `wants` is the button, `moving` whether it is going anywhere and
-- `open` whether it is out in the country (as KaijuRest has it).
function KaijuSprint.Step(
	state: State,
	wants: boolean,
	moving: boolean,
	dt: number,
	open: boolean?
): boolean
	local can = if state.running then state.left > 0 else state.left >= KaijuSprint.LeastToStart
	state.running = wants and moving and can
	if state.running then
		local cost = if open then KaijuSprint.OpenShare else 1
		state.left = math.max(0, state.left - cost * dt / KaijuSprint.Seconds)
		state.restedFor = 0
	else
		state.restedFor += dt
		if state.restedFor >= KaijuSprint.BreathSeconds then
			state.left = math.min(1, state.left + dt / KaijuSprint.RefillSeconds)
		end
	end
	return state.running
end

return table.freeze(KaijuSprint)
