--!strict

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

-- Modern Roblox Audio API foundation (AudioListener -> AudioDeviceOutput via Wire)
-- controlled by each player's SfxVolume attribute. Ready for free/original
-- Audacity-edited SFX asset IDs in M8 with zero deprecated Sound usage.
local AudioController = {}
AudioController.__index = AudioController

function AudioController.new()
	local self = setmetatable({}, AudioController)
	self._output = nil :: AudioDeviceOutput?
	self._fader = nil :: AudioFader?
	self._listener = nil :: AudioListener?
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function AudioController:_syncVolume()
	local raw = Players.LocalPlayer:GetAttribute("SfxVolume")
	local volume = if type(raw) == "number" then math.clamp(raw, 0, 1) else 1
	if self._fader then
		self._fader.Volume = volume
	end
end

function AudioController:Start()
	local ok = pcall(function()
		local output = Instance.new("AudioDeviceOutput")
		output.Name = "CitybreakersAudioOutput"
		output.Parent = SoundService

		local fader = Instance.new("AudioFader")
		fader.Name = "CitybreakersMasterFader"
		fader.Volume = 1
		fader.Parent = SoundService

		local listener = Instance.new("AudioListener")
		listener.Name = "CitybreakersListener"
		listener.Parent = workspace.CurrentCamera or SoundService

		local wire1 = Instance.new("Wire")
		wire1.SourceInstance = listener
		wire1.TargetInstance = fader
		wire1.Parent = fader

		local wire2 = Instance.new("Wire")
		wire2.SourceInstance = fader
		wire2.TargetInstance = output
		wire2.Parent = output

		self._output = output
		self._fader = fader
		self._listener = listener

		pcall(function()
			SoundService.DefaultListenerLocation = Enum.ListenerLocation.None
		end)
		table.insert(
			self._connections,
			workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
				if self._listener and workspace.CurrentCamera then
					self._listener.Parent = workspace.CurrentCamera
				end
			end)
		)
	end)
	if not ok then
		return
	end
	table.insert(
		self._connections,
		Players.LocalPlayer:GetAttributeChangedSignal("SfxVolume"):Connect(function()
			self:_syncVolume()
		end)
	)
	self:_syncVolume()
end

function AudioController:Destroy()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	if self._listener then
		self._listener:Destroy()
		self._listener = nil
	end
	if self._fader then
		self._fader:Destroy()
		self._fader = nil
	end
	if self._output then
		self._output:Destroy()
		self._output = nil
	end
end

return AudioController
