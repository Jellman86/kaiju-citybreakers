--!strict

-- Tells a commander what the nearest gun or factory needs from them: how to take
-- it, how the capture is going, or how much punishment it can still stand.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bar = require(script.Parent.Parent.Bar)
local ControlMode = require(script.Parent.Parent.ControlMode)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local player = Players.LocalPlayer

-- Inside the 30 studs at which the server accepts a gunner.
local PROMPT_REACH = 28
local NOTICE_RANGE = 46
local FACTORY_RANGE = 46
local BLUE = Color3.fromRGB(65, 177, 255)
local AMBER = Color3.fromRGB(255, 186, 62)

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

local function yardOf(factory: Model): Vector3
	local zone = factory:FindFirstChild(FactoryContract.Authoring.CaptureZoneName, true)
	return if zone and zone:IsA("BasePart") then zone.Position else factory:GetPivot().Position
end

-- Words, how full the bar is, and its colour. Nothing for a factory that is
-- already ours: its own console says the rest.
local function describe(model: Model): (string?, number, Color3)
	if CollectionService:HasTag(model, FactoryContract.Tag) then
		local attribute = FactoryContract.Attribute
		local state = model:GetAttribute(attribute.State)
		if
			state == FactoryContract.State.Destroyed
			or model:GetAttribute(attribute.OwnerTeam) == FactoryContract.Team.Human
			or model:GetAttribute("HomeCityId") ~= player:GetAttribute("AssignedCityId")
		then
			return nil, 0, AMBER
		end
		local progress = numberAttribute(model, attribute.CaptureProgress, 0)
		if state == FactoryContract.State.Capturing then
			return `CAPTURING FACTORY  •  {math.floor(progress * 100)}%`, progress, BLUE
		end
		return "FACTORY  •  STAND IN THE RING", progress, AMBER
	end
	local attributes = TurretContract.Attribute
	local archetype = model:GetAttribute(attributes.Archetype)
	local tier = numberAttribute(model, attributes.Tier, 1)
	local name = string.upper(TurretContract.Label(archetype, tier))
	local health = numberAttribute(model, attributes.Health, 1)
	local maximum = math.max(1, numberAttribute(model, attributes.MaxHealth, 1))
	if health <= 0 then
		return if model:GetAttribute(attributes.CanRebuild) == true
			then `{name}  •  DESTROYED`
			else `{name}  •  TOO DANGEROUS TO REBUILD`,
			0,
			Bar.Color.Bad
	end
	if model:GetAttribute(attributes.OwnerTeam) == PlayerRole.Human then
		local share = health / maximum
		return `{name}  •  TIER {tier}  •  {math.ceil(share * 100)}%`,
			share,
			Bar.HealthColor(share)
	end
	if model:GetAttribute(attributes.CaptureState) == TurretContract.State.Capturing then
		local progress = numberAttribute(model, attributes.CaptureProgress, 0)
		return `CAPTURING {name}  •  {math.floor(progress * 100)}%`, progress, BLUE
	end
	return `{name}  •  STAND IN THE RING`, 0, AMBER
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
	panel.Size = UDim2.fromOffset(330, 44)
	panel.BackgroundColor3 = Color3.fromRGB(13, 18, 28)
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	HudScale.Attach(panel, 0.85)
	HudScale.Bind(panel, function()
		panel.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, -35, 1, -100)
			else UDim2.new(0.5, 0, 1, -138)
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

	local bar = Bar.New(panel, UDim2.fromOffset(12, 28), UDim2.new(1, -24, 0, 8))
	local shown: Model? = nil

	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._accumulator += dt
		if self._accumulator < 0.1 then
			return
		end
		self._accumulator = 0

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not root
			or not root:IsA("BasePart")
			or not PlayerRole.IsHuman(player)
			or player:GetAttribute("RoundActive") ~= true
			or player:GetAttribute("PlacingGun") == true
			-- Its own health is on the panel below while somebody is on it.
			or ControlMode.Get() ~= "OnFoot"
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
		for _, factory in CollectionService:GetTagged(FactoryContract.Tag) do
			local distance = if factory:IsA("Model") and describe(factory)
				then (yardOf(factory) - root.Position).Magnitude
				else math.huge
			if distance < math.min(nearestDistance, FACTORY_RANGE) then
				nearest, nearestDistance = factory :: Model, distance
			end
		end
		panel.Visible = nearest ~= nil
		local anchor = nearest
			and CollectionService:HasTag(nearest, TurretContract.Tag)
			and nearest:FindFirstChild("PromptAnchor", true)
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
			local text, progress, color = describe(nearest :: Model)
			-- A phone needs the room for what can be done with the gun.
			if
				HudScale.IsCompact()
				and (
					nearest:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
					or nearest:GetAttribute(TurretContract.Attribute.CanRebuild) == true
				)
			then
				panel.Visible = false
			end
			label.Text = text or ""
			bar.Set(progress, color, shown ~= nearest)
			shown = nearest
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
