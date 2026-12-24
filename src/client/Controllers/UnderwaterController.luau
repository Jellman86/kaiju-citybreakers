--!strict

-- What makes The Deep look like it is under water: shafts of light coming down from
-- far above, and specks drifting past the camera. There is no real water there, so
-- everybody walks about as they do on the island.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Realm = require(script.Parent.Parent.World.Realm)

local UnderwaterController = {}
UnderwaterController.__index = UnderwaterController

-- Both pictures come from assets/sky/sea_sky.py.
local SHAFT = "rbxassetid://111704995833487"
local SPECK = "rbxassetid://101964117264922"
local SHAFTS = 12
local SHAFT_CELL = 190
local SHAFT_LIGHT = Color3.fromRGB(176, 240, 244)
local LEAN = Vector3.new(70, 0, 40)
local UPDATE_SECONDS = 0.15

type Shaft = { top: Attachment, bottom: Attachment, beam: Beam, phase: number }

function UnderwaterController.new()
	return setmetatable({
		_holder = nil :: Part?,
		_specks = nil :: Part?,
		_tint = nil :: ColorCorrectionEffect?,
		_shafts = {} :: { Shaft },
		_clock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, UnderwaterController)
end

local function reduced(): boolean
	return Players.LocalPlayer:GetAttribute("ReducedEffects") == true
end

local function anchor(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	return part
end

function UnderwaterController:_make()
	local holder = anchor("LightShafts", Vector3.one)
	holder.CFrame = CFrame.identity
	for index = 1, SHAFTS do
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Parent = holder
		bottom.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0 = top
		beam.Attachment1 = bottom
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = SHAFT
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.TextureSpeed = 0
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(SHAFT_LIGHT)
		beam.Width0 = 52 + index % 4 * 16
		beam.Width1 = beam.Width0 * 1.7
		beam.Parent = holder
		self._shafts[index] = { top = top, bottom = bottom, beam = beam, phase = index * 1.7 }
	end
	self._holder = holder

	local box = anchor("Specks", Vector3.new(150, 90, 150))
	local specks = Instance.new("ParticleEmitter")
	specks.Texture = SPECK
	specks.Color = ColorSequence.new(Color3.fromRGB(206, 236, 236))
	specks.LightInfluence = 0.2
	specks.Rate = 46
	specks.Lifetime = NumberRange.new(6, 9)
	specks.Speed = NumberRange.new(0.4, 1.6)
	specks.SpreadAngle = Vector2.new(180, 180)
	specks.Size = NumberSequence.new(0.34)
	specks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	specks.Parent = box
	self._specks = box

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "DeepTint"
	tint.TintColor = Color3.fromRGB(206, 238, 244)
	tint.Contrast = 0.05
	tint.Saturation = 0.06
	tint.Enabled = false
	tint.Parent = Lighting
	self._tint = tint
end

-- Shafts stand still in the world. Whichever squares are nearest the camera have one.
function UnderwaterController:_step(eye: Vector3, now: number)
	local specks = self._specks :: Part
	specks.CFrame = CFrame.new(eye)
	local cx, cz = math.floor(eye.X / SHAFT_CELL), math.floor(eye.Z / SHAFT_CELL)
	for index, shaft in self._shafts do
		local x = cx + (index - 1) % 4 - 1
		local z = cz + (index - 1) // 4 - 1
		local spot = Vector3.new(
			(x + 0.5 + math.noise(x * 1.3, z * 1.7, 3.1) * 0.9) * SHAFT_CELL,
			0,
			(z + 0.5 + math.noise(x * 1.9, z * 1.1, 8.7) * 0.9) * SHAFT_CELL
		)
		shaft.bottom.Position = spot + Vector3.new(0, 10, 0)
		shaft.top.Position = spot + LEAN * 2.4 + Vector3.new(0, 420, 0)
		-- They come and go as the surface moves, and fade out right by the camera.
		local near = ((spot - eye) * Vector3.new(1, 0, 1)).Magnitude
		local strength = (0.5 + 0.5 * math.sin(now * 0.35 + x * 2.1 + z * 3.3))
			* math.clamp((near - 30) / 60, 0, 1)
			* math.clamp((SHAFT_CELL * 1.9 - near) / 120, 0, 1)
		shaft.beam.Transparency = NumberSequence.new(1 - 0.42 * strength, 1)
	end
end

function UnderwaterController:Start()
	self:_make()
	local function show()
		local deep = Realm.IsDeep()
		local fancy = deep and not reduced();
		(self._tint :: ColorCorrectionEffect).Enabled = deep;
		(self._holder :: Part).Parent = if fancy then workspace else nil
		(self._specks :: Part).Parent = if fancy then workspace else nil
	end
	table.insert(self._connections, Realm.Observe(show))
	table.insert(
		self._connections,
		Players.LocalPlayer:GetAttributeChangedSignal("ReducedEffects"):Connect(show)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			local camera = workspace.CurrentCamera
			if camera and self._clock > UPDATE_SECONDS and Realm.IsDeep() and not reduced() then
				self._clock = 0
				self:_step(camera.CFrame.Position, os.clock())
			end
		end)
	)
end

function UnderwaterController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, made in { self._holder or false, self._specks or false, self._tint or false } do
		if made then
			made:Destroy()
		end
	end
end

return UnderwaterController
