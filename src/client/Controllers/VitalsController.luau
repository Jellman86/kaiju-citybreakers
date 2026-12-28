--!strict

-- A player's own health, always in the same place. A commander's is on a plate at the
-- bottom left: theirs on foot, with what is left in the jetpack, or that of the vehicle
-- or gun they are in. A kaiju has its face, its name and its evolutions at the top left.
-- Roblox's small bar in the corner makes way for both.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local AwarenessController = require(script.Parent.AwarenessController)
local Bar = require(script.Parent.Parent.Bar)
local ControlMode = require(script.Parent.Parent.ControlMode)
local HudScale = require(script.Parent.Parent.HudScale)
local JetpackController = require(script.Parent.JetpackController)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UiKit = require(script.Parent.Parent.UiKit)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local player = Players.LocalPlayer
local REFRESH_SECONDS = 0.05
local C = Look.Color
local WIDTH = 276
local PLAIN, WITH_FUEL = 66, 84

-- As the prompt they were bought at has it (JetService).
local JET_NAMES: { [string]: string } =
	table.freeze({ island = "FIGHTER JET", deep = "ATTACK DART", moon = "STARFIGHTER" })
local RIDE_NAMES: { [string]: string } = table.freeze({
	ArcadeHeli = "HELICOPTER",
	ScoutBuggy = "BUGGY",
})

-- What is drawn as a helicopter, of everything there is to ride.
local FLYING: { [string]: boolean } = table.freeze({
	HELICOPTER = true,
	GUNSHIP = true,
	HOPPER = true,
	["TETHER GUNSHIP"] = true,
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
		if ControlMode.IsInJet() then
			return JET_NAMES[MapRoster.InPlay().id] or JET_NAMES.island, left, id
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

-- Who you are, how you are and how far you have come. Returns what keeps it up to date.
local function buildKaiju(gui: ScreenGui): () -> ()
	local corner = Instance.new("Frame")
	corner.Name = "Kaiju"
	corner.Position = UDim2.fromOffset(10, 8)
	corner.Size = UDim2.fromOffset(400, 98)
	corner.BackgroundTransparency = 1
	corner.Visible = false
	corner.Parent = gui
	HudScale.Attach(corner, 0.72)
	MarkerLayer.KeepClear(corner)
	local name = UiKit.Label(
		corner,
		UDim2.fromOffset(100, 0),
		UDim2.fromOffset(300, 42),
		42,
		C.Bone,
		Look.Face.Shout
	)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextWrapped = false
	Look.Outline(name, 5)
	local health = Bar.Torn(corner, UDim2.fromOffset(82, 38), UDim2.fromOffset(310, 34))
	local left = UiKit.Label(
		corner,
		UDim2.fromOffset(292, 42),
		UDim2.fromOffset(84, 24),
		24,
		C.Bone,
		Look.Face.Shout
	)
	left.TextXAlignment = Enum.TextXAlignment.Right
	left.ZIndex = 4
	Look.Outline(left, 3)
	local disc = Look.Shape(corner, "Disc")
	disc.Position = UDim2.fromOffset(0, 0)
	disc.Size = UDim2.fromOffset(98, 98)
	disc.ZIndex = 2
	local face = Instance.new("ImageLabel")
	face.Name = "Face"
	face.BackgroundColor3 = C.Soot
	face.BorderSizePixel = 0
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(0.8, 0.8)
	face.ScaleType = Enum.ScaleType.Crop
	face.Parent = disc
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = face
	-- A claw for every evolution there is to win, painted once it is won.
	local claws = {} :: { ImageLabel }
	for index = 1, #EconomyContract.EvolutionThresholds do
		local back = Look.Icon(corner, "Claw", 32, C.Ink)
		back.Position = UDim2.fromOffset(100 + (index - 1) * 36, 71)
		back.ZIndex = 2
		local claw = Look.Icon(back, "Claw", 24, C.Slate)
		claw.AnchorPoint = Vector2.new(0.5, 0.5)
		claw.Position = UDim2.fromScale(0.5, 0.5)
		claws[index] = claw
	end
	-- In the room to the right of the claws.
	local updateSeen =
		AwarenessController.Tag(corner, UDim2.fromOffset(224, 69), UDim2.fromOffset(160, 34))
	local wasEvolved = 0
	return function()
		local shown = PlayerRole.IsKaiju(player)
			and player:GetAttribute("RoundActive") == true
			and not PanelState.IsOpen()
			and player:GetAttribute(PanelState.CardsUp) ~= true
		corner.Visible = shown
		if not shown then
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
		local accent = KaijuForm.Of(character).accent
		name.Text = string.upper(kind.name)
		if face.Image ~= kind.portrait then
			face.Image = kind.portrait
		end
		disc.ImageColor3 = accent
		local whole = if humanoid and humanoid.MaxHealth > 0
			then humanoid.Health / humanoid.MaxHealth
			else 0
		health.Set(whole, C.Red)
		updateSeen(whole, accent)
		left.Text = `{math.ceil(math.clamp(whole, 0, 1) * 100)}%`
		local evolved = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
		local level = if type(evolved) == "number" then evolved else 0
		for index, claw in claws do
			claw.ImageColor3 = if index <= level then accent else C.Slate
			if index <= level and index > wasEvolved then
				Look.Pop(claw, 2.6, 0.5)
			end
		end
		wasEvolved = level
	end
end

function VitalsController.Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "VitalsHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 14, 1, -12)
	panel.Size = UDim2.fromOffset(WIDTH, PLAIN)
	panel.Visible = false
	panel.Parent = gui
	Look.Dress(panel, "Info")
	MarkerLayer.KeepClear(panel)
	HudScale.Attach(panel, 0.58)
	HudScale.Bind(panel, function()
		-- The thumb that walks has that corner on a touch screen.
		if HudScale.IsTouch() then
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Position = UDim2.new(
				0.5,
				if HudScale.IsCompact() then -35 else 0,
				1,
				-104 * HudScale.Get(0.72)
			)
		else
			panel.AnchorPoint = Vector2.new(0, 1)
			panel.Position = UDim2.new(0, 14, 1, -12)
		end
	end)
	local picture = Look.Icon(panel, "Person", 40, C.Ink)
	picture.AnchorPoint = Vector2.new(0, 0.5)
	picture.Position = UDim2.new(0, 14, 0.5, -2)
	local function words(align: Enum.TextXAlignment): TextLabel
		local label = UiKit.Label(
			panel,
			UDim2.fromOffset(64, 9),
			UDim2.new(1, -84, 0, 20),
			18,
			C.Ink,
			Look.Face.Plate
		)
		label.TextXAlignment = align
		label.TextWrapped = false
		return label
	end
	local name, number = words(Enum.TextXAlignment.Left), words(Enum.TextXAlignment.Right)
	local health = Bar.New(panel, UDim2.fromOffset(66, 34), UDim2.new(1, -88, 0, 14))
	local fuel = Bar.New(panel, UDim2.fromOffset(66, 56), UDim2.new(1, -88, 0, 8))
	local updateKaiju = buildKaiju(gui)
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
		updateKaiju()
		local wanted = PlayerRole.IsHuman(player)
			and player:GetAttribute("RoundActive") == true
			and player:GetAttribute("PlacingGun") ~= true
			and not PanelState.IsOpen()
			and not PanelState.IsDown()
			and player:GetAttribute(PanelState.Held) ~= true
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
		if switched then
			local mode = ControlMode.Get()
			Look.SetIcon(
				picture,
				if key == "OnFoot"
					then "Person"
					elseif mode == "Turret" then "MachineGun"
					elseif ControlMode.IsInJet() then "Strike"
					elseif FLYING[what] then "Gunship"
					elseif what == "SUBMARINE" then "Submarine"
					elseif mode == "Mobility" then "Buggy"
					else "Tank"
			)
		end
		number.Text = `{math.ceil(math.clamp(left, 0, 1) * 100)}%`
		health.Set(left, Bar.HealthColor(left), switched)
		local tank = if key == "OnFoot" then JetpackController.Fuel() else nil
		fuel.frame.Visible = tank ~= nil
		panel.Size = UDim2.fromOffset(WIDTH, if tank then WITH_FUEL else PLAIN)
		if tank then
			fuel.Set(tank, if tank > 0.25 then C.Orange else Bar.Color.Bad, true)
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
