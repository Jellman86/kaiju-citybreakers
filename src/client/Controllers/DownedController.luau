--!strict

-- What a commander sees while they are out of the fight: how long is left, their city
-- from above, and which city to come back in, so the wait is spent deciding.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Bar = require(script.Parent.Parent.Bar)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer

local INK = Color3.fromRGB(13, 18, 28)
local RED = Color3.fromRGB(239, 82, 72)
local TEXT = Color3.fromRGB(241, 245, 249)
local MUTED = Color3.fromRGB(165, 182, 204)
-- On the spot where it happened for a moment, then up over the city.
local LINGER_SECONDS = 1.8
local ORBIT_RADIUS = 190
local ORBIT_HEIGHT = 120
local CARD_HEIGHT = 148
local CARD_HEIGHT_WITH_CHOICE = 200
local TIPS = {
	"Your guns and tanks fight on without you.",
	"A vehicle takes the hits for you. Get in one at your factory.",
	"Kaiju close in fast. Shoot from far away, or from a rooftop.",
	"Hit the glowing spots for much more damage.",
}

local DownedController = {}
DownedController.__index = DownedController

function DownedController.new(roundController: any, cityAction: RemoteEvent)
	return setmetatable({
		_roundController = roundController,
		_cityAction = cityAction,
		_card = nil :: Frame?,
		_title = nil :: TextLabel?,
		_choice = nil :: UiKit.KeyButton?,
		_next = "",
		_gui = nil :: ScreenGui?,
		_count = nil :: TextLabel?,
		_tip = nil :: TextLabel?,
		_bar = nil :: Bar.Bar?,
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
	card.Size = UDim2.fromOffset(400, CARD_HEIGHT)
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
	self._card = card
	self._title = label(card, 17, RED, 10, 24)
	self._count = label(card, 38, TEXT, 34, 46)
	local tip = label(card, 14, MUTED, 98, 38)
	tip.Font = Enum.Font.GothamMedium
	self._tip = tip
	self._bar = Bar.New(card, UDim2.fromOffset(16, 84), UDim2.new(1, -32, 0, 8))
	local choice = UiKit.KeyButton(
		card,
		"ReturnCity",
		"",
		Enum.KeyCode.C,
		Enum.KeyCode.ButtonX,
		UiKit.Color.Blue,
		function()
			if self._next ~= "" then
				Sfx.Play("Click")
				self._cityAction:FireServer({ action = "returnTo", cityId = self._next })
			end
		end,
		true
	)
	choice.button.AnchorPoint = Vector2.new(0.5, 1)
	choice.button.Position = UDim2.new(0.5, 0, 1, -12)
	choice.button.Size = UDim2.fromOffset(368, 44)
	self._choice = choice
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
end

local function cityName(cityId: string): string
	local city = CityCoreContract.GetDefinition(cityId)
	return if city then string.upper(city.displayName) else "YOUR CITY"
end

-- Which city it will be, and the button that goes on to the next one.
function DownedController:_describeChoice()
	local home = tostring(player:GetAttribute("AssignedCityId") or "")
	local snapshot = self._roundController:GetSnapshot()
	local standing = {} :: { string }
	for _, core in if snapshot then snapshot.coreSnapshots or {} else {} do
		if core.state ~= "Destroyed" then
			table.insert(standing, if core.cityId == home then 1 else #standing + 1, core.cityId)
		end
	end
	-- Somebody whose city has fallen picks their new one on a panel of its own.
	local offered = #standing > 1
		and standing[1] == home
		and player:GetAttribute("NeedsEvacuation") ~= true
	local picked = player:GetAttribute(RespawnRules.CityAttribute)
	local now = table.find(standing, picked) or 1
	self._next = if offered then standing[now % #standing + 1] else ""
	local choice = self._choice :: UiKit.KeyButton
	if offered then
		choice.SetText(
			if self._next == home
				then `GO HOME TO {cityName(home)}`
				else `HELP {cityName(self._next)} INSTEAD`
		)
	end
	choice.SetShown(offered and (self._gui :: ScreenGui).Enabled);
	(self._title :: TextLabel).Text = if offered
		then `COMING BACK IN {cityName(standing[now])}`
		else "YOU ARE DOWN"
	(self._card :: Frame).Size =
		UDim2.fromOffset(400, if offered then CARD_HEIGHT_WITH_CHOICE else CARD_HEIGHT)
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
	self:_describeChoice()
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
				self._shownSecond = seconds
				self:_describeChoice();
				(self._count :: TextLabel).Text = if seconds > 0
					then `BACK IN {seconds}`
					else "HERE WE GO"
				if seconds <= 3 and seconds > 0 then
					Sfx.Play("Click")
				end
			end
			(self._bar :: Bar.Bar).Set(1 - left / self._length, RED, true)
			self:_watchCity(dt)
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(RespawnRules.CityAttribute):Connect(function()
			self:_describeChoice()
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
