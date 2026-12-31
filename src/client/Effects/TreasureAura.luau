--!strict

-- Shows on the kaiju's own body what it was first to (TreasureRules): burning fists, a
-- ring of boulders, or a ring of stars. Commanders should see it coming.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local HOT, WARM = Color3.fromRGB(255, 214, 96), Color3.fromRGB(255, 92, 18)
local STAR = Color3.fromRGB(255, 226, 120)
local STONE = Color3.fromRGB(150, 146, 140)
local COUNT = 6
-- Round its hips, in studs at the size it is made, and how fast.
local REACH, HEIGHT, SPIN = 20, 4, 0.9

type Aura = {
	character: Model,
	power: string,
	-- What goes round it, and what hangs on its hands.
	orbit: { BasePart },
	held: { Instance },
}

local TreasureAura = {}

local current: Aura? = nil

local function clear()
	local aura = current
	if aura then
		current = nil
		for _, thing in aura.orbit do
			thing:Destroy()
		end
		for _, thing in aura.held do
			thing:Destroy()
		end
	end
end

local function burn(hand: BasePart, scale: number, held: { Instance })
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "FireFist"
	fire.Texture = FIRE
	fire.Color = ColorSequence.new(HOT, WARM)
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Brightness = 3
	fire.Shape = Enum.ParticleEmitterShape.Sphere
	fire.Speed = NumberRange.new(4, 10)
	fire.Acceleration = Vector3.new(0, 26, 0)
	fire.Lifetime = NumberRange.new(0.35, 0.7)
	fire.Rotation = NumberRange.new(0, 360)
	fire.RotSpeed = NumberRange.new(-90, 90)
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 4 * scale),
		NumberSequenceKeypoint.new(0.3, 6.5 * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	fire.Transparency = NumberSequence.new(0.1, 1)
	fire.Rate = if Players.LocalPlayer:GetAttribute("ReducedEffects") == true then 10 else 34
	fire.Parent = hand
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Range = 34
	light.Brightness = 2.4
	light.Parent = hand
	table.insert(held, fire)
	table.insert(held, light)
end

local function build(character: Model, power: string): Aura
	local scale = KaijuForm.Of(character).scale
	local aura: Aura = { character = character, power = power, orbit = {}, held = {} }
	if power == "FireFists" then
		for _, name in { "LeftHand", "RightHand" } do
			local hand = character:FindFirstChild(name)
			if hand and hand:IsA("BasePart") then
				burn(hand, scale, aura.held)
			end
		end
	else
		for index = 1, COUNT do
			local part: BasePart
			if power == "StoneSkin" then
				part = PropPieces.Place(
					"ReefRock",
					CFrame.new(0, -500, 0),
					Workspace,
					(0.3 + index % 3 * 0.09) * scale
				)
				part.Color = STONE
			else
				local star = Instance.new("Part")
				star.Shape = Enum.PartType.Ball
				star.Size = Vector3.one * (2.2 + index % 2 * 0.9) * scale
				star.Material = Enum.Material.Neon
				star.Color = STAR
				local light = Instance.new("PointLight")
				light.Color = STAR
				light.Range = 22
				light.Brightness = 1.6
				light.Parent = star
				star.Parent = Workspace
				part = star
			end
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			table.insert(aura.orbit, part)
		end
	end
	return aura
end

local function turn()
	local aura = current
	if not aura or #aura.orbit == 0 then
		return
	end
	local root = aura.character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local scale = KaijuForm.Of(aura.character).scale
	local now = os.clock()
	for index, part in aura.orbit do
		local angle = now * SPIN + index / COUNT * math.pi * 2
		local rise = math.sin(now * 1.3 + index * 1.7) * 3
		part:PivotTo(
			CFrame.new(
				root.Position
					+ Vector3.new(
							math.cos(angle) * REACH,
							HEIGHT + rise,
							math.sin(angle) * REACH
						)
						* scale
			) * CFrame.Angles(now * 0.7 + index, now * 0.5, index)
		)
	end
end

-- Call it a few times a second with whichever kaiju is about, if there is one.
function TreasureAura.Update(character: Model?)
	local power = if character then character:GetAttribute(TreasureRules.PowerAttribute) else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local isShown = type(power) == "string" and humanoid ~= nil and humanoid.Health > 0
	local aura = current
	if aura and (not isShown or aura.character ~= character or aura.power ~= power) then
		clear()
		aura = nil
	end
	if isShown and not aura and character and type(power) == "string" then
		current = build(character, power)
	end
end

function TreasureAura.Start()
	RunService.Heartbeat:Connect(turn)
end

return table.freeze(TreasureAura)
