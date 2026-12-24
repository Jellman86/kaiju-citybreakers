--!strict

-- What an upgrade does to a gun, so that anybody can see it: a ring of armour at
-- tier 2, a pair of tall charged coils as well at tier 3, and a moment when it
-- happens.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

type Gun = {
	model: Model,
	-- What it was last seen as, so a gun that streams in upgraded makes no fuss.
	tier: number,
	pieces: Model?,
	connections: { RBXScriptConnection },
}

local PIECES: { [number]: { string } } =
	{ [2] = { "GunArmour" }, [3] = { "GunArmour", "GunCoils" } }
local RISE_SECONDS = 0.45
local RISE = 9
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

-- The ground or roof the gun stands on, facing the way the gun was built to face.
local function standOf(model: Model): CFrame
	local pivot = model:GetPivot()
	local zone = model:FindFirstChild("CaptureZone", true)
	local height
	if zone and zone:IsA("BasePart") then
		height = zone.Position.Y
	else
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
		local hit =
			Workspace:Raycast(pivot.Position + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
		height = if hit then hit.Position.Y else pivot.Position.Y - 1
	end
	local look = pivot.LookVector * Vector3.new(1, 0, 1)
	local at = Vector3.new(pivot.Position.X, height, pivot.Position.Z)
	return if look.Magnitude > 0.05 then CFrame.lookAt(at, at + look) else CFrame.new(at)
end

local function announce(stand: CFrame, tier: number, color: Color3)
	local at = stand.Position
	Sfx.Play("Upgrade", at)
	CombatVisuals.Shockring(at + Vector3.new(0, 1, 0), 30, color)
	CombatVisuals.Sparks(at + Vector3.new(0, 6, 0), color, 26, 34)
	local holder = Instance.new("Part")
	holder.Name = "UpgradeWord"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CFrame = stand * CFrame.new(0, 20, 0)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromScale(26, 7)
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = 260
	sign.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = `TIER {tier}`
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Parent = sign
	holder.Parent = Workspace
	local slow = TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, slow, { Position = holder.Position + Vector3.new(0, 9, 0) }):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.2),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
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
	if gun.pieces then
		gun.pieces:Destroy()
		gun.pieces = nil
	end
	local names = PIECES[shown]
	if not names then
		return
	end
	local color = EconomyContract.TurretTiers[shown].crestColor or Color3.new(1, 1, 1)
	local stand = standOf(model)
	local pieces = Instance.new("Model")
	pieces.Name = "GunUpgrade"
	for _, name in names do
		PropPieces.PlaceLit(name, stand, pieces, color)
	end
	pieces.Parent = Workspace
	gun.pieces = pieces
	if rose then
		-- It comes up out of the ground.
		for _, part in pieces:GetChildren() do
			if part:IsA("BasePart") then
				local home = part.CFrame
				part.CFrame = home - Vector3.new(0, RISE, 0)
				TweenService:Create(
					part,
					TweenInfo.new(RISE_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ CFrame = home }
				):Play()
			end
		end
		announce(stand, shown, color)
	end
end

function TurretTierController:_add(instance: Instance)
	if not instance:IsA("Model") or self._guns[instance] then
		return
	end
	local gun: Gun = { model = instance, tier = 0, pieces = nil, connections = {} }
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
	if gun.pieces then
		gun.pieces:Destroy()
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
