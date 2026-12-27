--!strict

-- What a kaiju's roar looks and sounds like (RoarRules): the pose, its own voice, the dust that
-- runs from it, and the shake. Whoever draws the birds, the cars and the houses is told where
-- it was. Nothing here costs anything until there is a roar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local CarryVisual = require(script.Parent.CarryVisual)
local CombatVisuals = require(script.Parent.CombatVisuals)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuPoser = require(script.Parent.KaijuPoser)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local Sfx = require(script.Parent.Sfx)

-- How long after it starts its head is up and its mouth open.
local OPEN_SECONDS = 0.45

local RoarVisual = {}

local listeners = {} :: { (origin: Vector3) -> () }

-- Told where there has been one, when it gets to the street.
function RoarVisual.OnRoar(listener: (origin: Vector3) -> ())
	table.insert(listeners, listener)
end

local function letGo(character: Model, isVictory: boolean, origin: Vector3)
	local root = character:FindFirstChild("HumanoidRootPart")
	local at = if root and root:IsA("BasePart") then root.Position else origin
	CameraShake.AddAt(at, if isVictory then 0.9 else 0.65, RoarRules.ShakeReach)
	CombatVisuals.Bellow(character, at, isVictory)
	for _, listener in listeners do
		listener(at)
	end
end

-- `poser` is whichever one draws this kaiju's attacks.
function RoarVisual.Play(poser: any, character: Model, origin: Vector3, isVictory: boolean)
	local kind = KaijuRoster.Of(character).id
	-- The bigger it has grown, the deeper.
	local pitch = KaijuForm.Of(character).scale ^ -0.8 * (if isVictory then 0.88 else 1)
	Sfx.Roar(kind, origin, if isVictory then 1.6 else 1.15, pitch)
	-- With something in its hand it only opens its mouth.
	if
		not CarryVisual.IsHolding(character)
		and character:GetAttribute(GrabRules.Attribute.Holding) == nil
	then
		poser:Play(character, KaijuPoser.Bellow(kind, isVictory))
	end
	task.delay(OPEN_SECONDS, function()
		if character.Parent then
			letGo(character, isVictory, origin)
		end
	end)
end

-- Its own player's device has it roaring already when it hears that it was a victory: it goes
-- on for longer, with another ring and another shake.
function RoarVisual.Crown(poser: any, character: Model)
	if character:GetAttribute("ClientPose") ~= nil then
		poser:Play(character, KaijuPoser.Bellow(KaijuRoster.Of(character).id, true))
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		-- Its voice only answers once in a while, so what goes on is another sound of its own.
		local isCall = KaijuRoster.Of(character).id == "perigon"
		Sfx.Play(if isCall then "LiftUp" else "QuakeWindup", root.Position, 1.3, 0.9)
		task.delay(OPEN_SECONDS + 0.35, function()
			if character.Parent then
				CameraShake.Add(0.4)
				CombatVisuals.Bellow(character, root.Position, true)
			end
		end)
	end
end

return table.freeze(RoarVisual)
