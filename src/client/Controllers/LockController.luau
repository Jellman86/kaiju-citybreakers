--!strict

-- A kaiju's sights take hold of gunships and tanks by themselves (LockRules): brackets
-- snap on to whatever the beam, the rocks or the thing in its hand would go for. This
-- finds them and draws them; CombatController says what is about to be fired and tells
-- the server which they were.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local LockTarget = require(ReplicatedStorage.Shared.LockTarget)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local player = Players.LocalPlayer

local STEP_NAME = "KaijuLockBrackets"
local LOOK_SECONDS = 0.1
-- How many of the likeliest are looked at for something in the way.
local MOST_LOOKS = 8
-- Half as wide as the thing itself, within what can be read and what hides nothing.
local SMALLEST, LARGEST = 22, 84
local BAR, INK = 5, 2.5
-- The arms start about here, over the middle of the body.
local HANDS = 34

type Bracket = {
	frame: Frame,
	bars: { Frame },
	color: Color3?,
}
type Held = {
	model: Model,
	seenAt: number,
	-- From its middle to its corners.
	reach: number,
}

local LockController = {}
LockController.__index = LockController

function LockController.new(aimController: any)
	return setmetatable({
		_aimController = aimController,
		_weapon = nil :: LockRules.Weapon?,
		_isFiring = false,
		_held = {} :: { Held },
		_brackets = {} :: { [Model]: Bracket },
		_spare = {} :: { Bracket },
		_gui = nil :: ScreenGui?,
		_lookedAt = 0,
	}, LockController)
end

local function rootOf(character: Model?): BasePart?
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- What would be fired next, or nil when there is nothing to fire. Every frame.
function LockController:Watch(weapon: LockRules.Weapon?, isFiring: boolean)
	if weapon ~= self._weapon then
		self._weapon = weapon
		self._lookedAt = 0
		table.clear(self._held)
	end
	self._isFiring = isFiring
end

-- Best first, for the server.
function LockController:List(): { Model }
	local list = {} :: { Model }
	for _, held in self._held do
		if LockTarget.IsFair(held.model) then
			table.insert(list, held.model)
		end
	end
	return list
end

-- Where the one thing it has hold of is, or whatever the sights are on; and which.
function LockController:AimPoint(): (Vector3, boolean)
	local lock = self:List()[1]
	if lock then
		return lock:GetPivot().Position, true
	end
	return self._aimController:GetAimPoint(), false
end

local solidParams = RaycastParams.new()
solidParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
solidParams.FilterType = Enum.RaycastFilterType.Exclude
solidParams.IgnoreWater = true
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Include
landParams.FilterDescendantsInstances = { Workspace.Terrain }
landParams.IgnoreWater = true

local function isInView(character: Model, hands: Vector3, target: Model, at: Vector3): boolean
	solidParams.FilterDescendantsInstances = { character, target }
	local way = at - hands
	return Workspace:Raycast(hands, way, solidParams) == nil
		and Workspace:Raycast(hands, way, landParams) == nil
end

-- Goes over everything that could be taken hold of, and takes the best of it.
function LockController:_look(now: number)
	local weapon = self._weapon
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = rootOf(character)
	if not weapon or not camera or not character or not root then
		table.clear(self._held)
		return
	end
	local before = {} :: { [Model]: Held }
	for _, held in self._held do
		before[held.model] = held
	end
	local sights = self._aimController:GetAimViewportPoint()
	local ray = camera:ViewportPointToRay(sights.X, sights.Y)
	local aim = self._aimController:GetAimPoint()
	local hands = root.Position + Vector3.new(0, HANDS * KaijuForm.Of(character).scale, 0)
	local range = LockTarget.Range(character, weapon)
	local found = {} :: { { model: Model, at: Vector3, score: number } }
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if not vehicle:IsA("Model") or not LockTarget.IsFair(vehicle) then
			continue
		end
		local at = vehicle:GetPivot().Position
		local offset = at - ray.Origin
		if offset.Magnitude < 1 or not LockRules.IsAhead(hands, aim, at) then
			continue
		end
		local score = LockRules.Score(weapon, {
			angle = math.acos(math.clamp(offset.Unit:Dot(ray.Direction.Unit), -1, 1)),
			distance = (at - hands).Magnitude,
			range = range,
			flies = LockTarget.Flies(vehicle),
			crewed = LockTarget.IsCrewed(vehicle),
			held = before[vehicle] ~= nil,
		})
		if score then
			table.insert(found, { model = vehicle, at = at, score = score })
		end
	end
	table.sort(found, function(a, b)
		return a.score < b.score
	end)
	local most = LockRules.Weapons[weapon].most
	local held = {} :: { Held }
	for index, candidate in found do
		if #held >= most or index > MOST_LOOKS then
			break
		end
		local known = before[candidate.model]
		if isInView(character, hands, candidate.model, candidate.at) then
			table.insert(held, {
				model = candidate.model,
				seenAt = now,
				reach = if known
					then known.reach
					else candidate.model:GetExtentsSize().Magnitude * 0.42,
			})
		elseif known and now - known.seenAt < LockRules.LostSeconds then
			table.insert(held, known)
		end
	end
	self._held = held
end

-- Four torn corners. Each bar is ink with the kaiju's own light in it.
local function build(gui: ScreenGui): Bracket
	local frame = Instance.new("Frame")
	frame.Name = "Lock"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Rotation = -3
	local bars = {} :: { Frame }
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, isUpright in { false, true } do
			local bar = Instance.new("Frame")
			bar.AnchorPoint = corner
			bar.Position = UDim2.fromScale(corner.X, corner.Y)
			bar.Size = if isUpright then UDim2.new(0, BAR, 0.32, 0) else UDim2.new(0.32, 0, 0, BAR)
			bar.BorderSizePixel = 0
			bar.Rotation = (corner.X * 2 - 1) * (corner.Y * 2 - 1) * 3
			bar.ZIndex = 2
			local ink = Instance.new("UIStroke")
			ink.Color = Look.Color.Ink
			ink.Thickness = INK
			ink.LineJoinMode = Enum.LineJoinMode.Miter
			ink.Parent = bar
			bar.Parent = frame
			table.insert(bars, bar)
		end
	end
	frame.Parent = gui
	return { frame = frame, bars = bars }
end

function LockController:_draw(gui: ScreenGui, now: number)
	local camera = Workspace.CurrentCamera
	local shown = {} :: { [Model]: boolean }
	if camera and gui.Enabled then
		local form = KaijuForm.Of(player.Character)
		local color = if self._isFiring then form.core else form.accent
		local calm = player:GetAttribute("ReducedEffects") == true
		local focal = camera.ViewportSize.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
		for index, held in self._held do
			local at = held.model:GetPivot().Position
			local place, isThere = camera:WorldToViewportPoint(at)
			if not isThere or not held.model.Parent then
				continue
			end
			shown[held.model] = true
			local bracket: Bracket? = self._brackets[held.model]
			if not bracket then
				local made: Bracket = table.remove(self._spare) or build(gui)
				self._brackets[held.model] = made
				bracket = made
				made.frame.Visible = true
				Look.Pop(made.frame, 2.2, 0.22)
				Sfx.Play("LockOn")
			end
			local mine = bracket :: Bracket
			local extent = math.clamp(
				held.reach * focal / math.max(1, place.Z),
				SMALLEST * HudScale.Get(0.8),
				LARGEST
			) * 2
			if self._isFiring and not calm then
				extent *= 1 + 0.05 * math.sin(now * 22 + index)
			end
			mine.frame.Position = UDim2.fromOffset(place.X, place.Y)
			mine.frame.Size = UDim2.fromOffset(extent, extent)
			if mine.color ~= color then
				mine.color = color
				for _, bar in mine.bars do
					bar.BackgroundColor3 = color
				end
			end
		end
	end
	for model, bracket in self._brackets do
		if not shown[model] then
			bracket.frame.Visible = false
			self._brackets[model] = nil
			table.insert(self._spare, bracket)
		end
	end
end

function LockController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "KaijuLocks"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- As the sights are, so a place in the camera's view needs no conversion.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	-- Under everything there is to read: the clock, the cities, the goals and the news.
	gui.DisplayOrder = -2
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function()
		local now = os.clock()
		local isShown = self._weapon ~= nil
			and not PanelState.IsOpen()
			and not PanelState.IsDown()
			and player:GetAttribute(PanelState.Scene) ~= true
		if gui.Enabled ~= isShown then
			gui.Enabled = isShown
		end
		if now - self._lookedAt >= LOOK_SECONDS then
			self._lookedAt = now
			if isShown then
				self:_look(now)
			else
				table.clear(self._held)
			end
		end
		if #self._held > 0 or next(self._brackets) then
			self:_draw(gui, now)
		end
	end)
end

function LockController:Destroy()
	RunService:UnbindFromRenderStep(STEP_NAME)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	table.clear(self._held)
	table.clear(self._brackets)
	table.clear(self._spare)
end

return LockController
