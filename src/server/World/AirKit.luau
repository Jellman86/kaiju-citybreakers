--!strict

-- The bodies of the aircraft a city's own base sends up (AirWing): a fighter on the island,
-- in The Deep a submarine that flies through water, and a ship with four engines on the moon.
-- How they move is AirbaseService's business.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AirWing = require(ReplicatedStorage.Shared.AirWing)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local AirKit = {}

-- Everything that flies is moved with this: its place, and when it was there.
function AirKit.Put(model: Model, frame: CFrame)
	model:SetAttribute(VehicleContract.Attribute.At, Workspace:GetServerTimeNow())
	model:PivotTo(frame)
end

type Look = { prop: string, light: Color3, screw: CFrame? }
local LOOKS: { [AirWing.Kind]: Look } = {
	Fighter = { prop = "AirFighter", light = Color3.fromRGB(255, 176, 84) },
	-- Its screw is a mesh of its own, and lies on its back like every other in the game.
	Dart = {
		prop = "AirDart",
		light = Color3.fromRGB(120, 236, 255),
		screw = CFrame.new(0, 0.2, 19.4),
	},
	Star = { prop = "AirStar", light = Color3.fromRGB(150, 206, 255) },
}

function AirKit.Has(kind: AirWing.Kind): boolean
	return PropPieces.Has(LOOKS[kind].prop)
end

function AirKit.Build(kind: AirWing.Kind): (Model, BasePart)
	local look = LOOKS[kind]
	local model = Instance.new("Model")
	model.Name = kind
	local root = Instance.new("Part")
	root.Name = "VehicleRoot"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.Parent = model
	local body = PropPieces.Place(look.prop, CFrame.identity, model)
	body.Name = "Fuselage"
	local lights = PropPieces.Place(`{look.prop}_Glow`, CFrame.identity, model)
	lights.Name = "Lights"
	lights.Color = look.light
	if look.screw then
		PropPieces.Place("AirDartScrew", look.screw, model).Name = "TailScrew"
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			-- Whatever the prop says, it can be shot at.
			part.CanQuery = part ~= lights
			part.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
		end
	end
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model, root
end

return table.freeze(AirKit)
