--!strict

local Lighting = game:GetService("Lighting")

-- Reversible, iPad-friendly atmospheric lighting preset for massive-scale depth
-- without editing src/world/ or multiplying dynamic shadow-casting lights.
local AtmosphereService = {}
AtmosphereService.__index = AtmosphereService

function AtmosphereService.new()
	local self = setmetatable({}, AtmosphereService)
	self._created = {} :: { Instance }
	self._savedLighting = nil :: { [string]: any }?
	return self
end

function AtmosphereService:Start()
	self._savedLighting = {
		ClockTime = Lighting.ClockTime,
		GeographicLatitude = Lighting.GeographicLatitude,
		Brightness = Lighting.Brightness,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ExposureCompensation = Lighting.ExposureCompensation,
		ShadowSoftness = Lighting.ShadowSoftness,
	}
	Lighting.ClockTime = 16.4
	Lighting.GeographicLatitude = 32
	Lighting.Brightness = 2.6
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.55
	Lighting.Ambient = Color3.fromRGB(58, 68, 86)
	Lighting.OutdoorAmbient = Color3.fromRGB(112, 128, 152)
	Lighting.ExposureCompensation = 0.1
	Lighting.ShadowSoftness = 0.35

	local existingAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not existingAtmo then
		local atmo = Instance.new("Atmosphere")
		atmo.Name = "CitybreakersAtmosphere"
		atmo.Density = 0.28
		atmo.Offset = 0.22
		atmo.Color = Color3.fromRGB(196, 214, 232)
		atmo.Decay = Color3.fromRGB(118, 134, 158)
		atmo.Glare = 0.25
		atmo.Haze = 1.6
		atmo.Parent = Lighting
		table.insert(self._created, atmo)
	end

	local existingBloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not existingBloom then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "CitybreakersBloom"
		bloom.Intensity = 0.32
		bloom.Size = 24
		bloom.Threshold = 1.15
		bloom.Parent = Lighting
		table.insert(self._created, bloom)
	end

	local existingColor = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not existingColor then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "CitybreakersColorGrade"
		cc.Brightness = 0.02
		cc.Contrast = 0.12
		cc.Saturation = 0.14
		cc.TintColor = Color3.fromRGB(255, 248, 238)
		cc.Parent = Lighting
		table.insert(self._created, cc)
	end
end

function AtmosphereService:Stop()
	for _, instance in self._created do
		if instance.Parent then
			instance:Destroy()
		end
	end
	table.clear(self._created)
	if self._savedLighting then
		Lighting.ClockTime = self._savedLighting.ClockTime
		Lighting.GeographicLatitude = self._savedLighting.GeographicLatitude
		Lighting.Brightness = self._savedLighting.Brightness
		Lighting.EnvironmentDiffuseScale = self._savedLighting.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = self._savedLighting.EnvironmentSpecularScale
		Lighting.Ambient = self._savedLighting.Ambient
		Lighting.OutdoorAmbient = self._savedLighting.OutdoorAmbient
		Lighting.ExposureCompensation = self._savedLighting.ExposureCompensation
		Lighting.ShadowSoftness = self._savedLighting.ShadowSoftness
		self._savedLighting = nil
	end
end

return AtmosphereService
