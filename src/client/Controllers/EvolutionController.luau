--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local EvolvePosters = require(script.Parent.Parent.EvolvePosters)
local EvolveScene = require(script.Parent.Parent.Effects.EvolveScene)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local player = Players.LocalPlayer

local C = Look.Color
-- Ready and not looked at for this long, the posters come up by themselves.
local OPEN_SECONDS = 30
-- And this long after that the first is taken, so that nobody plays on without.
local AUTO_PICK_SECONDS = 25
local COUNT_FROM = 15
-- How long they stay up when somebody only wants to see what is coming.
local PEEK_SECONDS = 12
-- The press that puts them up must not choose one as well.
local SETTLE_SECONDS = 0.35
local PICK_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
}
local PAD_KEYS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadRight }
local HEART, LIQUID = 128, 104
local ASIDE = 62
-- How often the heart is looked at while nothing about it is moving.
local IDLE_SECONDS = 0.05

local function parseIds(raw: any): { string }
	local out = {} :: { string }
	if type(raw) ~= "string" or raw == "" then
		return out
	end
	for part in string.gmatch(raw, "[^,]+") do
		table.insert(out, part)
	end
	return out
end

local function numberOn(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local EvolutionController = {}
EvolutionController.__index = EvolutionController

function EvolutionController.new(evolutionSelectRemote: RemoteEvent, roundController: any)
	return setmetatable({
		_remote = evolutionSelectRemote,
		_roundController = roundController,
		_gui = nil :: ScreenGui?,
		_posters = nil :: EvolvePosters.EvolvePosters?,
		_pendingIds = {} :: { string },
		_openAt = math.huge,
		_pickAt = math.huge,
		_openedAt = -math.huge,
		_peekUntil = 0,
		_pad = nil :: any,
		_standingPad = nil :: any,
		_connections = {} :: { RBXScriptConnection },
	}, EvolutionController)
end

function EvolutionController:_choose(index: number)
	local id = self._pendingIds[index]
	if not id or os.clock() - self._openedAt < SETTLE_SECONDS then
		return
	end
	self._remote:FireServer({ evolutionId = id })
	table.clear(self._pendingIds)
	self:_close()
end

function EvolutionController:_close()
	local posters = self._posters
	if posters then
		posters.Close()
	end
	self._peekUntil = 0
	player:SetAttribute(PanelState.CardsUp, nil)
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function EvolutionController:_open()
	local posters = self._posters
	if not posters or posters.IsOpen() or PanelState.IsOpen() then
		return
	end
	local ready = #self._pendingIds > 0
	local ids = self._pendingIds
	if not ready then
		local level = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
		if type(level) == "number" and level >= #EconomyContract.EvolutionThresholds then
			-- The ring is for rampages now, and there is nothing left to look forward to here.
			return
		end
		ids = parseIds(player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionOffer))
		self._peekUntil = os.clock() + PEEK_SECONDS
	end
	if #ids == 0 then
		return
	end
	self._openedAt = os.clock()
	posters.Open(ids, ready, KaijuForm.Of(player.Character).accent)
	player:SetAttribute(PanelState.CardsUp, true)
	Sfx.Play(if ready then "Upgrade" else "Click")
	if ready then
		local actions = {} :: { ActionPad.Action }
		for index, key in PAD_KEYS do
			local definition = EconomyContract.GetEvolutionDef(ids[index] or "")
			if definition then
				table.insert(actions, {
					id = `evolve{index}`,
					label = string.upper(definition.title),
					pad = { key },
					quiet = true,
					pressed = function()
						self:_choose(index)
					end,
				})
			end
		end
		self._pad = ActionPad.Open("Evolution", ActionPad.Priority.Menu, actions)
	end
end

function EvolutionController:_toggle()
	local posters = self._posters
	if posters and posters.IsOpen() then
		if os.clock() - self._openedAt > SETTLE_SECONDS then
			self:_close()
		end
	else
		self:_open()
	end
end

-- The mouth in the middle at the bottom that fills up with what the kaiju eats. Always
-- there, and pressing it shows what comes next: nobody can want an evolution they have
-- never been shown.
function EvolutionController:_buildHeart(gui: ScreenGui)
	local heart = Instance.new("TextButton")
	heart.Name = "EvolveHeart"
	heart.Text = ""
	heart.AutoButtonColor = false
	heart.Selectable = false
	heart.BackgroundTransparency = 1
	heart.AnchorPoint = Vector2.new(0.5, 1)
	heart.Size = UDim2.fromOffset(150, 152)
	heart.Visible = false
	heart.Parent = gui
	MarkerLayer.KeepClear(heart)
	HudScale.Attach(heart, 0.66)
	HudScale.Bind(heart, function()
		-- On a phone the ring of buttons reaches the middle, so it makes room, and the
		-- kaiju can be seen past it.
		local aside = if HudScale.IsTouch() and HudScale.IsCompact() then ASIDE else 0
		heart.Position = UDim2.new(0.5, -aside, 1, -4)
	end)
	-- Beats when it is full.
	local beat = Instance.new("Frame")
	beat.Name = "Beat"
	beat.AnchorPoint = Vector2.new(0.5, 0.5)
	beat.Position = UDim2.fromOffset(75, 68)
	beat.Size = UDim2.fromOffset(HEART, HEART)
	beat.BackgroundTransparency = 1
	beat.Parent = heart
	local pulse = Instance.new("UIScale")
	pulse.Parent = beat
	local burst = Look.Shape(beat, "Burst", C.Yellow)
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = UDim2.fromScale(0.5, 0.5)
	burst.Size = UDim2.fromScale(1.7, 1.42)
	burst.ZIndex = 0
	local liquid = Look.Shape(beat, "Disc")
	liquid.AnchorPoint = Vector2.new(0.5, 0.5)
	liquid.Position = UDim2.fromScale(0.5, 0.5)
	liquid.Size = UDim2.fromOffset(LIQUID + 8, LIQUID + 8)
	liquid.ZIndex = 1
	local level = Look.Level(liquid, true)
	local icon = Look.Icon(beat, "Evolve", 62, C.Bone)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 2
	local fangs = Look.Shape(beat, "Fangs")
	fangs.ZIndex = 3
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 1)
	label.Size = UDim2.new(1, 40, 0, 32)
	label.FontFace = Look.Face.Shout
	LocaleFit.SetTextSize(label, 27)
	label.TextColor3 = C.Bone
	label.ZIndex = 4
	label.Parent = heart
	Look.Outline(label, 4.5)
	local cap = Buttons.CreateCap(heart, 30, nil)
	cap.frame.AnchorPoint = Vector2.new(0.5, 0)
	cap.frame.Position = UDim2.new(0.5, 0, 0, -6)
	cap.frame.ZIndex = 5
	heart.Activated:Connect(function()
		self:_toggle()
	end)

	local filled = 0
	local lastEnergy = 0
	-- Says whether it is still on the move, and has to be drawn again in the next frame.
	return function(energy: number, evolved: number, resting: number, dt: number): boolean
		local ready = #self._pendingIds > 0
		-- With nothing left to evolve into, each full ring is a rampage.
		local isGrown = evolved >= #EconomyContract.EvolutionThresholds
		local threshold = EconomyContract.RingEnergy(evolved)
		local accent = KaijuForm.Of(player.Character).accent
		local wanted = if ready then 1 else math.clamp(energy / threshold, 0, 1)
		filled += (wanted - filled) * math.min(1, dt * 7)
		if math.abs(filled - wanted) < 0.004 then
			filled = wanted
		end
		-- What it eats counts while it rests as well, for half, and never for the last bite.
		local isFull = resting > 0
			and not isGrown
			and energy >= threshold * EconomyContract.RestingFull - 0.5
		local paint = if ready
			then C.Yellow
			elseif resting > 0 then accent:Lerp(C.Slate, 0.6)
			else accent
		level.Set(filled, paint, C.Soot)
		icon.ImageColor3 = if ready then C.Ink else C.Bone
		local words = if ready
			then "EVOLVE!"
			elseif isGrown then `{math.floor(energy)}/{threshold} RAMPAGE`
			elseif isFull then `EVOLVE IN {resting}`
			else `{math.floor(energy)}/{threshold} ENERGY`
		if label.Text ~= words then
			label.Text = words
		end
		label.TextColor3 = if ready then C.Yellow else C.Bone
		burst.Visible = ready
		local now = os.clock()
		if ready then
			burst.Rotation = math.floor(now * 5) % 2 * 9
			-- Two knocks and a pause, as a heart does.
			local phase = now * 1.5 % 1
			local knock = math.max(0, 1 - math.abs(phase - 0.08) * 12)
				+ math.max(0, 1 - math.abs(phase - 0.28) * 12) * 0.7
			pulse.Scale = 1.06 + knock * 0.12
		elseif energy > lastEnergy then
			-- Another mouthful.
			pulse.Scale = 1.14
		else
			pulse.Scale += (1 - pulse.Scale) * math.min(1, dt * 9)
		end
		lastEnergy = energy
		local gamepad = Buttons.Device() == "Gamepad"
		cap.frame.Visible = Buttons.Device() ~= "Touch" and not isGrown
		if cap.frame.Visible then
			cap.Set(ActionPad.KeyFor("evolve", gamepad))
		end
		return ready or filled ~= wanted or math.abs(pulse.Scale - 1) > 0.002
	end,
		heart
end

function EvolutionController:Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "KaijuEvolutionHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 10
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	local draw, heart = self:_buildHeart(gui)
	local posters = EvolvePosters.New(function(index)
		self:_choose(index)
	end, function()
		self:_toggle()
	end)
	self._posters = posters

	local attributes = EconomyContract.PlayerAttribute
	local function refreshPending()
		self:_close()
		self._pendingIds = parseIds(player:GetAttribute(attributes.EvolutionChoicesPending))
		if #self._pendingIds > 0 then
			self._openAt = os.clock() + OPEN_SECONDS
			self._pickAt = self._openAt + AUTO_PICK_SECONDS
			Sfx.Play("Upgrade")
		end
	end

	local idle, isMoving = 0, false
	local function syncStandingPad(wanted: boolean)
		if wanted and not self._standingPad then
			self._standingPad = ActionPad.Open("Evolve", ActionPad.Priority.OnFoot, {
				{
					id = "evolve",
					label = "EVOLVE",
					keys = { Enum.KeyCode.V },
					pad = { Enum.KeyCode.DPadDown },
					quiet = true,
					pressed = function()
						self:_toggle()
					end,
				},
			})
		elseif not wanted and self._standingPad then
			self._standingPad:Close()
			self._standingPad = nil
		end
	end

	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(attributes.EvolutionChoicesPending):Connect(refreshPending)
	)
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			local slot = PICK_KEYS[input.KeyCode]
			if slot and not processed and posters.IsOpen() and not PanelState.IsOpen() then
				self:_choose(slot)
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(frameTime)
			idle += frameTime
			if not isMoving and idle < IDLE_SECONDS then
				return
			end
			local dt = if isMoving then frameTime else math.min(idle, IDLE_SECONDS)
			idle, isMoving = 0, false
			local snapshot = self._roundController:GetSnapshot()
			local show = snapshot ~= nil
				and snapshot.phase == "Active"
				and PlayerRole.IsKaiju(player)
			if not show then
				heart.Visible = false
				if posters.IsOpen() then
					self:_close()
				end
				syncStandingPad(false)
				return
			end
			local evolved = numberOn(attributes.EvolutionLevel)
			local energy = numberOn(attributes.BioEnergy)
			local threshold = EconomyContract.EvolutionThresholds[evolved + 1]
			local resting = math.max(
				0,
				math.ceil(numberOn(attributes.EvolutionRestUntil) - Workspace:GetServerTimeNow())
			)
			heart.Visible = not posters.IsOpen()
				and not PanelState.IsOpen()
				and player:GetAttribute(EvolveScene.Attribute) ~= true
			isMoving = draw(energy, evolved, resting, dt)
			syncStandingPad(threshold ~= nil)

			local now = os.clock()
			local ready = #self._pendingIds > 0
			if posters.IsOpen() then
				if PanelState.IsOpen() or (not ready and now >= self._peekUntil) then
					self:_close()
				elseif ready then
					local left = math.ceil(self._pickAt - now)
					posters.SetFooter(if left <= COUNT_FROM then `PICK ONE! {left}` else "PICK ONE")
				else
					posters.SetFooter(
						`SMASH BUILDINGS FOR {math.max(0, (threshold or 0) - math.floor(energy))} MORE ENERGY`
					)
				end
			elseif ready and now >= self._openAt then
				self:_open()
			end
			if ready and now >= self._pickAt then
				self:_choose(1)
			end
		end)
	)
	refreshPending()
end

function EvolutionController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:_close()
	if self._standingPad then
		self._standingPad:Close()
		self._standingPad = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return EvolutionController
