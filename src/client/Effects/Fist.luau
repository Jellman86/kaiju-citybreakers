--!strict

-- Where the right fist of a kaiju is on this screen, and what it takes to rest something
-- on it. The arm is only raised where it is drawn (KaijuPoser), so nobody else can say.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)

local Fist = {}

-- How deep a thing sits in the fist, as a share of the height of the fist.
local GRIP = 0.32

local known = setmetatable({} :: { [Model]: BasePart }, { __mode = "k" }) :: any

-- The biggest thing the body wears on its right hand.
function Fist.Of(character: Model): BasePart?
	local before = known[character]
	if before and before:IsDescendantOf(character) then
		return before
	end
	local hand = character:FindFirstChild("RightHand")
	local fist: BasePart?, most = nil, 0
	for _, joint in character:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 == hand and joint.Part1 then
			local size = joint.Part1.Size
			local volume = size.X * size.Y * size.Z
			if volume > most then
				fist, most = joint.Part1, volume
			end
		end
	end
	known[character] = fist
	return fist
end

-- For the middle of something this tall: across the body, nose outwards, on top of the
-- fist.
function Fist.Rest(character: Model, root: BasePart, height: number): CFrame
	local fist = Fist.Of(character)
	local at = (root.CFrame * CFrame.new(CarryRules.Hand * KaijuForm.Of(character).scale)).Position
	if fist then
		local half = fist.Size / 2
		local up = math.abs(fist.CFrame.RightVector.Y) * half.X
			+ math.abs(fist.CFrame.UpVector.Y) * half.Y
			+ math.abs(fist.CFrame.LookVector.Y) * half.Z
		at = fist.Position + Vector3.new(0, up * (1 - GRIP) + height / 2, 0)
	end
	return CFrame.new(at) * root.CFrame.Rotation * CFrame.Angles(0, math.rad(-70), 0)
end

return table.freeze(Fist)
