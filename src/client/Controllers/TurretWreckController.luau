--!strict

-- What a beating does to a gun: it smokes when it is badly hurt, and when it is
-- done for it blows apart and leaves a burnt-out wreck until the next round.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

type Gun = {
	model: Model,
	connections: { RBXScriptConnection },
	wreck: Model?,
	smoke: BasePart?,
	-- Whether it has been seen in one piece, so a wreck that streams in late does
	-- not go off again.
	seenWhole: boolean,
}

local HURT = 0.45
-- The guns this player has put up that have been heard already: one that streams in again
-- later is not new.
local heard: { [string]: true } = {}
local player = Players.LocalPlayer

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local STEEL = Color3.fromRGB(88, 92, 98)
local EMBER = Color3.fromRGB(255, 118, 40)

local TurretWreckController = {}
TurretWreckController.__index = TurretWreckController

function TurretWreckController.new()
	return setmetatable({
		_guns = {} :: { [Model]: Gun },
		_connections = {} :: { RBXScriptConnection },
	}, TurretWreckController)
end

local function piece(parent: Instance, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.CorrodedMetal
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function smoke(parent: Instance, size: number, rate: number, color: Color3): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.4),
		NumberSequenceKeypoint.new(1, size * 1.6),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.7, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(2.4, 3.6)
	emitter.Speed = NumberRange.new(7, 11)
	emitter.SpreadAngle = Vector2.new(14, 14)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Acceleration = Vector3.new(2, 1, 0)
	emitter.Rate = rate
	emitter.Parent = parent
	return emitter
end

-- The top of whatever the gun stood on.
local function footOf(model: Model): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local middle = model:GetPivot().Position
	local hit = Workspace:Raycast(middle + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position else middle - Vector3.new(0, 4, 0)
end

local function buildWreck(model: Model): Model
	local foot = footOf(model)
	local base = CFrame.new(foot)
	-- The same gun always leaves the same wreck.
	local random = Random.new(math.floor(math.abs(foot.X * 7 + foot.Z * 13)))
	local wreck = Instance.new("Model")
	wreck.Name = "GunWreck"
	PropPieces.Place(
		"GunWreck",
		base * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0),
		wreck
	)
	local ember = piece(wreck, Vector3.new(3.4, 1, 3), base * CFrame.new(0, 1.7, 0), EMBER)
	ember.Material = Enum.Material.Neon
	smoke(ember, 7, 7, Color3.fromRGB(44, 42, 44))
	wreck.Parent = Workspace
	return wreck
end

local function share(model: Model): number
	local health = tonumber(model:GetAttribute(TurretContract.Attribute.Health))
	local most = tonumber(model:GetAttribute(TurretContract.Attribute.MaxHealth))
	return if health and most and most > 0 then health / most else 1
end

function TurretWreckController:_sync(gun: Gun)
	local model = gun.model
	local left = share(model)
	local dead = left <= 0
	if dead and not gun.wreck then
		gun.wreck = buildWreck(model)
		if gun.seenWhole then
			local at = model:GetPivot().Position
			CombatVisuals.Explosion(at, 24, "GunWreck")
			CombatVisuals.Scrap(at, 10, 58, 3, STEEL)
			-- The shells inside go a moment later.
			task.delay(0.22, function()
				CombatVisuals.Explosion(at + Vector3.new(3, 5, -2), 15)
			end)
		end
	elseif not dead then
		gun.seenWhole = true
		if gun.wreck then
			gun.wreck:Destroy()
			gun.wreck = nil
			if player:GetAttribute("RoundActive") == true then
				Sfx.Play("GunBuilt", model:GetPivot().Position)
			end
		end
	end
	local smoking = not dead and left < HURT
	if smoking and not gun.smoke then
		local holder =
			piece(Workspace, Vector3.one, model:GetPivot() + Vector3.new(0, 4, 0), Color3.new())
		holder.Name = "GunSmoke"
		holder.Transparency = 1
		smoke(holder, 3.4, 7, Color3.fromRGB(70, 68, 70))
		gun.smoke = holder
	elseif not smoking and gun.smoke then
		gun.smoke:Destroy()
		gun.smoke = nil
	end
end

-- One of their own that has just been put up.
local function hearNew(instance: Instance)
	local attribute = TurretContract.Attribute
	local id = instance:GetAttribute(attribute.Id)
	if
		type(id) ~= "string"
		or heard[id]
		or not instance:IsA("Model")
		or instance:GetAttribute(attribute.IsRuntimePlaced) ~= true
		or instance:GetAttribute(attribute.OwnerUserId) ~= player.UserId
	then
		return
	end
	heard[id] = true
	Sfx.Play("GunBuilt", instance:GetPivot().Position)
	Rumble.Play("Good")
end

function TurretWreckController:_add(instance: Instance)
	if not instance:IsA("Model") or self._guns[instance] then
		return
	end
	local gun: Gun = {
		model = instance,
		connections = {},
		wreck = nil,
		smoke = nil,
		seenWhole = false,
	}
	self._guns[instance] = gun
	for _, attribute in { TurretContract.Attribute.Health, TurretContract.Attribute.MaxHealth } do
		table.insert(
			gun.connections,
			instance:GetAttributeChangedSignal(attribute):Connect(function()
				self:_sync(gun)
			end)
		)
	end
	self:_sync(gun)
end

function TurretWreckController:_remove(instance: Instance)
	local gun = self._guns[instance :: Model]
	if not gun then
		return
	end
	self._guns[instance :: Model] = nil
	for _, connection in gun.connections do
		connection:Disconnect()
	end
	if gun.wreck then
		gun.wreck:Destroy()
	end
	if gun.smoke then
		gun.smoke:Destroy()
	end
end

function TurretWreckController:Start()
	local tag = TurretContract.Tag
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance)
			self:_add(instance)
			hearNew(instance)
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

function TurretWreckController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for model in table.clone(self._guns) do
		self:_remove(model)
	end
end

return TurretWreckController
