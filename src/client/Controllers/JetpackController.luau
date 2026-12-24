--!strict

-- Holding the jump button lights a commander's jetpack. A player's own body is
-- moved by their own device, so this only has to push it; the fuel is what keeps a
-- climb to one building's height. Everybody else's flames are lit from how their
-- body moves, which needs nothing sent over the network.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local ControlMode = require(script.Parent.Parent.ControlMode)
local HudScale = require(script.Parent.Parent.HudScale)
local JetpackRules = require(ReplicatedStorage.Shared.JetpackRules)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

type Flames = {
	pack: Instance,
	emitters: { ParticleEmitter },
	loop: Sfx.LoopHandle?,
	rising: number,
	lit: boolean,
}

local player = Players.LocalPlayer
local LOOK_SECONDS = 0.1
-- Faster than any jump still is after this long in the air.
local RISING_SPEED = 26
local RISING_SECONDS = 0.3
local FLAME_RANGE = 700

local JetpackController = {}

local flames = {} :: { [Model]: Flames }
local fuel = 1
local airborne = 0
local burning = false
local touchHeld = false
local walkSpeed: number? = nil
local pad: ActionPad.Pad? = nil
local bar: Frame, fill: Frame

local function body(owner: Player): (Model?, Humanoid?, BasePart?)
	local character = owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, humanoid, root
	end
	return nil, nil, nil
end

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function emitter(parent: Instance): ParticleEmitter
	local created = Instance.new("ParticleEmitter")
	created.LightInfluence = 0
	created.EmissionDirection = Enum.NormalId.Top
	created.Enabled = false
	created.Parent = parent
	return created
end

-- A hot blue-white jet that burns out to orange, and the smoke it leaves behind.
local function jet(nozzle: Attachment): { ParticleEmitter }
	local fire = emitter(nozzle)
	fire.Texture = FIRE
	fire.LightEmission = 0.9
	fire.Brightness = 2.5
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 225, 255)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 226, 140)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 96, 28)),
	})
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.3, 1.5),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	fire.Transparency = NumberSequence.new(0, 0.75)
	fire.Lifetime = NumberRange.new(0.14, 0.22)
	fire.Speed = NumberRange.new(14, 19)
	fire.SpreadAngle = Vector2.new(4, 4)
	fire.Rotation = NumberRange.new(0, 360)
	fire.Rate = 75
	-- Stays on the nozzle however fast its owner climbs.
	fire.LockedToPart = true
	local smoke = emitter(nozzle)
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(214, 220, 228))
	smoke.LightInfluence = 0.6
	smoke.Size = NumberSequence.new(0.7, 2.6)
	smoke.Transparency = NumberSequence.new(0.7, 1)
	smoke.Lifetime = NumberRange.new(0.5, 0.8)
	smoke.Speed = NumberRange.new(6, 9)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.Rate = 14
	return { fire, smoke }
end

local function flamesOf(character: Model): Flames?
	local known = flames[character]
	if known and known.pack.Parent then
		return known
	end
	local pack = character:FindFirstChild(JetpackRules.PackName)
	if not pack then
		return nil
	end
	local created: Flames = { pack = pack, emitters = {}, loop = nil, rising = 0, lit = false }
	for _, nozzle in pack:GetDescendants() do
		if nozzle:IsA("Attachment") and nozzle.Name == JetpackRules.NozzleName then
			for _, each in jet(nozzle) do
				table.insert(created.emitters, each)
			end
		end
	end
	flames[character] = created
	return created
end

local function light(character: Model, root: BasePart, lit: boolean)
	local found = flamesOf(character)
	if not found then
		return
	end
	if found.lit ~= lit then
		found.lit = lit
		for _, each in found.emitters do
			each.Enabled = lit
		end
		if lit then
			found.loop = Sfx.Loop("Jetpack", root.Position)
		elseif found.loop then
			found.loop:Stop()
			found.loop = nil
		end
	elseif found.loop then
		found.loop:MoveTo(root.Position)
	end
end

local function forget(character: Model)
	local found = flames[character]
	if found then
		if found.loop then
			found.loop:Stop()
		end
		flames[character] = nil
	end
end

local function restoreWalk(humanoid: Humanoid?)
	if walkSpeed and humanoid and humanoid.WalkSpeed == JetpackRules.AirSpeed then
		humanoid.WalkSpeed = walkSpeed
	end
	walkSpeed = nil
end

local function canFly(): boolean
	return player:GetAttribute("RoundActive") == true
		and PlayerRole.IsHuman(player)
		and ControlMode.Get() == "OnFoot"
		and not PanelState.IsDown()
end

local function sync()
	local wanted = canFly()
	if wanted and not pad then
		pad = ActionPad.Open("Jetpack", ActionPad.Priority.OnFoot, {
			{
				id = "jet",
				label = "JETPACK (HOLD)",
				keys = { Enum.KeyCode.Space },
				pad = { Enum.KeyCode.ButtonA },
				pressed = function()
					-- This pad takes the button, so the jump it starts with is made here.
					local _, humanoid = body(player)
					if humanoid then
						humanoid.Jump = true
					end
				end,
			},
		})
	elseif not wanted and pad then
		pad:Close()
		pad = nil
		burning = false
	end
end

local function fly(dt: number)
	local character, humanoid, root = body(player)
	if not character or not humanoid or not root or not pad then
		burning = false
		return
	end
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	airborne = if grounded then 0 else airborne + dt
	local held = (pad :: ActionPad.Pad):IsDown("jet") or (touchHeld and not PanelState.TakesInput())
	local wants = held and airborne > JetpackRules.LightAfterSeconds
	fuel, burning = JetpackRules.Step(fuel, wants, grounded, dt)
	if burning then
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity =
			Vector3.new(velocity.X, JetpackRules.Climb(velocity.Y, dt), velocity.Z)
		if not walkSpeed and humanoid.WalkSpeed > 0 then
			walkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = JetpackRules.AirSpeed
		end
		if player:GetAttribute(JetpackRules.UsedAttribute) ~= true and airborne > 0.9 then
			player:SetAttribute(JetpackRules.UsedAttribute, true)
		end
	elseif grounded and walkSpeed then
		restoreWalk(humanoid)
	end
end

local function drawFlames()
	local camera = workspace.CurrentCamera
	for _, owner in Players:GetPlayers() do
		local character, humanoid, root = body(owner)
		if not character or not humanoid or not root then
			continue
		end
		local lit = burning
		if owner ~= player then
			local found = flamesOf(character)
			if not found then
				continue
			end
			local rising = humanoid.FloorMaterial == Enum.Material.Air
				and not humanoid.Sit
				and root.AssemblyLinearVelocity.Y > RISING_SPEED
			found.rising = if rising then found.rising + LOOK_SECONDS else 0
			lit = found.rising >= RISING_SECONDS
				and camera ~= nil
				and (root.Position - camera.CFrame.Position).Magnitude < FLAME_RANGE
		end
		light(character, root, lit)
	end
	for character in flames do
		if not character:IsDescendantOf(workspace) then
			forget(character)
		end
	end
end

local function buildBar()
	local gui = Instance.new("ScreenGui")
	gui.Name = "JetpackHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 7
	gui.Parent = player:WaitForChild("PlayerGui")
	bar = Instance.new("Frame")
	bar.Name = "Fuel"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.7)
	bar.Size = UDim2.fromOffset(150, 10)
	bar.BackgroundColor3 = Color3.fromRGB(13, 18, 28)
	bar.BackgroundTransparency = 0.25
	bar.Visible = false
	bar.Parent = gui
	HudScale.Attach(bar, 0.85)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = bar
	fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Position = UDim2.fromOffset(2, 2)
	fill.Size = UDim2.new(1, -4, 1, -4)
	fill.Parent = bar
	corner:Clone().Parent = fill
end

-- Roblox's own jump button, on a touch screen.
local function watchTouchJump()
	local playerGui = player:WaitForChild("PlayerGui")
	local function watch(instance: Instance)
		if instance.Name ~= "JumpButton" or not instance:IsA("GuiObject") then
			return
		end
		instance.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			touchHeld = true
			local connection: RBXScriptConnection
			connection = input.Changed:Connect(function()
				if
					input.UserInputState == Enum.UserInputState.End
					or input.UserInputState == Enum.UserInputState.Cancel
				then
					touchHeld = false
					connection:Disconnect()
				end
			end)
		end)
	end
	playerGui.DescendantAdded:Connect(watch)
	for _, instance in playerGui:GetDescendants() do
		watch(instance)
	end
end

function JetpackController.Start()
	buildBar()
	task.spawn(watchTouchJump)
	ControlMode.OnChanged(sync)
	for _, attribute in { "RoundActive", PlayerRole.Attribute, "RespawnAt" } do
		player:GetAttributeChangedSignal(attribute):Connect(sync)
	end
	player.CharacterAdded:Connect(function()
		fuel, airborne, burning, walkSpeed = 1, 0, false, nil
		sync()
	end)
	sync()
	RunService.PreSimulation:Connect(fly)
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		bar.Visible = pad ~= nil and fuel < 0.995 and not PanelState.TakesInput()
		fill.Size = UDim2.new(math.max(0.02, fuel), -4, 1, -4)
		fill.BackgroundColor3 = Color3.fromRGB(255, 96, 72)
			:Lerp(Color3.fromRGB(62, 214, 200), math.min(1, fuel * 2))
		clock += dt
		if clock >= LOOK_SECONDS then
			clock = 0
			drawFlames()
		end
	end)
end

return JetpackController
