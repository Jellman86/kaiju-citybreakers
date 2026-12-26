--!strict

-- Builds a gun: the parts the rules need, which never change, and the weapon itself,
-- which is swapped for a new one at every tier. See GunShape for what each is made of.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local CAPTURE_RADIUS = 32
local CAPTURE_SECONDS = 4.5
local BODY = "GunBody"
-- What an attack feels for. The weapon itself cannot be felt, so without this no smash
-- or charge can hurt a gun. It lies flat, out of the way of what is shot over it.
local HITBOX_SIZE = Vector3.new(18, 2, 18)

local GunBody = {}

local function hidden(name: string, frame: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.CFrame = frame
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function motor(name: string, from: BasePart, to: BasePart, parent: Instance): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = from
	joint.Part1 = to
	joint.C0 = from.CFrame:ToObjectSpace(to:GetPivot())
	joint.C1 = to.PivotOffset
	joint.Parent = parent
	return joint
end

local function hang(part: BasePart, carrier: BasePart)
	local weld = Instance.new("Weld")
	weld.Name = "Hold"
	weld.Part0 = carrier
	weld.Part1 = part
	weld.C0 = carrier.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	part.Massless = true
	part.Anchored = false
end

-- Its pivot is GunShape.PivotHeight above the ground it is to stand on, facing -Z.
function GunBody.New(kind: string): Model
	local shape = GunShape.Get(kind)
	assert(shape, `there is no gun called {kind}`)
	local model = Instance.new("Model")
	model.Name = `{kind}Gun`
	-- Clients move its barrels, which needs all of it at once.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(TurretContract.Attribute.Archetype, kind)
	model:SetAttribute(TurretContract.Attribute.CaptureRadius, CAPTURE_RADIUS)
	model:SetAttribute(TurretContract.Attribute.CaptureSeconds, CAPTURE_SECONDS)

	local rig = Instance.new("Model")
	rig.Name = TurretContract.Rig.ModelName
	rig.Parent = model
	local root = hidden(TurretContract.Rig.RootName, CFrame.identity, rig)
	local yaw = hidden("YawCarrier", CFrame.identity, rig)
	local pitch = hidden("PitchCarrier", CFrame.identity, rig)
	motor(TurretContract.Rig.YawMotorName, root, yaw, root)
	motor(TurretContract.Rig.PitchMotorName, yaw, pitch, yaw)
	for _, carrier in { yaw, pitch } do
		carrier.Massless = true
		carrier.Anchored = false
	end
	hidden(TurretContract.Rig.MuzzleName, CFrame.identity, model)
	local zone = hidden("CaptureZone", CFrame.new(0, 0.5 - GunShape.PivotHeight, 0), model)
	zone.Size = Vector3.new(4, 1, 4)
	local hitbox = hidden("DamageHitbox", CFrame.new(0, 1 - GunShape.PivotHeight, 0), model)
	hitbox.Size = HITBOX_SIZE
	hitbox.CanQuery = true
	model.PrimaryPart = root
	GunBody.Dress(model, kind, 1)
	return model
end

-- Takes the old weapon off and puts on the one that goes with a tier.
function GunBody.Dress(model: Model, kind: string, tier: number)
	local shape = GunShape.Get(kind, tier)
	local rig = model:FindFirstChild(TurretContract.Rig.ModelName) :: Model
	local root = rig:FindFirstChild(TurretContract.Rig.RootName) :: BasePart
	local yaw = rig:FindFirstChild("YawCarrier") :: BasePart
	local pitch = rig:FindFirstChild("PitchCarrier") :: BasePart
	local yawMotor = root:FindFirstChild(TurretContract.Rig.YawMotorName) :: Motor6D
	local muzzle = model:FindFirstChild(TurretContract.Rig.MuzzleName) :: BasePart
	assert(shape, `there is no gun called {kind}`)

	local old = model:FindFirstChild(BODY)
	if old then
		old:Destroy()
	end
	local foot = root.CFrame * CFrame.new(0, -GunShape.PivotHeight, 0)
	local axle = foot * CFrame.new(0, shape.axle, 0)
	yawMotor.C0 = root.CFrame:ToObjectSpace(axle)
	muzzle.CFrame = axle

	local body = Instance.new("Model")
	body.Name = BODY
	local stats = EconomyContract.TurretTiers[tier] or EconomyContract.TurretTiers[1]
	-- Joined up where the carriers are at rest, whether or not they have moved yet.
	local carriers = { Ground = root, Top = yaw, Gun = pitch }
	local rest = { Ground = root.CFrame, Top = axle, Gun = axle }
	for _, placed in GunShape.Place(shape, foot, body, stats.crestColor) do
		local carrier = carriers[placed.hold]
		local from = rest[placed.hold]
		local part = placed.part
		if placed.glow then
			hang(placed.glow, part)
		end
		if placed.motion then
			local joint = Instance.new("Motor6D")
			joint.Name = `{placed.motion}Motor`
			joint.Part0 = carrier
			joint.Part1 = part
			joint.C0 = from:ToObjectSpace(part:GetPivot())
			joint.C1 = part.PivotOffset
			joint.Parent = part
			part.Massless = true
			part.Anchored = false
		elseif placed.hold ~= "Ground" then
			local weld = Instance.new("Weld")
			weld.Name = "Hold"
			weld.Part0 = carrier
			weld.Part1 = part
			weld.C0 = from:ToObjectSpace(part.CFrame)
			weld.Parent = part
			part.Massless = true
			part.Anchored = false
		end
	end
	body.Parent = model
end

return table.freeze(GunBody)
