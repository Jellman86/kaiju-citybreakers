--!strict

-- Tells a commander what the nearest emplacement needs from them: how to take
-- it, how the capture is going, or how much punishment it can still stand.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local HudScale = require(script.Parent.Parent.HudScale)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local player = Players.LocalPlayer

-- Inside the 30 studs at which the server accepts a gunner.
local PROMPT_REACH = 28
local NOTICE_RANGE = 46
local BLUE = Color3.fromRGB(65, 177, 255)
local AMBER = Color3.fromRGB(255, 186, 62)
local RED = Color3.fromRGB(239, 82, 72)
local NAMES: { [string]: string } = table.freeze({
	MachineGun = "MACHINE GUN",
	Minigun = "MINIGUN",
	Cannon = "CANNON",
	Rocket = "ROCKET BATTERY",
})

local TurretStatusController = {}
TurretStatusController.__index = TurretStatusController

function TurretStatusController.new()
	local self = setmetatable({}, TurretStatusController)
	self._connection = nil :: RBXScriptConnection?
	self._gui = nil :: ScreenGui?
	self._accumulator = 0
	self._owned = {} :: { [Instance]: boolean }
	return self
end

local function numberAttribute(model: Instance, name: string, fallback: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" then value else fallback
end

local function describe(turret: Model): (string, number, Color3)
	local attributes = TurretContract.Attribute
	local archetype = turret:GetAttribute(attributes.Archetype)
	local name = if type(archetype) == "string" then NAMES[archetype] or "TURRET" else "TURRET"
	local health = numberAttribute(turret, attributes.Health, 1)
	local maximum = math.max(1, numberAttribute(turret, attributes.MaxHealth, 1))
	if health <= 0 then
		return `{name}  •  DESTROYED`, 0, RED
	end
	if turret:GetAttribute(attributes.OwnerTeam) == PlayerRole.Human then
		local fraction = math.clamp(health / maximum, 0, 1)
		return `{name}  •  TIER {numberAttribute(turret, attributes.Tier, 1)}  •  {math.ceil(
			fraction * 100
		)}%`,
			fraction,
			if fraction > 0.4 then BLUE else RED
	end
	if turret:GetAttribute(attributes.CaptureState) == TurretContract.State.Capturing then
		local progress = math.clamp(numberAttribute(turret, attributes.CaptureProgress, 0), 0, 1)
		return `CAPTURING {name}  •  {math.floor(progress * 100)}%`, progress, BLUE
	end
	return `{name}  •  STAND IN THE RING TO TAKE IT`, 0, AMBER
end

function TurretStatusController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TurretStatusHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -126)
	panel.Size = UDim2.fromOffset(330, 44)
	panel.BackgroundColor3 = Color3.fromRGB(13, 18, 28)
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	HudScale.Attach(panel, 0.85)
	HudScale.Bind(panel, function()
		panel.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, -35, 1, -106)
			else UDim2.new(0.5, 0, 1, -126)
	end)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local label = Instance.new("TextLabel")
	label.Name = "Status"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(12, 6)
	label.Size = UDim2.new(1, -24, 0, 18)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.TextColor3 = Color3.fromRGB(241, 245, 249)
	label.Parent = panel

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(12, 29)
	track.Size = UDim2.new(1, -24, 0, 7)
	track.BackgroundColor3 = Color3.fromRGB(42, 52, 68)
	track.BorderSizePixel = 0
	track.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	for _, bar in { track, fill } do
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = bar
	end

	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._accumulator += dt
		if self._accumulator < 0.1 then
			return
		end
		self._accumulator = 0

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local flying = player:GetAttribute("ActiveMobilityVehicleId")
		if
			not root
			or not root:IsA("BasePart")
			or not PlayerRole.IsHuman(player)
			or player:GetAttribute("RoundActive") ~= true
			or player:GetAttribute("PlacingGun") == true
			or (type(flying) == "string" and flying ~= "")
		then
			panel.Visible = false
			return
		end
		local nearest: Model? = nil
		local nearestDistance = NOTICE_RANGE
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			if not turret:IsA("Model") then
				continue
			end
			local distance = (turret:GetPivot().Position - root.Position).Magnitude
			local owned = turret:GetAttribute(TurretContract.Attribute.OwnerTeam)
				== PlayerRole.Human
			if owned and self._owned[turret] == false and distance < 90 then
				Sfx.Play("Capture", turret:GetPivot().Position)
			end
			self._owned[turret] = owned
			if distance < nearestDistance then
				nearest, nearestDistance = turret, distance
			end
		end
		for turret in self._owned do
			if not turret.Parent then
				self._owned[turret] = nil
			end
		end
		panel.Visible = nearest ~= nil
		local anchor = nearest and nearest:FindFirstChild("PromptAnchor", true)
		local camera = workspace.CurrentCamera
		if anchor and anchor:IsA("Attachment") and camera then
			-- Roblox hides a prompt whose anchor is off screen, and a gun this
			-- size is easily off screen when you stand beside it. Within reach,
			-- the anchor rides just ahead of the player instead.
			local pivot = (nearest :: Model):GetPivot().Position
			anchor.WorldPosition = if nearestDistance < PROMPT_REACH
				then root.Position + camera.CFrame.LookVector * 3
				else pivot + Vector3.new(0, 6, 0)
		end
		if nearest then
			local text, progress, color = describe(nearest)
			-- "Yours, undamaged" is not worth the middle of a phone screen.
			if HudScale.IsCompact() and progress >= 1 then
				panel.Visible = false
			end
			label.Text = text
			fill.Size = UDim2.fromScale(progress, 1)
			fill.BackgroundColor3 = color
		end
	end)
end

function TurretStatusController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return TurretStatusController
