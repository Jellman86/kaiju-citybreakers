--!strict

-- The round starts on a bright afternoon and ends at sunset, so the last minutes
-- look like the last minutes. Drawn from the round clock on each client; the
-- server only sets the starting look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local DaySky = require(script.Parent.Parent.World.DaySky)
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
-- The air is thin enough to see mountains through, and turns them blue with distance.
local MOODS: { Mood } = {
	{
		at = 0,
		clock = 15.4,
		brightness = 3.1,
		sun = rgb(255, 240, 218),
		ambient = rgb(92, 100, 116),
		air = rgb(196, 208, 226),
		decay = rgb(108, 134, 178),
		haze = 0.8,
		density = 0.215,
	},
	{
		at = 0.6,
		clock = 16.4,
		brightness = 3.1,
		sun = rgb(255, 226, 190),
		ambient = rgb(94, 98, 112),
		air = rgb(206, 206, 214),
		decay = rgb(120, 134, 170),
		haze = 0.9,
		density = 0.215,
	},
	{
		at = 0.85,
		clock = 17.2,
		brightness = 2.95,
		sun = rgb(255, 192, 136),
		ambient = rgb(104, 95, 111),
		air = rgb(232, 196, 168),
		decay = rgb(164, 122, 128),
		haze = 1.3,
		density = 0.235,
	},
	{
		at = 1,
		clock = 17.62,
		brightness = 2.8,
		sun = rgb(255, 160, 104),
		ambient = rgb(112, 94, 116),
		air = rgb(240, 178, 144),
		decay = rgb(182, 100, 110),
		haze = 1.8,
		density = 0.25,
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
-- It stands low, as it does in the photographs worth looking at: with the sun overhead
-- the moon is a flat grey field, and from the side every stone has a shadow.
local MOON_MOODS: { Mood } = {
	{
		at = 0,
		clock = 16.8,
		brightness = 3.3,
		sun = rgb(255, 252, 246),
		ambient = rgb(88, 90, 98),
		air = rgb(20, 24, 36),
		decay = rgb(10, 12, 20),
		haze = 0,
		density = 0,
	},
	{
		at = 1,
		clock = 17.25,
		brightness = 3.2,
		sun = rgb(255, 248, 236),
		ambient = rgb(84, 88, 100),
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
-- GOLD RUSH: a golden evening from the first minute to the last.
local GOLD_MOODS: { Mood } = {
	{
		at = 0,
		clock = 17.3,
		brightness = 3.4,
		sun = rgb(255, 176, 70),
		ambient = rgb(168, 140, 104),
		air = rgb(255, 206, 130),
		decay = rgb(236, 150, 70),
		haze = 2.2,
		density = 0.36,
	},
	{
		at = 1,
		clock = 17.5,
		brightness = 3.3,
		sun = rgb(255, 160, 60),
		ambient = rgb(168, 132, 100),
		air = rgb(255, 196, 120),
		decay = rgb(236, 136, 66),
		haze = 2.3,
		density = 0.36,
	},
}
-- How long the light takes to change when a round has one of its own, or is over.
local TURN_SECONDS = 3
local STARS_OUT = 0.9
-- How far into a round the photographed sky gives way to one the sun can set in.
local SUNSET_AT = 0.8
-- The surface seen from the bottom (assets/sky/sea_sky.py). The picture is the same
-- after a quarter turn, so one does for all four sides.
local SEA_ABOVE = "rbxassetid://117202782948542"
local SEA_AROUND = "rbxassetid://114199742520391"
local SEA_BELOW = "rbxassetid://126377638203875"
-- What a photographer does to the picture afterwards. Moon dust has no colour in it, and
-- the ground of the island has all it needs in the photographs it is made of.
local GRADE = { saturation = 0.03, contrast = 0.12, tint = rgb(255, 253, 250) }
local DEEP_GRADE = { saturation = 0.06, contrast = 0.12, tint = rgb(255, 255, 255) }
local MOON_GRADE = { saturation = -0.06, contrast = 0.14, tint = rgb(255, 255, 255) }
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
		-- How far the light has gone over to the one this round has of its own.
		_turned = 0,
		_moods = NIGHT_MOODS,
		_isTurning = false,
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

local function apply(progress: number, turned: number, moods: { Mood })
	local mood = moodAt(
		if Realm.IsDeep() then DEEP_MOODS elseif Realm.IsMoon() then MOON_MOODS else MOODS,
		progress
	)
	if turned > 0 and Realm.Get() == WorldPlan.Island then
		mood = between(mood, moodAt(moods, progress), turned)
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
		atmosphere.Glare = if Realm.Get() == WorldPlan.Island then 0.2 else 0
	end
end

-- The light this round has of its own, if it does.
local function ownMoods(): { Mood }?
	if RoundTwist.Is(RoundTwist.Night) or RoundTwist.Is(RoundTwist.Meteors) then
		return NIGHT_MOODS
	end
	return if RoundTwist.Is(RoundTwist.Gold) then GOLD_MOODS else nil
end

function SkyController:_apply()
	apply(math.max(self._applied, 0), self._turned, self._moods)
	-- Stars come out at the end of the dusk, and only over the island. The big moon is for
	-- NIGHT RAID: in a METEOR SHOWER it would take the eye off what is falling.
	local isIsland = Realm.Get() == WorldPlan.Island
	DaySky.Show(isIsland and self._turned == 0 and self._applied < SUNSET_AT)
	local colours = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if colours then
		local grade = if Realm.IsMoon()
			then MOON_GRADE
			elseif Realm.IsDeep() then DEEP_GRADE
			else GRADE
		colours.Saturation = grade.saturation
		colours.Contrast = grade.contrast
		colours.TintColor = grade.tint
	end
	NightSky.Show(
		self._turned > STARS_OUT and self._moods == NIGHT_MOODS and isIsland,
		RoundTwist.Is(RoundTwist.Night)
	)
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
	local own = ownMoods()
	-- From one of them to the other goes by way of the ordinary day.
	local isOwn = own ~= nil and (own == self._moods or self._turned == 0)
	if own and isOwn then
		self._moods = own
	end
	local goal = if isOwn then 1 else 0
	local isTurning = goal ~= self._turned
	if isTurning then
		local step = dt / TURN_SECONDS
		self._turned += math.clamp(goal - self._turned, -step, step)
	end
	if
		isTurning
		or math.abs(target - self._applied) >= STEP
		or (target == 0 and self._applied ~= 0)
	then
		self._applied = target
		self:_apply()
	end
	self._isTurning = isTurning
end

function SkyController:Start()
	self._realm = Realm.Observe(function()
		showSea(Realm.IsDeep())
		MoonSky.Show(Realm.IsMoon())
		self:_apply()
	end)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		local rewinding = self._applied > self._wanted + STEP or self._isTurning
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
	DaySky.Show(false)
end

return SkyController
