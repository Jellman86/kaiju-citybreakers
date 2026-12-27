--!strict

-- The weapon in every commander's hand. Each client puts it there and raises the
-- arm for itself, from what the server says each player has equipped, so nothing
-- about it is trusted or sent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local JetpackRules = require(ReplicatedStorage.Shared.JetpackRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sights = require(script.Parent.Parent.Sights)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)

type Look = { scale: number, muzzle: Vector3, kick: number, flash: number }
type Held = {
	character: Model,
	weaponId: string,
	model: Model,
	body: BasePart,
	muzzle: Attachment,
	flash: ParticleEmitter,
	light: PointLight,
	-- The three joints of the right arm, and the torso it hangs from.
	shoulder: any,
	elbow: any,
	wrist: any,
	-- The rest of the body, which only does anything while it hangs on to a kaiju.
	limbs: { [string]: any },
	-- 0 is carried, 1 is levelled at `aim`.
	raised: number,
	raisedUntil: number,
	aim: Vector3,
	kick: number,
	litUntil: number,
}

local HeldWeapon = {}

-- The muzzle is measured from the fist, before scaling.
local LOOKS: { [string]: Look } = table.freeze({
	Blaster = { scale = 1, muzzle = Vector3.new(0, 0.66, -2.05), kick = 0.16, flash = 1.1 },
	Longshot = { scale = 0.86, muzzle = Vector3.new(0, 0.66, -3.9), kick = 0.4, flash = 2 },
	Launcher = { scale = 0.92, muzzle = Vector3.new(0, 0.92, -2.2), kick = 0.5, flash = 2.6 },
	Designator = { scale = 1, muzzle = Vector3.new(0, 0.78, -1.62), kick = 0, flash = 0 },
	Railgun = { scale = 1, muzzle = Vector3.new(0, 0.76, -3.6), kick = 0.5, flash = 2.4 },
	Trident = { scale = 1, muzzle = Vector3.new(0, 0.68, -3.98), kick = 0.2, flash = 1.6 },
	RayGun = { scale = 1, muzzle = Vector3.new(0, 0.86, -2), kick = 0.08, flash = 1.2 },
})
local MODEL_NAME = "HeldWeapon"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local RAISED_SECONDS = 1.4
-- How often to see who should be holding what.
local REFRESH_SECONDS = 1 / 15
-- How far from straight ahead the arm will follow the aim.
local REACH_DEGREES = 78
local RANGE = 420
local GRIP_JOINTS = {
	"Waist",
	"Neck",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
	"RightHip",
	"RightKnee",
	"RightAnkle",
}

local held = {} :: { [Player]: Held }
local aimOfLocal: (() -> Vector3)? = nil

local function joint(character: Model, name: string): any
	local found = character:FindFirstChild(name, true)
	return if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint"))
		then found
		else nil
end

local function drop(owner: Player)
	local current = held[owner]
	if current then
		held[owner] = nil
		current.model:Destroy()
	end
end

local function take(owner: Player, character: Model, weaponId: string)
	drop(owner)
	local hand = character:FindFirstChild("RightHand")
	local grip = hand and hand:FindFirstChild("RightGripAttachment")
	local look = LOOKS[weaponId]
	if not hand or not hand:IsA("BasePart") or not look then
		return
	end
	local frame = if grip and grip:IsA("Attachment")
		then hand.CFrame * grip.CFrame
		else hand.CFrame * CFrame.Angles(-math.pi / 2, 0, 0)
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local weapon = WeaponContract.Get(weaponId) :: WeaponContract.Definition
	local body, lit = PropPieces.PlaceLit(weaponId, frame, model, weapon.color, look.scale)
	for _, part in { body, lit } do
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Parent = body
	muzzle.WorldCFrame = frame * CFrame.new(look.muzzle * look.scale)
	local flash = Instance.new("ParticleEmitter")
	flash.Texture = FIRE
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Brightness = 3
	flash.Color = ColorSequence.new(weapon.color:Lerp(Color3.new(1, 1, 1), 0.5), weapon.color)
	flash.Size = NumberSequence.new(look.flash, look.flash * 0.4)
	flash.Transparency = NumberSequence.new(0, 1)
	flash.Lifetime = NumberRange.new(0.06, 0.12)
	flash.Speed = NumberRange.new(4, 10)
	flash.SpreadAngle = Vector2.new(14, 14)
	flash.Rotation = NumberRange.new(0, 360)
	flash.EmissionDirection = Enum.NormalId.Front
	flash.Rate = 0
	flash.Parent = muzzle
	local light = Instance.new("PointLight")
	light.Color = weapon.color
	light.Range = 12
	light.Brightness = 2.5
	light.Enabled = false
	light.Parent = body
	model.Parent = character
	local limbs = {} :: { [string]: any }
	for _, name in GRIP_JOINTS do
		limbs[name] = joint(character, name)
	end
	held[owner] = {
		character = character,
		weaponId = weaponId,
		model = model,
		body = body,
		muzzle = muzzle,
		flash = flash,
		light = light,
		shoulder = joint(character, "RightShoulder"),
		elbow = joint(character, "RightElbow"),
		wrist = joint(character, "RightWrist"),
		limbs = limbs,
		raised = 0,
		raisedUntil = 0,
		aim = Vector3.zAxis,
		kick = 0,
		litUntil = 0,
	}
end

local function busy(owner: Player): boolean
	for _, attribute in { "ActiveVehicleId", "ActiveMobilityVehicleId", "ActiveTurretId" } do
		local id = owner:GetAttribute(attribute)
		if type(id) == "string" and id ~= "" then
			return true
		end
	end
	return false
end

-- Gives everybody the weapon they should have.
local function refresh()
	local camera = workspace.CurrentCamera
	for _, owner in Players:GetPlayers() do
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local wanted: string? = nil
		if
			character
			and root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and PlayerRole.IsHuman(owner)
			-- The pack is only worn in a round, and so is the weapon.
			and character:FindFirstChild(JetpackRules.PackName)
			and not busy(owner)
			and camera
			and (root.Position - camera.CFrame.Position).Magnitude < RANGE
		then
			wanted = WeaponContract.Equipped(owner).id
		end
		local current = held[owner]
		if not wanted then
			drop(owner)
		elseif
			not current
			or current.weaponId ~= wanted
			or current.character ~= character
			or not current.model.Parent
		then
			take(owner, character :: Model, wanted)
		end
	end
end

-- Turns one joint so that the part it carries ends up facing the way asked.
local function face(motor: any, rotation: CFrame, blend: number)
	local parent: CFrame, child: CFrame
	if motor:IsA("Motor6D") then
		if not motor.Part0 then
			return
		end
		parent, child = motor.Part0.CFrame * motor.C0, motor.C1
	else
		if not motor.Attachment0 or not motor.Attachment1 then
			return
		end
		parent, child = motor.Attachment0.WorldCFrame, motor.Attachment1.CFrame
	end
	local wanted = parent.Rotation:Inverse() * rotation * child.Rotation
	motor.Transform = motor.Transform:Lerp(wanted, blend)
end

-- Holding on to the kaiju's back: chest against it, the free arm hooked over whatever there
-- is to hold, knees drawn up and the feet dug in. `look` is into the back.
local function hang(current: Held, root: BasePart, now: number)
	local limbs = current.limbs
	-- An arm or a leg may only arrive, or be made anew, once the weapon is in the hand.
	for _, name in GRIP_JOINTS do
		local motor = limbs[name]
		if not motor or not motor:IsDescendantOf(current.character) then
			limbs[name] = joint(current.character, name)
		end
	end
	local look, up, right = root.CFrame.LookVector, root.CFrame.UpVector, root.CFrame.RightVector
	-- The front of a limb goes with the way it bends, and a limb points down its own -Y.
	local function reach(name: string, along: Vector3, front: Vector3)
		local motor = limbs[name]
		if motor then
			local down = along.Unit
			local side = down:Cross(front)
			if side.Magnitude > 0.05 then
				face(motor, CFrame.fromMatrix(Vector3.zero, side.Unit, -down), 1)
			end
		end
	end
	-- It is a living thing that they are holding on to.
	local tug = math.sin(now * 6.3) * 0.08
	if limbs.Waist then
		limbs.Waist.Transform = CFrame.Angles(math.rad(-14) + tug * 0.5, 0, tug * 0.6)
	end
	reach("LeftShoulder", look * 0.75 + up * (0.95 + tug) - right * 0.35, up - look * 0.4)
	reach("LeftElbow", look * 1 + up * 0.35 + right * 0.15, up)
	reach("LeftHip", look * 0.95 - up * (0.35 + tug) - right * 0.45, look + up)
	reach("LeftKnee", -up * 0.95 + look * 0.15 - right * 0.1, look)
	reach("RightHip", look * 0.6 - up * (0.75 - tug) + right * 0.4, look + up)
	reach("RightKnee", -up * 0.95 - look * 0.2, look)
	for _, name in { "Neck", "LeftWrist", "LeftAnkle", "RightAnkle" } do
		if limbs[name] then
			limbs[name].Transform = CFrame.identity
		end
	end
end

local function pose(owner: Player, current: Held, dt: number)
	local root = current.character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	if not current.shoulder or not current.shoulder:IsDescendantOf(current.character) then
		current.shoulder = joint(current.character, "RightShoulder")
		current.elbow = joint(current.character, "RightElbow")
		current.wrist = joint(current.character, "RightWrist")
		if not current.shoulder then
			return
		end
	end
	if ClimbRules.IsOn(current.character) then
		hang(current, root, os.clock())
	end
	local now = os.clock()
	local firing = now < current.raisedUntil or (owner == Players.LocalPlayer and Sights.Held())
	current.raised += ((if firing then 1 else 0) - current.raised) * math.min(1, dt * 16)
	current.kick = math.max(0, current.kick - current.kick * math.min(1, dt * 11))
	current.light.Enabled = now < current.litUntil
	if owner == Players.LocalPlayer and aimOfLocal then
		current.aim = aimOfLocal()
	end
	local ahead = root.CFrame.LookVector
	local aim = if current.aim.Magnitude > 0.1 then current.aim.Unit else ahead
	local angle = math.acos(math.clamp(ahead:Dot(aim), -1, 1))
	local reach = math.rad(REACH_DEGREES)
	if angle > reach then
		aim = ahead:Lerp(aim, reach / angle).Unit
	end
	-- Carried across the front with the barrel down, or straight at what it is after.
	local carried = (ahead - root.CFrame.UpVector * 0.85 - root.CFrame.RightVector * 0.12).Unit
	local along = carried:Lerp(aim, current.raised).Unit
	local right = along:Cross(root.CFrame.UpVector)
	if right.Magnitude < 0.05 then
		right = root.CFrame.RightVector
	end
	right = right.Unit
	-- An arm points down its own -Y, and the top of what it holds is towards -Z.
	local arm = CFrame.fromMatrix(Vector3.zero, right, -along) * CFrame.Angles(current.kick, 0, 0)
	face(current.shoulder, arm, 1)
	if current.elbow then
		current.elbow.Transform = CFrame.identity
	end
	if current.wrist then
		current.wrist.Transform = CFrame.identity
	end
end

-- Levels the weapon and lights the muzzle. `aim` is the way the shot goes.
function HeldWeapon.Fire(owner: Player, aim: Vector3?)
	local current = held[owner]
	if not current then
		return
	end
	local look = LOOKS[current.weaponId]
	if aim and aim.Magnitude > 0.1 then
		current.aim = aim.Unit
	end
	current.raisedUntil = os.clock() + RAISED_SECONDS
	if look.flash > 0 then
		current.kick = look.kick
		current.litUntil = os.clock() + 0.06
		current.flash:Emit(if look.flash > 2 then 9 else 5)
	end
end

-- Where a shot should seem to start: the end of the barrel, or `otherwise`.
function HeldWeapon.Muzzle(owner: Player, otherwise: Vector3): Vector3
	local current = held[owner]
	return if current and current.model.Parent then current.muzzle.WorldPosition else otherwise
end

function HeldWeapon.Start(getAim: () -> Vector3)
	aimOfLocal = getAim
	Players.PlayerRemoving:Connect(drop)
	-- After the animator has moved the joints and before they are used.
	local clock = 0
	RunService.PreSimulation:Connect(function(dt)
		clock += dt
		if clock >= REFRESH_SECONDS then
			clock = 0
			refresh()
		end
		for owner, current in held do
			pose(owner, current, dt)
		end
	end)
end

return table.freeze(HeldWeapon)
