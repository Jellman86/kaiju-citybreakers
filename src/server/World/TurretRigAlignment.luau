--!strict

-- Three of the four imported gun models were rigged a quarter turn away from their own aim
-- axis: the motors tracked a target while the barrels pointed to its left.
-- Turning the motor frames corrects the art without touching any of its parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local ALIGNED_ATTRIBUTE = "BarrelAligned"
local ART_TURN = CFrame.Angles(0, math.rad(90), 0)
-- Measured from the barrel parts of each model; the minigun was right already.
local MISALIGNED = { MachineGun = true, Cannon = true, Rocket = true }

local TurretRigAlignment = {}

-- The models were saved with pivots that ignore which way the gun points: three
-- face sideways and the minigun lay on its back. Every gun is set down by its
-- pivot, so the pivot is made to agree with the rig: up is up, and forward is
-- where the barrel rests.
local function facePivotAlongBarrel(turret: Model)
	local rig = turret:FindFirstChild(TurretContract.Rig.ModelName)
	local root = rig and rig:FindFirstChild(TurretContract.Rig.RootName, true)
	if not root or not root:IsA("BasePart") then
		return
	end
	local pivot = CFrame.new(turret:GetPivot().Position) * root.CFrame.Rotation
	local primary = turret.PrimaryPart
	if primary then
		primary.PivotOffset = primary.CFrame:ToObjectSpace(pivot)
	else
		turret.WorldPivot = pivot
	end
end

function TurretRigAlignment.Apply(turret: Model)
	local archetype = turret:GetAttribute(TurretContract.Attribute.Archetype)
	if turret:GetAttribute(ALIGNED_ATTRIBUTE) == true then
		return
	end
	facePivotAlongBarrel(turret)
	if not MISALIGNED[archetype] then
		turret:SetAttribute(ALIGNED_ATTRIBUTE, true)
		return
	end
	local rig = turret:FindFirstChild(TurretContract.Rig.ModelName)
	local yaw = rig and rig:FindFirstChild(TurretContract.Rig.YawMotorName, true)
	local pitch = rig and rig:FindFirstChild(TurretContract.Rig.PitchMotorName, true)
	local muzzle = rig and rig:FindFirstChild(TurretContract.Rig.VisualMuzzleName, true)
	if
		not (yaw and yaw:IsA("Motor6D"))
		or not (pitch and pitch:IsA("Motor6D"))
		or not (muzzle and muzzle:IsA("BasePart"))
		or not pitch.Part1
	then
		warn(`[TurretRigAlignment] {turret.Name} has no complete rig`)
		return
	end
	local carrier = pitch.Part1 :: BasePart
	local muzzleOffset = carrier.CFrame:ToObjectSpace(muzzle.CFrame)
	for _, joint in turret:GetDescendants() do
		if joint:IsA("WeldConstraint") and (joint.Part0 == muzzle or joint.Part1 == muzzle) then
			joint:Destroy()
		end
	end

	yaw.C1 = yaw.C1 * ART_TURN
	pitch.C0 = ART_TURN * pitch.C0
	pitch.C1 = ART_TURN * pitch.C1

	-- The muzzle marker was right all along, so it is held where it was.
	local weld = Instance.new("Weld")
	weld.Name = "MuzzleWeld"
	weld.Part0 = carrier
	weld.Part1 = muzzle
	weld.C0 = ART_TURN * muzzleOffset
	weld.Parent = muzzle
	turret:SetAttribute(ALIGNED_ATTRIBUTE, true)
end

return table.freeze(TurretRigAlignment)
