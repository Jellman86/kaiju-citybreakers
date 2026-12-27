--!strict

-- Holding the jump button lights a commander's jetpack. A player's own body is
-- moved by their own device, so this only has to push it; the fuel is what keeps a
-- climb to one building's height. Everybody else's flames are lit from how their
-- body moves, which needs nothing sent over the network.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local ControlMode = require(script.Parent.Parent.ControlMode)
local JetpackRules = require(ReplicatedStorage.Shared.JetpackRules)
local DeepWater = require(script.Parent.Parent.World.DeepWater)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- In the air it burns. In the sea it is a pair of water jets, and only churns.
type Look = "Off" | "Fire" | "Foam"
type Flames = {
	pack: Instance,
	emitters: { [Look]: { ParticleEmitter } },
	loop: Sfx.LoopHandle?,
	rising: number,
	look: Look,
}

local player = Players.LocalPlayer
local LOOK_SECONDS = 0.1
-- Faster than any jump still is after this long in the air.
local RISING_SPEED = 26
local RISING_SECONDS = 0.3
local FLAME_RANGE = 700
-- Slower than this in the water and the jets are still.
local CHURNING_SPEED = 12
local FOAM_VOLUME = 0.3
local AIR_LABEL = "JETPACK (HOLD)"
local WATER_LABEL = "SWIM UP (HOLD)"
-- Lit for this long, they know how it works.
local LEARNT_SECONDS = 0.9

local JetpackController = {}

local flames = {} :: { [Model]: Flames }
local fuel = 1
local airborne = 0
local burning = false
local touchHeld = false
local walkSpeed: number? = nil
local pad: ActionPad.Pad? = nil
local inWater = false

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
local BUBBLE = "rbxassetid://97802141678799"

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

-- A rope of bubbles that opens out and slows down behind the swimmer.
local function churn(nozzle: Attachment): ParticleEmitter
	local foam = emitter(nozzle)
	foam.Texture = BUBBLE
	foam.LightInfluence = 0.3
	foam.Color = ColorSequence.new(Color3.fromRGB(226, 248, 252))
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1.5),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.Lifetime = NumberRange.new(0.7, 1.5)
	foam.Speed = NumberRange.new(9, 17)
	foam.Drag = 2.4
	foam.Acceleration = Vector3.new(0, 9, 0)
	foam.SpreadAngle = Vector2.new(15, 15)
	foam.Rotation = NumberRange.new(0, 360)
	foam.Rate = 38
	return foam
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
	local fire, foam = {}, {}
	local created: Flames = {
		pack = pack,
		emitters = { Off = {}, Fire = fire, Foam = foam } :: any,
		loop = nil,
		rising = 0,
		look = "Off",
	}
	for _, nozzle in pack:GetDescendants() do
		if nozzle:IsA("Attachment") and nozzle.Name == JetpackRules.NozzleName then
			for _, each in jet(nozzle) do
				table.insert(fire, each)
			end
			table.insert(foam, churn(nozzle))
		end
	end
	flames[character] = created
	return created
end

local function light(character: Model, root: BasePart, look: Look)
	local found = flamesOf(character)
	if not found then
		return
	end
	if found.look ~= look then
		found.look = look
		for kind, emitters in found.emitters do
			for _, each in emitters do
				each.Enabled = kind == look
			end
		end
		if found.loop then
			found.loop:Stop()
			found.loop = nil
		end
		if look ~= "Off" then
			local loop = Sfx.Loop("Jetpack", root.Position)
			found.loop = loop
			if loop and look == "Foam" then
				loop:SetVolume(FOAM_VOLUME)
			end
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
				label = if inWater then WATER_LABEL else AIR_LABEL,
				keys = { Enum.KeyCode.Space },
				pad = { Enum.KeyCode.ButtonA },
				-- It starts with an ordinary jump, which Roblox makes.
				share = true,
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
	-- Nobody can steer while they are being thrown head over heels.
	if
		not character
		or not humanoid
		or not root
		or not pad
		or character:GetAttribute(LaunchRules.TumbleAttribute)
		-- Nor out of a kaiju's fist.
		or character:GetAttribute(GrabRules.Attribute.HeldBy) ~= nil
		or ClimbRules.IsOn(character)
	then
		burning = false
		return
	end
	if inWater then
		-- The water jets need no fuel, and SwimController does the steering.
		fuel, burning = 1, false
		airborne = if JetpackController.IsHeld() then airborne + dt else 0
		restoreWalk(humanoid)
		if airborne > LEARNT_SECONDS then
			player:SetAttribute(JetpackRules.UsedAttribute, true)
		end
		return
	end
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	airborne = if grounded then 0 else airborne + dt
	local wants = JetpackController.IsHeld() and airborne > JetpackRules.LightAfterSeconds
	fuel, burning = JetpackRules.Step(fuel, wants, grounded, dt)
	if burning then
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity =
			Vector3.new(velocity.X, JetpackRules.Climb(velocity.Y, dt), velocity.Z)
		if not walkSpeed and humanoid.WalkSpeed > 0 then
			walkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = JetpackRules.AirSpeed
		end
		if
			player:GetAttribute(JetpackRules.UsedAttribute) ~= true
			and airborne > LEARNT_SECONDS
		then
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
		local isWet = WorldPlan.RegionAt(root.Position.X) == WorldPlan.Deep
			and not DeepWater.IsDry(root.Position)
		if isWet then
			local isNear = camera ~= nil
				and (root.Position - camera.CFrame.Position).Magnitude < FLAME_RANGE
			local swims = isNear
				and not humanoid.Sit
				and humanoid.FloorMaterial == Enum.Material.Air
				and not character:GetAttribute(LaunchRules.TumbleAttribute)
				and root.AssemblyLinearVelocity.Magnitude > CHURNING_SPEED
			light(character, root, if swims then "Foam" else "Off")
			continue
		end
		local lit = burning
		if owner ~= player then
			local found = flamesOf(character)
			if not found then
				continue
			end
			local rising = humanoid.FloorMaterial == Enum.Material.Air
				and not character:GetAttribute(LaunchRules.TumbleAttribute)
				and not humanoid.Sit
				and root.AssemblyLinearVelocity.Y > RISING_SPEED
			found.rising = if rising then found.rising + LOOK_SECONDS else 0
			lit = found.rising >= RISING_SECONDS
				and camera ~= nil
				and (root.Position - camera.CFrame.Position).Magnitude < FLAME_RANGE
		end
		light(character, root, if lit then "Fire" else "Off")
	end
	for character in flames do
		if not character:IsDescendantOf(workspace) then
			forget(character)
		end
	end
end

-- What is left in the tank, or nothing while there is no jetpack to use.
function JetpackController.Fuel(): number?
	return if pad and not inWater then fuel else nil
end

-- Whether the player is holding the button that lights it, however they do that here.
function JetpackController.IsHeld(): boolean
	return pad ~= nil and (pad:IsDown("jet") or (touchHeld and not PanelState.TakesInput()))
end

-- Swimming, it is a pair of water jets.
function JetpackController.SetInWater(isIn: boolean)
	inWater, airborne = isIn, 0
	if pad then
		pad:SetLabel("jet", if isIn then WATER_LABEL else AIR_LABEL)
	end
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
		clock += dt
		if clock >= LOOK_SECONDS then
			clock = 0
			drawFlames()
		end
	end)
end

return JetpackController
