--!strict

-- Shows a player who is the kaiju who is on to them. A question mark over a unit or a
-- gun fills while it is making up its mind, and an exclamation mark jumps up when it has
-- seen them. One word by the kaiju's health sums it up. The server decides all of it
-- (UnitSenses, TurretService); this only draws what it says.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UiKit = require(script.Parent.Parent.UiKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local C = Look.Color
local ATTRIBUTE = PerceptionRules.Attribute
local TUNING = Config.Perception
local REFRESH_SECONDS = 0.12
local SPOTTED_SECONDS = 2
-- Somebody who sees well enough to hit it has seen it, whoever that is: this also
-- covers the tanks and guns that people drive, which have no mark.
local HURT_SECONDS = 3
local MARK = 44
-- The bang behind the exclamation mark is wider than it is high.
local BANG = Vector2.new(66, 52)
-- From here on the marks are a little smaller.
local FAR = 380
local FAR_SCALE = 0.78

-- What can see, and how far up its mark hangs. The same places as HealthPlateController,
-- which draws its bar just under it.
local WATCHERS: { { tag: string, height: number } } = table.freeze({
	{ tag = VehicleContract.Tag, height = 13 },
	{ tag = TurretContract.Tag, height = 21 },
	{ tag = EnemyContract.Tag, height = 34 },
}) :: any

local player = Players.LocalPlayer

type Mark = {
	gui: BillboardGui,
	holder: Frame,
	scale: UIScale,
	paper: ImageLabel,
	sign: TextLabel,
	level: Look.Level,
	-- What it is over, and what it shows there.
	over: Model?,
	shown: string,
}
type Watcher = {
	model: Model,
	root: BasePart,
	height: number,
	distance: number,
	awareness: number,
	state: string,
}

local AwarenessController = {}
AwarenessController.__index = AwarenessController

function AwarenessController.new()
	return setmetatable({
		_marks = {} :: { Mark },
		-- The state of every unit nearby when last looked at, and when it saw the kaiju.
		_states = {} :: { [Model]: string },
		_spottedAt = {} :: { [Model]: number },
		_connection = nil :: RBXScriptConnection?,
		_parent = nil :: Instance?,
		_clock = 0,
	}, AwarenessController)
end

local function isShown(): boolean
	return PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and not PanelState.IsOpen()
		and player:GetAttribute(PanelState.Scene) ~= true
end

local function buildMark(parent: Instance): Mark
	local gui = Instance.new("BillboardGui")
	gui.Name = "AwarenessMark"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.AutoLocalize = false
	gui.Enabled = false
	-- Clear of the health bar, which is centred on the same point.
	gui.SizeOffset = Vector2.new(0, 0.85)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(BANG.X, BANG.Y)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local paper = Look.Shape(holder, "Disc", C.Soot)
	paper.AnchorPoint = Vector2.new(0.5, 0.5)
	paper.Position = UDim2.fromScale(0.5, 0.5)
	local sign = UiKit.Label(
		holder,
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 1),
		34,
		C.White,
		Look.Face.Shout
	)
	sign.TextWrapped = false
	sign.ZIndex = 2
	Look.Outline(sign, 2)
	gui.Parent = parent
	return {
		gui = gui,
		holder = holder,
		scale = scale,
		paper = paper,
		sign = sign,
		level = Look.Level(sign, true),
		over = nil,
		shown = "",
	}
end

local function release(mark: Mark)
	if mark.over then
		mark.over = nil
		mark.shown = ""
		mark.gui.Enabled = false
		mark.gui.Adornee = nil
	end
end

-- Everything near that has noticed anything, nearest first.
function AwarenessController:_findWatchers(from: Vector3, now: number): { Watcher }
	local found = {} :: { Watcher }
	local near = {} :: { [Model]: boolean }
	for _, kind in WATCHERS do
		for _, model in CollectionService:GetTagged(kind.tag) do
			local state = model:GetAttribute(ATTRIBUTE.State)
			if not model:IsA("Model") or type(state) ~= "string" then
				continue
			end
			local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
			local distance = if root then (root.Position - from).Magnitude else math.huge
			if not root or distance > TUNING.MarkStuds then
				continue
			end
			near[model] = true
			local before = self._states[model]
			self._states[model] = state
			-- One that was already fighting when it came into range is no news.
			if state == "Alert" and before and before ~= "Alert" then
				self._spottedAt[model] = now
			end
			local awareness = model:GetAttribute(ATTRIBUTE.Awareness)
			local filled = if type(awareness) == "number" then awareness else 0
			local isNews = now - (self._spottedAt[model] or -math.huge) < SPOTTED_SECONDS
			if if state == "Alert" then isNews else filled > 0 then
				table.insert(found, {
					model = model,
					root = root,
					height = kind.height,
					distance = distance,
					awareness = filled,
					state = state,
				})
			end
		end
	end
	for model in self._states do
		if not near[model] then
			self._states[model] = nil
			self._spottedAt[model] = nil
		end
	end
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	return found
end

function AwarenessController:_draw(mark: Mark, watcher: Watcher)
	local size = HudScale.Get(0.85) * (if watcher.distance > FAR then FAR_SCALE else 1)
	if mark.over ~= watcher.model then
		mark.over = watcher.model
		mark.shown = ""
		mark.gui.Adornee = watcher.root
		mark.gui.StudsOffsetWorldSpace = Vector3.new(0, watcher.height, 0)
		mark.gui.Enabled = true
	end
	if mark.scale.Scale ~= size then
		mark.scale.Scale = size
		-- With room to spare, for when it jumps.
		mark.gui.Size = UDim2.fromOffset(BANG.X * size * 1.5, BANG.Y * size)
	end
	local isSpotted = watcher.state == "Alert"
	local shown = if isSpotted then "!" else "?"
	if mark.shown ~= shown then
		mark.shown = shown
		mark.sign.Text = shown
		Look.SetShape(mark.paper, if isSpotted then "Burst" else "Disc")
		mark.paper.ImageColor3 = if isSpotted then C.Red else C.Soot
		mark.paper.Size = if isSpotted
			then UDim2.fromOffset(BANG.X, BANG.Y)
			else UDim2.fromOffset(MARK, MARK)
		if isSpotted then
			Look.Pop(mark.sign, 2, 0.35)
		end
	end
	if isSpotted then
		mark.level.Set(1, C.White, C.White)
	else
		-- Yellow for something new, orange for one that had it and lost it.
		mark.level.Set(
			watcher.awareness,
			if watcher.state == "Searching" then C.Orange else C.Yellow,
			C.Slate
		)
	end
end

function AwarenessController:_refresh()
	local character = player.Character
	if not character or not isShown() then
		for _, mark in self._marks do
			release(mark)
		end
		table.clear(self._states)
		table.clear(self._spottedAt)
		return
	end
	local watchers = self:_findWatchers(character:GetPivot().Position, os.clock())
	local wanted = {} :: { [Model]: Watcher }
	for index = 1, math.min(#watchers, TUNING.MostMarks) do
		wanted[watchers[index].model] = watchers[index]
	end
	-- A mark stays with its unit for as long as that is one of the nearest.
	local free = {} :: { Mark }
	for _, mark in self._marks do
		local watcher = if mark.over then wanted[mark.over] else nil
		if watcher then
			self:_draw(mark, watcher)
			wanted[watcher.model] = nil
		else
			release(mark)
			table.insert(free, mark)
		end
	end
	for _, watcher in wanted do
		local mark = table.remove(free)
		if not mark then
			mark = buildMark(self._parent)
			table.insert(self._marks, mark)
		end
		self:_draw(mark :: Mark, watcher)
	end
end

function AwarenessController:Start()
	self._parent = player:WaitForChild("PlayerGui")
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= REFRESH_SECONDS then
			self._clock = 0
			self:_refresh()
		end
	end)
end

function AwarenessController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for _, mark in self._marks do
		mark.gui:Destroy()
	end
	table.clear(self._marks)
end

local function readNumber(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- The word by the kaiju's health. `Update` is called for as long as that is on screen.
function AwarenessController.Tag(
	parent: Instance,
	position: UDim2,
	size: UDim2
): (health: number, accent: Color3) -> ()
	local tag = Instance.new("Frame")
	tag.Name = "Seen"
	tag.Position = position
	tag.Size = size
	-- Not a word about sneaking until something has looked its way for the first time.
	tag.Visible = false
	tag.Parent = parent
	local skin = Look.Dress(tag, "Ink")
	local eye = Look.Icon(tag, "Eye", 22)
	eye.AnchorPoint = Vector2.new(0, 0.5)
	eye.Position = UDim2.new(0, 12, 0.5, 0)
	local word = UiKit.Label(
		tag,
		UDim2.fromOffset(38, 0),
		UDim2.new(1, -48, 1, 0),
		24,
		C.Bone,
		Look.Face.Shout
	)
	word.TextWrapped = false
	local hurtAt, lastHealth = -math.huge, 0
	local last = ""
	return function(health: number, accent: Color3)
		local now = os.clock()
		if health < lastHealth - 0.001 then
			hurtAt = now
		end
		lastHealth = health
		local text = if now - hurtAt < HURT_SECONDS
			then "SPOTTED"
			else PerceptionRules.Word(
				readNumber(ATTRIBUTE.SeenBy),
				readNumber(ATTRIBUTE.Noticing),
				TUNING
			)
		local ink = if text == "HIDDEN" then accent elseif text == "NOTICED" then C.Ink else C.White
		word.TextColor3 = ink
		eye.ImageColor3 = ink
		if text == last then
			return
		end
		word.Text = text
		if text == "HIDDEN" then
			skin.Set("Ink")
		else
			skin.Set("Paint", if text == "SPOTTED" then C.Red else C.Yellow)
		end
		if text ~= "HIDDEN" then
			tag.Visible = true
		end
		if last ~= "" and text ~= "HIDDEN" then
			Look.Pop(tag, 1.25)
		end
		last = text
	end
end

return AwarenessController
