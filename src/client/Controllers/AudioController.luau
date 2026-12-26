--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

-- Owns the master output and the two continuous layers: ambience that follows
-- where the camera is, and music that follows how the round is going.
local AudioController = {}
AudioController.__index = AudioController

type Bed = { player: AudioPlayer, level: number, target: number }

local AMBIENCE: { [string]: { asset: string, volume: number } } = {
	City = { asset = "rbxassetid://9114531425", volume = 0.2 },
	Country = { asset = "rbxassetid://9112835056", volume = 0.3 },
	Sea = { asset = "rbxassetid://9112878496", volume = 0.16 },
	Deep = { asset = "rbxassetid://9112889917", volume = 0.42 },
}
local MUSIC: { [string]: { asset: string, volume: number } } = {
	Mobilize = { asset = "rbxassetid://9045942872", volume = 0.2 },
	Siege = { asset = "rbxassetid://9046497002", volume = 0.24 },
	Waiting = { asset = "rbxassetid://1835248722", volume = 0.14 },
}
local FADE_PER_SECOND = 0.12
local AMBIENCE_INTERVAL = 0.4

function AudioController.new(roundController: any)
	local self = setmetatable({}, AudioController)
	self._roundController = roundController
	self._output = nil :: AudioDeviceOutput?
	self._fader = nil :: AudioFader?
	self._listener = nil :: AudioListener?
	self._ambience = {} :: { [string]: Bed }
	self._music = {} :: { [string]: Bed }
	self._ambienceClock = 0
	self._phase = ""
	self._destroyedCores = 0
	self._unsubscribe = nil :: (() -> ())?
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

local function createBeds(definitions: { [string]: { asset: string, volume: number } })
	local beds = {} :: { [string]: Bed }
	for name, definition in definitions do
		local player = Sfx.Bed(definition.asset)
		if player then
			player.Name = name
			beds[name] = { player = player, level = 0, target = 0 }
		end
	end
	return beds
end

local function stepBeds(beds: { [string]: Bed }, dt: number)
	for _, bed in beds do
		if bed.level ~= bed.target then
			local change = FADE_PER_SECOND * dt
			bed.level = if bed.level < bed.target
				then math.min(bed.target, bed.level + change)
				else math.max(bed.target, bed.level - change)
			bed.player.Volume = bed.level
		end
		if bed.level > 0 and not bed.player.IsPlaying then
			bed.player:Play()
		elseif bed.level <= 0 and bed.player.IsPlaying then
			bed.player:Stop()
		end
	end
end

function AudioController:_updateAmbience(position: Vector3)
	local deep = WorldPlan.IsDeep(position.X)
	local urban = 0
	for _, city in WorldPlan.Get().cities do
		local distance = ((city.center - position) * Vector3.new(1, 0, 1)).Magnitude
		urban = math.max(urban, math.clamp((city.radius * 1.15 - distance) / 160, 0, 1))
	end
	local coast = math.clamp((150 - WorldPlan.CoastDistance(position.X, position.Z)) / 170, 0, 1)
	local height = math.clamp(1 - (position.Y - 120) / 500, 0.25, 1)
	-- No birds, no wind and no sea.
	local airless = WorldPlan.IsMoon(position.X)
	if deep or airless then
		coast = 0
	end
	local levels = {
		City = urban * height,
		Country = if deep or airless then 0 else (1 - urban) * (1 - coast) * height,
		Sea = coast * height,
		Deep = if deep then 1 - urban * 0.6 else 0,
	}
	for name, bed in self._ambience do
		bed.target = AMBIENCE[name].volume * levels[name]
	end
end

function AudioController:_applyRound(snapshot: any)
	local wanted = if snapshot.phase == "Active"
		then (if snapshot.stage == "Siege" then "Siege" else "Mobilize")
		else "Waiting"
	for name, bed in self._music do
		bed.target = if name == wanted then MUSIC[name].volume else 0
	end

	if snapshot.phase ~= self._phase then
		local previous = self._phase
		self._phase = snapshot.phase
		self._destroyedCores = 0
		if snapshot.phase == "Active" and previous ~= "" then
			-- The kaiju announces itself across the whole island.
			local kaiju = KaijuLocator.Character()
			local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				Sfx.Roar(KaijuRoster.Of(kaiju).id, root.Position)
			end
		end
	end
	local destroyed = 0
	local lastPosition: Vector3? = nil
	for _, core in snapshot.coreSnapshots or {} do
		if core.state == "Destroyed" then
			destroyed += 1
			lastPosition = core.position
		end
	end
	if destroyed > self._destroyedCores then
		Sfx.Play("CoreDestroyed", lastPosition)
	end
	self._destroyedCores = destroyed
end

function AudioController:Start()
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

	-- Stops several explosions at once from clipping.
	local limiter = Instance.new("AudioLimiter")
	limiter.Parent = SoundService

	for _, link in { { listener, fader }, { fader, limiter }, { limiter, output } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance = link[1]
		wire.TargetInstance = link[2]
		wire.Parent = link[2]
	end
	self._output = output
	self._fader = fader
	self._listener = listener

	-- SoundService.DefaultListenerLocation is None in default.project.json: scripts
	-- may not write it, and a second listener would double every 3D sound.
	table.insert(
		self._connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			if self._listener and workspace.CurrentCamera then
				self._listener.Parent = workspace.CurrentCamera
			end
		end)
	)
	table.insert(
		self._connections,
		Players.LocalPlayer:GetAttributeChangedSignal("SfxVolume"):Connect(function()
			self:_syncVolume()
		end)
	)
	self:_syncVolume()

	Sfx.SetMaster(fader)
	Sfx.Preload()
	self._ambience = createBeds(AMBIENCE)
	self._music = createBeds(MUSIC)
	self._unsubscribe = self._roundController:OnChanged(function(snapshot)
		self:_applyRound(snapshot)
	end)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._ambienceClock += dt
			local camera = workspace.CurrentCamera
			if camera and self._ambienceClock >= AMBIENCE_INTERVAL then
				self._ambienceClock = 0
				self:_updateAmbience(camera.CFrame.Position)
			end
			stepBeds(self._ambience, dt)
			stepBeds(self._music, dt)
		end)
	)
end

function AudioController:Destroy()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	if self._unsubscribe then
		self._unsubscribe()
		self._unsubscribe = nil
	end
	Sfx.SetMaster(nil)
	for _, instance in { self._listener, self._fader, self._output } :: { Instance } do
		instance:Destroy()
	end
	self._listener = nil
	self._fader = nil
	self._output = nil
end

return AudioController
