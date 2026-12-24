--!strict

-- What a commander sees while they are out of the fight: how long is left, and
-- their city from above, so the wait is spent watching and deciding.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local player = Players.LocalPlayer

local INK = Color3.fromRGB(13, 18, 28)
local RED = Color3.fromRGB(239, 82, 72)
local TEXT = Color3.fromRGB(241, 245, 249)
local MUTED = Color3.fromRGB(165, 182, 204)
-- On the spot where it happened for a moment, then up over the city.
local LINGER_SECONDS = 1.8
local ORBIT_RADIUS = 190
local ORBIT_HEIGHT = 120
local TIPS = {
	"Your guns and tanks fight on without you.",
	"A vehicle takes the hits for you. Get in one at your factory.",
	"Kaiju close in fast. Shoot from far away, or from a rooftop.",
	"Hit the glowing spots for much more damage.",
}

local DownedController = {}
DownedController.__index = DownedController

function DownedController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_gui = nil :: ScreenGui?,
		_count = nil :: TextLabel?,
		_tip = nil :: TextLabel?,
		_fill = nil :: Frame?,
		_startedAt = 0,
		_length = 1,
		_angle = 0,
		_tipIndex = 0,
		_shownSecond = -1,
		_connections = {} :: { RBXScriptConnection },
	}, DownedController)
end

local function label(parent: Instance, size: number, color: Color3, y: number, height: number)
	local created = Instance.new("TextLabel")
	created.BackgroundTransparency = 1
	created.Font = Enum.Font.GothamBlack
	created.TextSize = size
	created.TextColor3 = color
	created.Position = UDim2.fromOffset(16, y)
	created.Size = UDim2.new(1, -32, 0, height)
	created.TextWrapped = true
	created.Parent = parent
	return created
end

function DownedController:_build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DownedHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 18
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -28)
	card.Size = UDim2.fromOffset(400, 148)
	card.BackgroundColor3 = INK
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = RED
	stroke.Thickness = 2
	stroke.Transparency = 0.2
	stroke.Parent = card
	HudScale.Attach(card, 0.75)
	label(card, 17, RED, 10, 24).Text = "YOU ARE DOWN"
	self._count = label(card, 38, TEXT, 34, 46)
	local tip = label(card, 14, MUTED, 98, 38)
	tip.Font = Enum.Font.GothamMedium
	self._tip = tip
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(16, 84)
	track.Size = UDim2.new(1, -32, 0, 7)
	track.BackgroundColor3 = Color3.fromRGB(36, 44, 58)
	track.BorderSizePixel = 0
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = RED
	fill.BorderSizePixel = 0
	fill.Parent = track
	for _, bar in { track, fill } do
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = bar
	end
	self._fill = fill
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
end

function DownedController:_sync()
	local gui = self._gui :: ScreenGui
	local back = player:GetAttribute(RespawnRules.Attribute)
	local down = type(back) == "number"
	if down and not gui.Enabled then
		self._startedAt = os.clock()
		self._length = math.max(1, (back :: number) - Workspace:GetServerTimeNow())
		self._tipIndex = self._tipIndex % #TIPS + 1
		(self._tip :: TextLabel).Text = TIPS[self._tipIndex]
		self._shownSecond = -1
	end
	gui.Enabled = down
end

function DownedController:_watchCity(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera or os.clock() - self._startedAt < LINGER_SECONDS then
		return
	end
	local snapshot = self._roundController:GetSnapshot()
	local cityId = player:GetAttribute("AssignedCityId")
	local focus: Vector3? = nil
	for _, core in if snapshot then snapshot.coreSnapshots or {} else {} do
		if core.cityId == cityId then
			focus = core.position
		end
	end
	if not focus then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
		local offset = camera.CFrame.Position - focus
		self._angle = math.atan2(offset.Z, offset.X)
	end
	self._angle += dt * 0.12
	local target = focus + Vector3.new(0, 30, 0)
	local eye = focus
		+ Vector3.new(
			math.cos(self._angle) * ORBIT_RADIUS,
			ORBIT_HEIGHT,
			math.sin(self._angle) * ORBIT_RADIUS
		)
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, target), 1 - math.exp(-2.4 * dt))
	camera.Focus = CFrame.new(target)
end

function DownedController:Start()
	self:_build()
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(RespawnRules.Attribute):Connect(function()
			self:_sync()
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			local back = player:GetAttribute(RespawnRules.Attribute)
			if not PanelState.IsDown() or type(back) ~= "number" then
				return
			end
			local left = math.max(0, back - Workspace:GetServerTimeNow())
			local seconds = math.ceil(left)
			if seconds ~= self._shownSecond then
				self._shownSecond = seconds;
				(self._count :: TextLabel).Text = if seconds > 0
					then `BACK IN {seconds}`
					else "HERE WE GO"
				if seconds <= 3 and seconds > 0 then
					Sfx.Play("Click")
				end
			end
			(self._fill :: Frame).Size =
				UDim2.fromScale(math.clamp(1 - left / self._length, 0, 1), 1)
			self:_watchCity(dt)
		end)
	)
	self:_sync()
end

function DownedController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return DownedController
