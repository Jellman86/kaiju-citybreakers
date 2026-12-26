--!strict

-- A commander's own health, always in the same place at the bottom of the screen:
-- theirs on foot, with what is left in the jetpack, or that of the vehicle or gun
-- they are in. Roblox's small bar in the corner makes way for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Bar = require(script.Parent.Parent.Bar)
local ControlMode = require(script.Parent.Parent.ControlMode)
local HudScale = require(script.Parent.Parent.HudScale)
local JetpackController = require(script.Parent.JetpackController)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UiKit = require(script.Parent.Parent.UiKit)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local player = Players.LocalPlayer
local REFRESH_SECONDS = 0.05
local WIDTH = 250
local PLAIN, WITH_FUEL = 40, 52

local RIDE_NAMES: { [string]: string } = table.freeze({
	ArcadeHeli = "HELICOPTER",
	ScoutBuggy = "BUGGY",
})

local VitalsController = {}

local function find(tag: string, attribute: string, id: string): Instance?
	for _, model in CollectionService:GetTagged(tag) do
		if model:GetAttribute(attribute) == id then
			return model
		end
	end
	return nil
end

local function share(model: Instance?, health: string, most: string): number?
	local now = model and model:GetAttribute(health)
	local all = model and model:GetAttribute(most)
	return if type(now) == "number" and type(all) == "number" and all > 0 then now / all else nil
end

-- What to call it, how much is left, and what it is, so a change is noticed.
local function read(known: { [string]: Instance }): (string, number?, string)
	local mode, id = ControlMode.Get()
	if mode ~= "OnFoot" then
		local model = known[id]
		if not model or not model.Parent then
			local gun = mode == "Turret"
			local found = find(
				if gun then TurretContract.Tag else VehicleContract.Tag,
				if gun then TurretContract.Attribute.Id else VehicleContract.Attribute.Id,
				id
			)
			table.clear(known)
			if found then
				known[id] = found
			end
			model = found :: any
		end
		if mode == "Turret" then
			local kind = model and model:GetAttribute(TurretContract.Attribute.Archetype)
			local tier = model and model:GetAttribute(TurretContract.Attribute.Tier)
			return string.upper(TurretContract.Label(kind, tier)),
				share(model, TurretContract.Attribute.Health, TurretContract.Attribute.MaxHealth),
				id
		end
		local left =
			share(model, VehicleContract.Attribute.Health, VehicleContract.Attribute.MaxHealth)
		if mode == "Mobility" then
			local kind = player:GetAttribute("ActiveMobilityKind")
			if kind == "ArcadeHeli" and MapRoster.InPlay().id == "deep" then
				return "SUBMARINE", left, id
			elseif MapRoster.InPlay().id == "moon" then
				return if kind == "ArcadeHeli" then "HOPPER" else "MOON ROVER", left, id
			end
			return RIDE_NAMES[tostring(kind)] or "BUGGY", left, id
		end
		local unit = UnitContract.Get(
			tostring(model and model:GetAttribute(UnitContract.VehicleAttribute.Unit))
		)
		return if unit
			then string.upper(UnitContract.Label(unit, MapRoster.InPlay().id))
			else "VEHICLE",
			left,
			id
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return "YOU",
		if humanoid and humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else nil,
		"OnFoot"
end

function VitalsController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "VitalsHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Size = UDim2.fromOffset(WIDTH, PLAIN)
	panel.BackgroundColor3 = UiKit.Color.Ink
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	UiKit.Corner(panel, 10)
	HudScale.Attach(panel, 0.75)
	HudScale.Bind(panel, function()
		panel.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, -35, 1, -58)
			else UDim2.new(0.5, 0, 1, -76)
	end)
	local name =
		UiKit.Label(panel, UDim2.fromOffset(12, 5), UDim2.new(1, -24, 0, 16), 12, UiKit.Color.Text)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextWrapped = false
	local number =
		UiKit.Label(panel, UDim2.fromOffset(12, 5), UDim2.new(1, -24, 0, 16), 12, UiKit.Color.Text)
	number.TextXAlignment = Enum.TextXAlignment.Right
	local health = Bar.New(panel, UDim2.fromOffset(12, 25), UDim2.new(1, -24, 0, 9))
	local fuel = Bar.New(panel, UDim2.fromOffset(12, 39), UDim2.new(1, -24, 0, 6))
	gui.Parent = player:WaitForChild("PlayerGui")

	local known = {} :: { [string]: Instance }
	local last = ""
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < REFRESH_SECONDS then
			return
		end
		clock = 0
		local wanted = PlayerRole.IsHuman(player)
			and player:GetAttribute("RoundActive") == true
			and player:GetAttribute("PlacingGun") ~= true
			and not PanelState.IsOpen()
			and not PanelState.IsDown()
			and player:GetAttribute("NeedsEvacuation") ~= true
		if not wanted then
			panel.Visible = false
			last = ""
			return
		end
		local what, left, key = read(known)
		if not left then
			panel.Visible = false
			last = ""
			return
		end
		local switched = key ~= last
		last = key
		name.Text = what
		number.Text = `{math.ceil(math.clamp(left, 0, 1) * 100)}%`
		health.Set(left, Bar.HealthColor(left), switched)
		local tank = if key == "OnFoot" then JetpackController.Fuel() else nil
		fuel.frame.Visible = tank ~= nil
		panel.Size = UDim2.fromOffset(WIDTH, if tank then WITH_FUEL else PLAIN)
		if tank then
			fuel.Set(tank, if tank > 0.25 then UiKit.Color.Cyan else Bar.Color.Bad, true)
		end
		panel.Visible = true
	end)

	-- Those corners of the screen are ours: the list of players would lie over the
	-- settings and the map. It is still in the Roblox menu.
	task.spawn(function()
		for _ = 1, 20 do
			local done = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if done then
				return
			end
			task.wait(0.5)
		end
	end)
end

return table.freeze(VitalsController)
