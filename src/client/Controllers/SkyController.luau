--!strict

-- The round starts on a bright afternoon and ends at sunset, so the last minutes
-- look like the last minutes. Drawn from the round clock on each client; the
-- server only sets the starting look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local MoonSky = require(script.Parent.Parent.World.MoonSky)
local NightSky = require(script.Parent.Parent.World.NightSky)
local Realm = require(script.Parent.Parent.World.Realm)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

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
-- Under the sea there is no sunset: it only gets darker.
local DEEP_MOODS: { Mood } = {
	{
		at = 0,
		clock = 13.2,
		brightness = 3.1,
		sun = rgb(190, 236, 232),
		ambient = rgb(128, 176, 186),
		air = rgb(70, 168, 184),
		decay = rgb(18, 74, 104),
		haze = 2.6,
		density = 0.41,
	},
	{
		at = 1,
		clock = 15.4,
		brightness = 2.5,
		sun = rgb(122, 176, 214),
		ambient = rgb(108, 138, 170),
		air = rgb(44, 104, 146),
		decay = rgb(14, 40, 78),
		haze = 2.8,
		density = 0.44,
	},
}
-- On the moon the sun stands still in a black sky, and only the light from the planet
-- changes. Nothing hides what is far away, for there is no air.
local MOON_MOODS: { Mood } = {
	{
		at = 0,
		clock = 14.6,
		brightness = 3.3,
		sun = rgb(255, 250, 240),
		ambient = rgb(130, 130, 134),
		air = rgb(20, 24, 36),
		decay = rgb(10, 12, 20),
		haze = 0,
		density = 0,
	},
	{
		at = 1,
		clock = 16.4,
		brightness = 3,
		sun = rgb(255, 236, 212),
		ambient = rgb(122, 123, 130),
		air = rgb(20, 24, 40),
		decay = rgb(10, 12, 24),
		haze = 0,
		density = 0,
	},
}
-- NIGHT RAID on the island (RoundTwist). Bright moonlight: nobody has to feel their way
-- on a small screen in a sunny room. The sun is only just down, because later than this
-- the sky is black instead of purple.
local NIGHT_MOODS: { Mood } = {
	{
		at = 0,
		clock = 18.38,
		brightness = 3.6,
		sun = rgb(150, 176, 255),
		ambient = rgb(168, 184, 236),
		air = rgb(86, 104, 190),
		decay = rgb(50, 54, 130),
		haze = 1.6,
		density = 0.3,
	},
	{
		at = 1,
		clock = 18.46,
		brightness = 3.8,
		sun = rgb(160, 186, 255),
		ambient = rgb(172, 188, 240),
		air = rgb(80, 98, 186),
		decay = rgb(46, 50, 126),
		haze = 1.7,
		density = 0.3,
	},
}
local DUSK_SECONDS = 3
-- METEOR SHOWER falls out of a sunset: this far to the night.
local METEOR_DUSK = 0.76
local MOON_OUT = 0.9
-- The surface seen from the bottom (assets/sky/sea_sky.py). The picture is the same
-- after a quarter turn, so one does for all four sides.
local SEA_ABOVE = "rbxassetid://117202782948542"
local SEA_AROUND = "rbxassetid://114199742520391"
local SEA_BELOW = "rbxassetid://126377638203875"
-- Moving the sun redraws every shadow, so it moves in small steps.
local STEP = 0.004
local CHECK_SECONDS = 0.25
local REWIND_PER_SECOND = 0.35

function SkyController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_connection = nil :: RBXScriptConnection?,
		_realm = nil :: RBXScriptConnection?,
		_applied = -1,
		_wanted = 0,
		_clock = 0,
		-- 0 is day and 1 is night.
		_night = 0,
	}, SkyController)
end

local seaSky: Sky? = nil

-- The sky over the island comes back by itself when this one is taken away.
local function showSea(isDeep: boolean)
	if not isDeep then
		if seaSky then
			seaSky:Destroy()
			seaSky = nil
		end
		return
	elseif seaSky then
		return
	end
	local sky = Instance.new("Sky")
	sky.Name = "SeaAbove"
	sky.SkyboxUp = SEA_ABOVE
	sky.SkyboxDn = SEA_BELOW
	sky.SkyboxBk = SEA_AROUND
	sky.SkyboxFt = SEA_AROUND
	sky.SkyboxLf = SEA_AROUND
	sky.SkyboxRt = SEA_AROUND
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = Lighting
	seaSky = sky
end

local function between(a: Mood, b: Mood, t: number): Mood
	local function blend(from: number, to: number): number
		return from + (to - from) * t
	end
	return {
		at = blend(a.at, b.at),
		clock = blend(a.clock, b.clock),
		brightness = blend(a.brightness, b.brightness),
		sun = a.sun:Lerp(b.sun, t),
		ambient = a.ambient:Lerp(b.ambient, t),
		air = a.air:Lerp(b.air, t),
		decay = a.decay:Lerp(b.decay, t),
		haze = blend(a.haze, b.haze),
		density = blend(a.density, b.density),
	}
end

local function moodAt(moods: { Mood }, progress: number): Mood
	local before, after = moods[1], moods[#moods]
	for index = 1, #moods - 1 do
		if progress >= moods[index].at and progress <= moods[index + 1].at then
			before, after = moods[index], moods[index + 1]
			break
		end
	end
	local t = math.clamp((progress - before.at) / math.max(after.at - before.at, 0.001), 0, 1)
	return between(before, after, t)
end

local function apply(progress: number, night: number)
	local mood = moodAt(
		if Realm.IsDeep() then DEEP_MOODS elseif Realm.IsMoon() then MOON_MOODS else MOODS,
		progress
	)
	if night > 0 and Realm.Get() == WorldPlan.Island then
		mood = between(mood, moodAt(NIGHT_MOODS, progress), night)
	end
	Lighting.ClockTime = mood.clock
	Lighting.Brightness = mood.brightness
	Lighting.ColorShift_Top = mood.sun
	Lighting.OutdoorAmbient = mood.ambient
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = mood.air
		atmosphere.Decay = mood.decay
		atmosphere.Haze = mood.haze
		atmosphere.Density = mood.density
		atmosphere.Glare = if Realm.Get() == WorldPlan.Island then 0.35 else 0
	end
end

local function wantedNight(): number
	if RoundTwist.Is(RoundTwist.Night) then
		return 1
	end
	return if RoundTwist.Is(RoundTwist.Meteors) then METEOR_DUSK else 0
end

-- The moon comes out at the end of the dusk, and only the island has one.
local function showMoon(night: number)
	NightSky.Show(night > MOON_OUT and Realm.Get() == WorldPlan.Island)
end

function SkyController:_step(dt: number)
	local snapshot = self._roundController:GetSnapshot()
	local phase = if snapshot then snapshot.phase else "Waiting"
	if phase == "Active" then
		local remaining = self._roundController:GetRemainingSeconds()
		local whole = RoundLength.For(#((snapshot :: any).coreSnapshots or {}))
		self._wanted = math.clamp(1 - remaining / whole, 0, 1)
	elseif phase ~= "Results" then
		self._wanted = 0
	end
	local target = self._wanted
	if self._applied > target then
		-- A new round: the sun climbs back while everyone is on the command deck.
		target = math.max(target, self._applied - REWIND_PER_SECOND * dt)
	end
	local night = wantedNight()
	local isTurning = night ~= self._night
	if isTurning then
		local step = dt / DUSK_SECONDS
		self._night += math.clamp(night - self._night, -step, step)
	end
	if
		isTurning
		or math.abs(target - self._applied) >= STEP
		or (target == 0 and self._applied ~= 0)
	then
		self._applied = target
		apply(target, self._night)
		showMoon(self._night)
	end
end

function SkyController:Start()
	self._realm = Realm.Observe(function()
		showSea(Realm.IsDeep())
		MoonSky.Show(Realm.IsMoon())
		showMoon(self._night)
		apply(math.max(self._applied, 0), self._night)
	end)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		local rewinding = self._applied > self._wanted + STEP or self._night ~= wantedNight()
		if rewinding or self._clock >= CHECK_SECONDS then
			self:_step(if rewinding then dt else self._clock)
			self._clock = 0
		end
	end)
end

function SkyController:Destroy()
	if self._realm then
		self._realm:Disconnect()
		self._realm = nil
	end
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	showSea(false)
	MoonSky.Show(false)
	NightSky.Show(false)
end

return SkyController
