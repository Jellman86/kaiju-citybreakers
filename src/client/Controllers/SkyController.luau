--!strict

-- The round starts on a bright afternoon and ends at sunset, so the last minutes
-- look like the last minutes. Drawn from the round clock on each client; the
-- server only sets the starting look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local SkyController = {}
SkyController.__index = SkyController

type Mood = {
	at: number,
	clock: number,
	brightness: number,
	sun: Color3,
	ambient: Color3,
	air: Color3,
	decay: Color3,
	haze: number,
	density: number,
}

local rgb = Color3.fromRGB
local MOODS: { Mood } = {
	{
		at = 0,
		clock = 16,
		brightness = 3.1,
		sun = rgb(255, 230, 198),
		ambient = rgb(97, 99, 111),
		air = rgb(214, 208, 204),
		decay = rgb(124, 142, 172),
		haze = 1.35,
		density = 0.27,
	},
	{
		at = 0.55,
		clock = 16.7,
		brightness = 3.1,
		sun = rgb(255, 214, 168),
		ambient = rgb(98, 96, 109),
		air = rgb(222, 204, 188),
		decay = rgb(138, 134, 158),
		haze = 1.6,
		density = 0.28,
	},
	{
		at = 0.85,
		clock = 17.3,
		brightness = 2.95,
		sun = rgb(255, 186, 128),
		ambient = rgb(106, 94, 110),
		air = rgb(236, 194, 162),
		decay = rgb(168, 120, 126),
		haze = 1.9,
		density = 0.29,
	},
	{
		at = 1,
		clock = 17.62,
		brightness = 2.8,
		sun = rgb(255, 160, 104),
		ambient = rgb(112, 94, 116),
		air = rgb(240, 178, 144),
		decay = rgb(182, 100, 110),
		haze = 2.2,
		density = 0.3,
	},
}
-- Moving the sun redraws every shadow, so it moves in small steps.
local STEP = 0.004
local CHECK_SECONDS = 0.25
local REWIND_PER_SECOND = 0.35

function SkyController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_connection = nil :: RBXScriptConnection?,
		_applied = -1,
		_wanted = 0,
		_clock = 0,
	}, SkyController)
end

local function apply(progress: number)
	local before, after = MOODS[1], MOODS[#MOODS]
	for index = 1, #MOODS - 1 do
		if progress >= MOODS[index].at and progress <= MOODS[index + 1].at then
			before, after = MOODS[index], MOODS[index + 1]
			break
		end
	end
	local t = math.clamp((progress - before.at) / math.max(after.at - before.at, 0.001), 0, 1)
	local function blend(a: number, b: number): number
		return a + (b - a) * t
	end
	Lighting.ClockTime = blend(before.clock, after.clock)
	Lighting.Brightness = blend(before.brightness, after.brightness)
	Lighting.ColorShift_Top = before.sun:Lerp(after.sun, t)
	Lighting.OutdoorAmbient = before.ambient:Lerp(after.ambient, t)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = before.air:Lerp(after.air, t)
		atmosphere.Decay = before.decay:Lerp(after.decay, t)
		atmosphere.Haze = blend(before.haze, after.haze)
		atmosphere.Density = blend(before.density, after.density)
	end
end

function SkyController:_step(dt: number)
	local snapshot = self._roundController:GetSnapshot()
	local phase = if snapshot then snapshot.phase else "Waiting"
	if phase == "Active" then
		local remaining = self._roundController:GetRemainingSeconds()
		self._wanted = math.clamp(1 - remaining / Config.Round.ActiveSeconds, 0, 1)
	elseif phase ~= "Results" then
		self._wanted = 0
	end
	local target = self._wanted
	if self._applied > target then
		-- A new round: the sun climbs back while everyone is on the command deck.
		target = math.max(target, self._applied - REWIND_PER_SECOND * dt)
	end
	if math.abs(target - self._applied) >= STEP or (target == 0 and self._applied ~= 0) then
		self._applied = target
		apply(target)
	end
end

function SkyController:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		local rewinding = self._applied > self._wanted + STEP
		if rewinding or self._clock >= CHECK_SECONDS then
			self:_step(if rewinding then dt else self._clock)
			self._clock = 0
		end
	end)
end

function SkyController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
end

return SkyController
