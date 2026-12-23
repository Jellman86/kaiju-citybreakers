--!strict

local Lighting = game:GetService("Lighting")

-- One warm late-afternoon look for the whole island. Long shadows give the
-- skyline shape; haze separates the cities without hiding them.
local AtmosphereService = {}
AtmosphereService.__index = AtmosphereService

local SETTINGS: { [string]: any } = {
	ClockTime = 16.35,
	GeographicLatitude = 28,
	Brightness = 3.1,
	EnvironmentDiffuseScale = 0.7,
	EnvironmentSpecularScale = 1,
	Ambient = Color3.fromRGB(58, 58, 66),
	OutdoorAmbient = Color3.fromRGB(96, 98, 110),
	ExposureCompensation = 0.12,
	ShadowSoftness = 0.25,
	ColorShift_Top = Color3.fromRGB(255, 226, 188),
	GlobalShadows = true,
}

local EFFECTS: { { class: string, properties: { [string]: any } } } = {
	{
		class = "Atmosphere",
		properties = {
			Density = 0.27,
			Offset = 0.12,
			Color = Color3.fromRGB(214, 208, 204),
			Decay = Color3.fromRGB(124, 142, 172),
			Glare = 0.35,
			Haze = 1.35,
		},
	},
	{ class = "BloomEffect", properties = { Intensity = 0.22, Size = 22, Threshold = 1.9 } },
	{
		class = "ColorCorrectionEffect",
		properties = {
			Brightness = 0.015,
			Contrast = 0.13,
			Saturation = 0.17,
			TintColor = Color3.fromRGB(255, 249, 240),
		},
	},
	{ class = "SunRaysEffect", properties = { Intensity = 0.07, Spread = 0.75 } },
}

function AtmosphereService.new()
	local self = setmetatable({}, AtmosphereService)
	self._created = {} :: { Instance }
	self._saved = {} :: { [string]: any }
	return self
end

function AtmosphereService:Start()
	for name, value in SETTINGS do
		self._saved[name] = (Lighting :: any)[name];
		(Lighting :: any)[name] = value
	end
	for _, effect in EFFECTS do
		local existing = Lighting:FindFirstChildOfClass(effect.class)
		if existing then
			existing:Destroy()
		end
		local instance = Instance.new(effect.class :: any) :: any
		instance.Name = `Citybreakers{effect.class}`
		for name, value in effect.properties do
			instance[name] = value
		end
		instance.Parent = Lighting
		table.insert(self._created, instance)
	end
end

function AtmosphereService:Stop()
	for _, instance in self._created do
		instance:Destroy()
	end
	table.clear(self._created)
	for name, value in self._saved do
		(Lighting :: any)[name] = value
	end
	table.clear(self._saved)
end

return AtmosphereService
