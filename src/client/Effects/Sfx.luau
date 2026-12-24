--!strict

-- Pooled 3D sound effects on the Roblox Audio API. Every recording comes from
-- Roblox's licensed Creator Store partners or ships with the client; see
-- assets/ASSET_REGISTER.md. Huge things are ordinary recordings slowed right
-- down and layered, which is what gives the kaiju its weight.
local SoundService = game:GetService("SoundService")

local Sfx = {}

type Layer = {
	assets: { string },
	volume: number,
	speed: NumberRange,
	from: number?,
	length: number?,
	delay: number?,
}
type Definition = {
	layers: { Layer },
	range: number,
	gap: number,
}
type Voice = {
	attachment: Attachment,
	player: AudioPlayer,
	emitter: AudioEmitter,
	token: number,
	freeAt: number,
}
type Loop = { layers: { Voice }, volumes: { number }, scale: number, stopped: boolean }

local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local SPLASH = "rbxasset://sounds/impact_water.mp3"
local ROCK = { "rbxassetid://9118617342", "rbxassetid://9118617328", "rbxassetid://9118617344" }
local ZAP = { "rbxassetid://9116272374", "rbxassetid://9116277954", "rbxassetid://9116277062" }
local ROAR = { "rbxassetid://9113980319", "rbxassetid://9113980512" }
local RUBBLE = "rbxassetid://9114221752"
local SAND = "rbxassetid://9118770617"
local METAL = { "rbxassetid://9116537007", "rbxassetid://9120256999" }
local PULSE = "rbxassetid://9119845261"
local BUZZ = "rbxassetid://9119852293"
local ROTOR = "rbxassetid://9117114723"

local function range(low: number, high: number?): NumberRange
	return NumberRange.new(low, high or low)
end

local DEFINITIONS: { [string]: Definition } = {
	Footstep = {
		range = 900,
		gap = 0.16,
		layers = {
			{ assets = ROCK, volume = 1.1, speed = range(0.34, 0.42) },
			{ assets = { BOOM }, volume = 0.38, speed = range(0.42, 0.5), length = 0.7 },
		},
	},
	Splash = {
		range = 500,
		gap = 0.2,
		layers = { { assets = { SPLASH }, volume = 0.9, speed = range(0.5, 0.62) } },
	},
	Roar = {
		range = 2600,
		gap = 2,
		layers = {
			{ assets = ROAR, volume = 1.5, speed = range(0.62, 0.72) },
			{ assets = ROAR, volume = 0.9, speed = range(0.4, 0.46) },
		},
	},
	Charge = {
		range = 1100,
		gap = 0.5,
		layers = { { assets = ROAR, volume = 1.1, speed = range(0.86, 0.95), length = 1.5 } },
	},
	QuakeWindup = {
		range = 1100,
		gap = 0.5,
		layers = { { assets = ROAR, volume = 1.1, speed = range(0.44, 0.5), length = 1.6 } },
	},
	Quake = {
		range = 1800,
		gap = 0.5,
		layers = {
			{ assets = { BOOM }, volume = 1.5, speed = range(0.24, 0.28), length = 2.6 },
			{ assets = ROCK, volume = 1.4, speed = range(0.28, 0.34) },
			{ assets = { RUBBLE }, volume = 1, speed = range(0.5, 0.6), length = 3, delay = 0.15 },
		},
	},
	SmashHit = {
		range = 800,
		gap = 0.1,
		layers = {
			{ assets = ROCK, volume = 1.3, speed = range(0.45, 0.6) },
			{ assets = { SAND }, volume = 0.8, speed = range(0.7, 0.9), delay = 0.08 },
			{ assets = { BOOM }, volume = 0.5, speed = range(0.6, 0.7), length = 0.9 },
		},
	},
	SmashMiss = {
		range = 500,
		gap = 0.1,
		layers = { { assets = ROCK, volume = 0.7, speed = range(0.36, 0.42) } },
	},
	Collapse = {
		range = 1600,
		gap = 0.12,
		layers = {
			{ assets = { BOOM }, volume = 1, speed = range(0.36, 0.46) },
			{ assets = { RUBBLE }, volume = 1.2, speed = range(0.55, 0.7), length = 4.2 },
			{ assets = { SAND }, volume = 0.9, speed = range(0.5, 0.6), delay = 0.7 },
		},
	},
	SmallCollapse = {
		range = 700,
		gap = 0.12,
		layers = {
			{ assets = ROCK, volume = 1, speed = range(0.55, 0.7) },
			{ assets = { SAND }, volume = 0.8, speed = range(0.8, 1) },
		},
	},
	Crunch = {
		range = 380,
		gap = 0.12,
		layers = { { assets = METAL, volume = 0.55, speed = range(0.7, 0.95), length = 1.1 } },
	},
	Bump = {
		range = 160,
		gap = 0.2,
		layers = { { assets = METAL, volume = 0.24, speed = range(1.15, 1.4), length = 0.5 } },
	},
	BeamStart = {
		range = 1600,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1.2, speed = range(0.5, 0.58) },
			{ assets = ROAR, volume = 0.9, speed = range(0.55, 0.6) },
		},
	},
	-- A rising whine under a growl while the beam gathers.
	BeamCharge = {
		range = 1200,
		gap = 0.5,
		layers = {
			{ assets = { PULSE }, volume = 1, speed = range(2.1), length = 0.7 },
			{ assets = ROAR, volume = 0.8, speed = range(0.38, 0.42), length = 1.2 },
		},
	},
	Thunder = {
		range = 1700,
		gap = 0.4,
		layers = {
			{ assets = { BOOM }, volume = 1.5, speed = range(0.5, 0.56), length = 2 },
			{ assets = ZAP, volume = 1.4, speed = range(0.62, 0.72) },
			{ assets = { BOOM }, volume = 0.8, speed = range(0.24, 0.27), length = 3, delay = 0.2 },
		},
	},
	Heave = {
		range = 900,
		gap = 0.4,
		layers = {
			{ assets = ROCK, volume = 1.2, speed = range(0.42, 0.5) },
			{ assets = ROAR, volume = 0.9, speed = range(0.58, 0.64), length = 1.2, delay = 0.2 },
		},
	},
	Hurl = {
		range = 700,
		gap = 0.15,
		layers = { { assets = { SPLASH }, volume = 0.8, speed = range(0.62, 0.74), length = 0.8 } },
	},
	-- Skybreaker's bolt: thunder without the long roll.
	Pulse = {
		range = 1100,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1.1, speed = range(0.85, 1) },
			{ assets = { BOOM }, volume = 0.6, speed = range(0.8, 0.9), length = 1 },
		},
	},
	Evolve = {
		range = 2200,
		gap = 0.5,
		layers = {
			{ assets = { PULSE }, volume = 1, speed = range(1.3), length = 1.4 },
			{ assets = { BOOM }, volume = 1, speed = range(0.34, 0.38), length = 2.2 },
			{ assets = ZAP, volume = 0.8, speed = range(0.5, 0.55), delay = 0.15 },
		},
	},
	Upgrade = {
		range = 520,
		gap = 0.2,
		layers = {
			{ assets = METAL, volume = 0.8, speed = range(0.8, 0.9), length = 0.9 },
			{ assets = { PULSE }, volume = 0.7, speed = range(1.9), length = 0.8, delay = 0.12 },
		},
	},
	BoulderHit = {
		range = 1500,
		gap = 0.2,
		layers = {
			{ assets = { BOOM }, volume = 1.3, speed = range(0.42, 0.5), length = 1.8 },
			{ assets = ROCK, volume = 1.4, speed = range(0.4, 0.5) },
			{ assets = { SAND }, volume = 1, speed = range(0.6, 0.7), delay = 0.15 },
		},
	},
	Beam = {
		range = 1600,
		gap = 0,
		layers = {
			{ assets = { BUZZ }, volume = 1, speed = range(1.25) },
			{ assets = { PULSE }, volume = 0.9, speed = range(1.7) },
		},
	},
	Blaster = {
		range = 420,
		gap = 0.05,
		layers = { { assets = ZAP, volume = 0.5, speed = range(1.9, 2.3), length = 0.4 } },
	},
	Longshot = {
		range = 900,
		gap = 0.2,
		layers = {
			{ assets = { BOOM }, volume = 0.7, speed = range(1.7, 1.9), length = 0.7 },
			{ assets = ZAP, volume = 0.7, speed = range(1.2, 1.35), length = 0.6 },
		},
	},
	Jetpack = {
		range = 260,
		gap = 0,
		layers = { { assets = { ROTOR }, volume = 0.5, speed = range(2.3) } },
	},
	Bite = {
		range = 240,
		gap = 0.08,
		layers = { { assets = METAL, volume = 0.4, speed = range(1.3, 1.6), length = 0.4 } },
	},
	HatchlingCry = {
		range = 420,
		gap = 0.25,
		layers = { { assets = ROAR, volume = 0.5, speed = range(1.9, 2.4), length = 0.9 } },
	},
	Bullet = {
		range = 520,
		gap = 0.07,
		layers = { { assets = ROCK, volume = 0.4, speed = range(1.7, 2.1) } },
	},
	Cannon = {
		range = 1100,
		gap = 0.1,
		layers = { { assets = { BOOM }, volume = 0.75, speed = range(1.05, 1.25), length = 1.3 } },
	},
	Rocket = {
		range = 1100,
		gap = 0.1,
		layers = {
			{ assets = { SPLASH }, volume = 0.8, speed = range(0.9, 1.05) },
			{ assets = { BOOM }, volume = 0.45, speed = range(1.3, 1.5), length = 0.8 },
		},
	},
	BigExplosion = {
		range = 1500,
		gap = 0.08,
		layers = {
			{ assets = { BOOM }, volume = 1.2, speed = range(0.5, 0.62), length = 2 },
			{ assets = ROCK, volume = 0.6, speed = range(0.7, 0.85), delay = 0.05 },
		},
	},
	Explosion = {
		range = 1200,
		gap = 0.09,
		layers = { { assets = { BOOM }, volume = 0.85, speed = range(0.72, 0.95) } },
	},
	Rotor = {
		range = 420,
		gap = 0,
		layers = { { assets = { ROTOR }, volume = 0.4, speed = range(1.15) } },
	},
	Bombers = {
		range = 1900,
		gap = 0,
		layers = {
			{ assets = { ROTOR }, volume = 1.1, speed = range(0.62) },
			{ assets = { ROTOR }, volume = 0.8, speed = range(0.41) },
		},
	},
	CoreDestroyed = {
		range = 6000,
		gap = 1,
		layers = {
			{ assets = { BOOM }, volume = 1.5, speed = range(0.28) },
			{ assets = { RUBBLE }, volume = 1, speed = range(0.45), length = 6 },
		},
	},
	Capture = {
		range = 500,
		gap = 0.3,
		layers = { { assets = METAL, volume = 0.6, speed = range(1.3, 1.4), length = 0.8 } },
	},
	WeakSpotHit = {
		range = 0,
		gap = 0.06,
		layers = { { assets = METAL, volume = 0.5, speed = range(2.1, 2.4), length = 0.4 } },
	},
	WeakSpotBreak = {
		range = 1400,
		gap = 0.5,
		layers = {
			{ assets = ZAP, volume = 1.2, speed = range(0.6, 0.7) },
			{ assets = ROCK, volume = 1.2, speed = range(0.8, 0.95) },
			{ assets = ROAR, volume = 0.9, speed = range(0.95, 1.05), length = 1.4 },
		},
	},
	-- A city's siren, twice.
	Alarm = {
		range = 0,
		gap = 4,
		layers = {
			{ assets = { BUZZ }, volume = 0.5, speed = range(0.62), length = 0.9 },
			{ assets = { BUZZ }, volume = 0.5, speed = range(0.62), length = 0.9, delay = 1.2 },
		},
	},
	Click = {
		range = 0,
		gap = 0.03,
		layers = { { assets = ROCK, volume = 0.22, speed = range(3.4, 3.6) } },
	},
}

local MAXIMUM_VOICES = 26
local AUDIBLE_FLOOR = 0.02

local voices = {} :: { Voice }
local lastPlayed = {} :: { [string]: number }
local random = Random.new()
local flat: AudioFader? = nil

-- Loud up close, then a long tail, so distant fights still rumble.
local function curve(reach: number): { [number]: number }
	return {
		[0] = 1,
		[reach * 0.08] = 0.82,
		[reach * 0.3] = 0.4,
		[reach * 0.6] = 0.13,
		[reach] = 0,
	}
end

local function wire(source: Instance, target: Instance, parent: Instance)
	local link = Instance.new("Wire")
	link.SourceInstance = source
	link.TargetInstance = target
	link.Parent = parent
end

local function createVoice(): Voice
	local attachment = Instance.new("Attachment")
	attachment.Name = "SfxVoice"
	attachment.Parent = workspace.Terrain
	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = attachment
	local player = Instance.new("AudioPlayer")
	player.Parent = attachment
	wire(player, emitter, player)
	return { attachment = attachment, player = player, emitter = emitter, token = 0, freeAt = 0 }
end

local function takeVoice(now: number): Voice?
	local oldest: Voice? = nil
	for _, voice in voices do
		if voice.freeAt <= now then
			return voice
		end
		if voice.freeAt < math.huge and (not oldest or voice.freeAt < oldest.freeAt) then
			oldest = voice
		end
	end
	if #voices < MAXIMUM_VOICES then
		local voice = createVoice()
		table.insert(voices, voice)
		return voice
	end
	return oldest
end

local function start(voice: Voice, layer: Layer, reach: number, position: Vector3, volume: number)
	voice.token += 1
	voice.attachment.WorldPosition = position
	voice.emitter:SetDistanceAttenuation(curve(reach))
	local player = voice.player
	player:Stop()
	player.Asset = layer.assets[random:NextInteger(1, #layer.assets)]
	player.PlaybackSpeed = random:NextNumber(layer.speed.Min, layer.speed.Max)
	player.Volume = volume
	player.TimePosition = layer.from or 0
	player:Play()
end

function Sfx.Play(name: string, position: Vector3?, intensity: number?)
	local definition = DEFINITIONS[name]
	local camera = workspace.CurrentCamera
	if not definition or not camera then
		return
	end
	local now = os.clock()
	if now - (lastPlayed[name] or -math.huge) < definition.gap then
		return
	end
	local ears = camera.CFrame.Position
	local where = position or ears
	local distance = (where - ears).Magnitude
	if definition.range > 0 and distance > definition.range * (1 - AUDIBLE_FLOOR) then
		return
	end
	lastPlayed[name] = now
	local strength = intensity or 1
	for _, layer in definition.layers do
		local function fire()
			local clock = os.clock()
			local voice = takeVoice(clock)
			if not voice then
				return
			end
			local length = layer.length or 5
			voice.freeAt = clock + length
			if definition.range == 0 then
				-- Interface sounds ride along with the listener.
				start(voice, layer, 100, camera.CFrame.Position, layer.volume * strength)
			else
				start(voice, layer, definition.range, where, layer.volume * strength)
			end
			local token = voice.token
			task.delay(length - 0.25, function()
				-- A short fade hides the cut on clipped layers.
				for step = 1, 5 do
					if voice.token ~= token then
						return
					end
					voice.player.Volume = layer.volume * strength * (1 - step / 5)
					task.wait(0.05)
				end
				if voice.token == token then
					voice.player:Stop()
				end
			end)
		end
		if layer.delay then
			task.delay(layer.delay, fire)
		else
			fire()
		end
	end
end

local LoopHandle = {}
LoopHandle.__index = LoopHandle

function LoopHandle.MoveTo(self: LoopHandle, position: Vector3)
	for _, voice in self.layers do
		voice.attachment.WorldPosition = position
	end
end

function LoopHandle.SetVolume(self: LoopHandle, scale: number)
	self.scale = scale
	for index, voice in self.layers do
		voice.player.Volume = self.volumes[index] * scale
	end
end

function LoopHandle.Stop(self: LoopHandle)
	if self.stopped then
		return
	end
	self.stopped = true
	task.spawn(function()
		local from = self.scale
		for step = 1, if from > 0 then 6 else 0 do
			self:SetVolume(from * (1 - step / 6))
			task.wait(0.04)
		end
		for _, voice in self.layers do
			voice.attachment:Destroy()
		end
	end)
end

export type LoopHandle = typeof(setmetatable({} :: Loop, LoopHandle))

-- A continuous sound with its own voices. The caller owns it and must Stop it.
function Sfx.Loop(name: string, position: Vector3): LoopHandle?
	local definition = DEFINITIONS[name]
	if not definition then
		return nil
	end
	local loop: Loop = { layers = {}, volumes = {}, scale = 1, stopped = false }
	for _, layer in definition.layers do
		local voice = createVoice()
		voice.player.Looping = true
		start(voice, layer, definition.range, position, layer.volume)
		table.insert(loop.layers, voice)
		table.insert(loop.volumes, layer.volume)
	end
	return setmetatable(loop, LoopHandle)
end

-- Fetches every recording early so the first stomp is not silent.
function Sfx.Preload()
	local seen = {} :: { [string]: boolean }
	local holder = Instance.new("Folder")
	holder.Name = "SfxPreload"
	holder.Parent = SoundService
	for _, definition in DEFINITIONS do
		for _, layer in definition.layers do
			for _, asset in layer.assets do
				if not seen[asset] then
					seen[asset] = true
					local player = Instance.new("AudioPlayer")
					player.Asset = asset
					player.Parent = holder
				end
			end
		end
	end
end

-- Non-positional beds (music, ambience) feed the master fader directly.
function Sfx.SetMaster(fader: AudioFader?)
	flat = fader
end

function Sfx.Bed(asset: string, speed: number?): AudioPlayer?
	local master = flat
	if not master then
		return nil
	end
	local player = Instance.new("AudioPlayer")
	player.Asset = asset
	player.Looping = true
	player.PlaybackSpeed = speed or 1
	player.Volume = 0
	player.Parent = master
	wire(player, master, player)
	return player
end

return table.freeze(Sfx)
