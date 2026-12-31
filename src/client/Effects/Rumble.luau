--!strict

-- What shakes the view is felt in the hands: the motors of a controller, or of a phone.
-- An iPad and a mouse have none. Only the device being played with answers, and turning
-- effects down turns this off too. What each blow is like, and which one gives way, is in
-- RumbleRules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local RumbleRules = require(ReplicatedStorage.Shared.RumbleRules)

local Rumble = {}

local effects = {} :: { [string]: HapticEffect }
local state = RumbleRules.New()
local isHumming = false
local HUM = "Hum"

local function effectOf(name: string, keys: { { number } }): HapticEffect
	local known = effects[name]
	if known then
		return known
	end
	local effect = Instance.new("HapticEffect")
	effect.Name = `Rumble{name}`
	effect.Type = Enum.HapticEffectType.Custom
	local curve = {}
	for _, key in keys do
		table.insert(curve, FloatCurveKey.new(key[1], key[2], Enum.KeyInterpolationMode.Linear))
	end
	effect:SetWaveformKeys(curve)
	effect.Parent = workspace
	effects[name] = effect
	return effect
end

-- From which rank up this player is told, or nil for none of them.
local function weakest(): number?
	if Players.LocalPlayer:GetAttribute("ReducedEffects") == true then
		return nil
	end
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Gamepad
		then 1
		elseif input == Enum.PreferredInput.Touch then RumbleRules.PhoneFrom
		else nil
end

-- One of RumbleRules.Kinds.
function Rumble.Play(name: string)
	local from = weakest()
	if not from then
		return
	end
	local before = state.on
	if not RumbleRules.Take(state, name, from, os.clock()) then
		return
	end
	if before and before ~= name and effects[before] then
		effects[before]:Stop()
	end
	effectOf(name, RumbleRules.Kinds[name].keys):Play()
end

-- `amount` is how much the same blow shakes the view, from 0 to 1.
function Rumble.Hit(amount: number)
	local name = RumbleRules.ByAmount(amount)
	if name then
		Rumble.Play(name)
	end
end

-- A low throb that goes on until it is told to stop: a beam.
function Rumble.Hum(isOn: boolean)
	local wanted = isOn and weakest() ~= nil
	if wanted == isHumming then
		return
	end
	isHumming = wanted
	local steady = effectOf(HUM, RumbleRules.Hum)
	steady.Looped = true
	if wanted then
		steady:Play()
	else
		steady:Stop()
	end
end

return table.freeze(Rumble)
