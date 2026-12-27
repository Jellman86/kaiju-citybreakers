--!strict

-- What shakes the view is felt in the hands: the motors of a controller, or of a phone.
-- An iPad and a mouse have none. Only the device being played with answers, and turning
-- effects down turns this off too.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Rumble = {}

type Kind = { from: number, rest: number, keys: { { number } } }

-- How hard a blow has to be, how long before the next of its kind, and its shape: when, in
-- milliseconds, and how strongly.
local KINDS: { Kind } = {
	{ from = 0.12, rest = 0.2, keys = { { 0, 0.3 }, { 45, 0.22 }, { 90, 0 } } },
	{ from = 0.3, rest = 0.12, keys = { { 0, 0.65 }, { 80, 0.5 }, { 190, 0 } } },
	{ from = 0.65, rest = 0.12, keys = { { 0, 1 }, { 140, 0.85 }, { 300, 0.4 }, { 520, 0 } } },
}
-- Small knocks would keep a phone buzzing in the hand for a whole siege.
local PHONE_FROM = 2
local HUM = { { 0, 0.3 }, { 240, 0.34 }, { 480, 0.3 } }

local effects: { HapticEffect }? = nil
local hum: HapticEffect? = nil
local isHumming = false
local readyAt = { 0, 0, 0 }
local lastHeavy = 0

local function make(name: string, keys: { { number } }): HapticEffect
	local effect = Instance.new("HapticEffect")
	effect.Name = name
	effect.Type = Enum.HapticEffectType.Custom
	local curve = {}
	for _, key in keys do
		table.insert(curve, FloatCurveKey.new(key[1], key[2], Enum.KeyInterpolationMode.Linear))
	end
	effect:SetWaveformKeys(curve)
	effect.Parent = workspace
	return effect
end

local function load(): { HapticEffect }
	if not effects then
		local made = {}
		for index, kind in KINDS do
			made[index] = make(`Rumble{index}`, kind.keys)
		end
		effects = made
		local steady = make("RumbleHum", HUM)
		steady.Looped = true
		hum = steady
	end
	return effects :: { HapticEffect }
end

-- From which kind up this player is told, or nil for none of them.
local function weakest(): number?
	if Players.LocalPlayer:GetAttribute("ReducedEffects") == true then
		return nil
	end
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Gamepad
		then 1
		elseif input == Enum.PreferredInput.Touch then PHONE_FROM
		else nil
end

-- `amount` is how much the same blow shakes the view, from 0 to 1.
function Rumble.Hit(amount: number)
	if amount < KINDS[1].from then
		return
	end
	local from = weakest()
	if not from then
		return
	end
	local index = 1
	for candidate, kind in KINDS do
		if amount >= kind.from then
			index = candidate
		end
	end
	local now = os.clock()
	-- A tap just after a thump would cut the thump short.
	if index < from or now < readyAt[index] or (index < #KINDS and now - lastHeavy < 0.3) then
		return
	end
	readyAt[index] = now + KINDS[index].rest
	if index == #KINDS then
		lastHeavy = now
	end
	load()[index]:Play()
end

-- A low hum that goes on until it is told to stop: a beam.
function Rumble.Hum(isOn: boolean)
	local wanted = isOn and weakest() ~= nil
	if wanted == isHumming then
		return
	end
	isHumming = wanted
	load()
	local steady = hum :: HapticEffect
	if wanted then
		steady:Play()
	else
		steady:Stop()
	end
end

return table.freeze(Rumble)
