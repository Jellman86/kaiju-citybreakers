--!strict

-- The moment a gun becomes a better one: a ring of light and sparks that hide the
-- change, and the name of what it is now.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local Look = require(script.Parent.Parent.Look)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

type Gun = {
	model: Model,
	-- What it was last seen as, so a gun that streams in upgraded makes no fuss.
	tier: number,
	connections: { RBXScriptConnection },
}

local WATCHED = {
	TurretContract.Attribute.Tier,
	TurretContract.Attribute.Health,
}

local TurretTierController = {}
TurretTierController.__index = TurretTierController

function TurretTierController.new()
	return setmetatable({
		_guns = {} :: { [Model]: Gun },
		_connections = {} :: { RBXScriptConnection },
	}, TurretTierController)
end

local function announce(at: Vector3, name: string, height: number, color: Color3)
	Sfx.Play("Upgrade", at)
	CombatVisuals.Shockring(at + Vector3.new(0, 1, 0), 30, color)
	CombatVisuals.Flash(at + Vector3.new(0, 7, 0), color, 22)
	CombatVisuals.Sparks(at + Vector3.new(0, 6, 0), color, 26, 34)
	local holder = Instance.new("Part")
	holder.Name = "UpgradeWord"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Position = at + Vector3.new(0, height + 7, 0)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(26, 7)
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = 260
	sign.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.Text = name
	label.TextScaled = true
	label.TextColor3 = color
	local outline = Look.Outline(label, 4)
	label.Parent = sign
	holder.Parent = Workspace
	local slow = TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, slow, { Position = holder.Position + Vector3.new(0, 9, 0) }):Play()
	local away =
		TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.2)
	TweenService:Create(label, away, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, away, { Transparency = 1 }):Play()
	task.delay(1.9, holder.Destroy, holder)
end

function TurretTierController:_sync(gun: Gun)
	local model = gun.model
	local tier = tonumber(model:GetAttribute(TurretContract.Attribute.Tier)) or 1
	local alive = (tonumber(model:GetAttribute(TurretContract.Attribute.Health)) or 1) > 0
	local shown = if alive then math.clamp(math.floor(tier), 1, 3) else 1
	if shown == gun.tier then
		return
	end
	local rose = gun.tier > 0 and shown > gun.tier
	gun.tier = shown
	local kind = model:GetAttribute(TurretContract.Attribute.Archetype)
	local shape = GunShape.Get(kind, shown)
	if rose and shape then
		announce(
			(model:GetPivot() * CFrame.new(0, -GunShape.PivotHeight, 0)).Position,
			string.upper(TurretContract.Label(kind, shown)),
			shape.height,
			EconomyContract.TurretTiers[shown].crestColor or Color3.new(1, 1, 1)
		)
	end
end

function TurretTierController:_add(instance: Instance)
	if not instance:IsA("Model") or self._guns[instance] then
		return
	end
	local gun: Gun = { model = instance, tier = 0, connections = {} }
	self._guns[instance] = gun
	for _, attribute in WATCHED do
		table.insert(
			gun.connections,
			instance:GetAttributeChangedSignal(attribute):Connect(function()
				self:_sync(gun)
			end)
		)
	end
	self:_sync(gun)
end

function TurretTierController:_remove(instance: Instance)
	local gun = self._guns[instance :: Model]
	if not gun then
		return
	end
	self._guns[instance :: Model] = nil
	for _, connection in gun.connections do
		connection:Disconnect()
	end
end

function TurretTierController:Start()
	local tag = TurretContract.Tag
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			self:_add(instance)
		end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance)
			self:_remove(instance)
		end)
	)
	for _, instance in CollectionService:GetTagged(tag) do
		self:_add(instance)
	end
end

function TurretTierController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for model in table.clone(self._guns) do
		self:_remove(model)
	end
end

return TurretTierController
