--!strict

-- The start of a round. A commander first sees the kaiju get up in its lair and roar
-- (WakeShot has the rules), and then their own city. Whoever plays it sees the same from in
-- front of themselves, and everybody else hears it from wherever they are.
--
-- The lair is far from every city, so the server asks for it to be sent ahead (init.server).
-- If the kaiju or its ground has not come within a second there is no shot. However the
-- shot ends, `finish` runs once and hands back the camera and the screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Buttons = require(script.Parent.Parent.Buttons)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SceneStage = require(script.Parent.Parent.Effects.SceneStage)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local WalkControls = require(script.Parent.Parent.WalkControls)
local WakeShot = require(ReplicatedStorage.Shared.WakeShot)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local STEP = "OpeningShot"
-- The stick this far over is somebody who wants to be off.
local WALKS = 0.5
-- How far down to look for the ground: past the feet of any of them.
local DOWN = Vector3.new(0, -90, 0)
-- In case the frames stop coming, or one of them goes wrong.
local LATE_SECONDS = 0.6
local PRESSES = table.freeze({
	[Enum.UserInputType.Keyboard] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.Touch] = true,
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
})
local HINT = table.freeze({
	Touch = "Tap to skip",
	Gamepad = "Press any button to skip",
	Keyboard = "Press any key to skip",
})

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.IgnoreWater = true

type Kaiju = { character: Model, root: BasePart, lairId: string, facing: number }

local OpeningShotController = {}
OpeningShotController.__index = OpeningShotController

function OpeningShotController.new(
	roundController: any,
	cameraController: any,
	poserOf: (kaiju: Model) -> any
)
	return setmetatable({
		_rounds = roundController,
		_camera = cameraController,
		_poserOf = poserOf,
		_phase = "",
		_finish = nil :: (() -> ())?,
		_unsubscribe = nil :: (() -> ())?,
	}, OpeningShotController)
end

local function isBusy(): boolean
	return PanelState.IsOpen(PanelState.Attribute.Opening)
		or PanelState.IsDown()
		or player:GetAttribute("NeedsEvacuation") == true
end

local function hasPart(): boolean
	return PlayerRole.IsHuman(player) or PlayerRole.IsKaiju(player)
end

local function body(): (Model?, BasePart?)
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character and root and root:IsA("BasePart") then
		return character, root
	end
	return nil, nil
end

local function roar(character: Model, root: BasePart)
	Sfx.Roar(KaijuRoster.Of(character).id, root.Position)
end

-- Out from the kaiju at the camera's angle, `turn` round from its front.
local function outward(facing: number, turn: number): Vector3
	return Vector3.new(math.cos(facing + turn), 0, math.sin(facing + turn))
end

-- The kaiju in its lair, once its body has come and there is ground under it and under
-- the place the camera starts from.
local function findKaiju(): Kaiju?
	local character, root = body()
	if not character or not root or not character:FindFirstChild(KaijuRoster.ShellName) then
		return nil
	end
	local lair = WorldPlan.LairAt(root.Position)
	if not lair then
		return nil
	end
	local look = root.CFrame.LookVector
	local facing = math.atan2(look.Z, look.X)
	local view = WakeShot.View(0)
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	for _, reach in { 0, view.reach } do
		local from = root.Position + outward(facing, view.angle) * reach
		if not Workspace:Raycast(from, DOWN, ground) then
			return nil
		end
	end
	return { character = character, root = root, lairId = lair.id, facing = facing }
end

-- Written across the bottom the way its evolution is, in its own colour. Returns what
-- brings the words on.
local function write(stage: SceneStage.Stage, kind: KaijuRoster.Kind): () -> ()
	local camera = Workspace.CurrentCamera
	local screen = if camera then camera.ViewportSize else Vector2.new(1060, 640)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.fromScale(0.5, SceneStage.Foot)
	holder.Size = UDim2.fromOffset(1000, 150)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = stage.gui
	local scale = Instance.new("UIScale")
	scale.Scale = math.clamp(math.min(screen.X / 1060, screen.Y / 640), 0.4, 1.8)
	scale.Parent = holder
	local scratches = Look.Shape(holder, "Scratches", kind.accent)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	scratches.Position = UDim2.fromScale(0.5, 0.5)
	scratches.Size = UDim2.fromOffset(960, 150)
	local words = UiKit.Label(
		holder,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromOffset(900, 100),
		84,
		C.Bone,
		Face.Shout
	)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.TextWrapped = false
	words.Rotation = -2
	words.ZIndex = 3
	words.Text = `{string.upper(kind.name)} IS AWAKE!`
	Look.Outline(words, 7)
	return function()
		holder.Visible = true
		Look.Pop(words, 2.2, 0.3)
	end
end

-- In the black bar under the picture. Not before a press is listened to.
local function hint(stage: SceneStage.Stage): TextLabel
	local label = UiKit.Label(
		stage.bars[2],
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 1),
		math.round(20 * HudScale.Get(0.7)),
		C.Bone
	)
	label.TextWrapped = false
	label.Text = HINT[Buttons.Device()]
	label.Visible = false
	return label
end

function OpeningShotController:_play(kaiju: Kaiju, seconds: number)
	local character, root = kaiju.character, kaiju.root
	local poser = self._poserOf(character)
	local isOwn = character == player.Character
	-- One that was held over when it began does not count until it has been let go.
	local isStickFree = false
	local roarAt = WakeShot.RoarAt(kaiju.lairId)
	local startedAt = os.clock()
	local connections = {} :: { RBXScriptConnection }
	local stage: SceneStage.Stage? = nil
	local isOver, isRising, hasRoared = false, false, false

	local function letRoar()
		if hasRoared or not root:IsDescendantOf(Workspace) then
			return
		end
		hasRoared = true
		roar(character, root)
		CameraShake.AddAt(root.Position, 0.3, 500)
		-- It may have started on something else in the meantime.
		if character:GetAttribute("ClientPose") == "Wake" then
			poser:Play(character, "Roar")
		end
	end

	-- The screen and the camera first, and nothing before them that could go wrong. The
	-- panel is shut before the camera goes back: a mouse is not captured while one is open.
	local function finish()
		if isOver then
			return
		end
		isOver = true
		self._finish = nil
		RunService:UnbindFromRenderStep(STEP)
		if stage then
			stage.Close()
		end
		player:SetAttribute(PanelState.Scene, nil)
		PanelState.Set(PanelState.Attribute.Opening, false)
		self._camera:TakeBack()
		for _, connection in connections do
			connection:Disconnect()
		end
		-- Nobody misses the roar, and the body does not stay on its knees.
		letRoar()
	end
	self._finish = finish
	task.delay(seconds + LATE_SECONDS, finish)

	PanelState.Set(PanelState.Attribute.Opening, true)
	player:SetAttribute(PanelState.Scene, true)
	local opened = SceneStage.Open("OpeningShot")
	stage = opened
	local shout = write(opened, KaijuRoster.Of(character))
	local skip = hint(opened)
	poser:Play(character, "Wake")

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input)
			local isStick = input.KeyCode == Enum.KeyCode.Thumbstick1
				or input.KeyCode == Enum.KeyCode.Thumbstick2
			if
				PRESSES[input.UserInputType]
				and not isStick
				and not UserInputService:GetFocusedTextBox()
				and WakeShot.CanSkip(os.clock() - startedAt)
			then
				finish()
			end
		end)
	)

	-- After whatever else moves the camera, and before it is shaken.
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 4, function()
		local elapsed = os.clock() - startedAt
		local camera = Workspace.CurrentCamera
		if
			elapsed >= seconds
			or not camera
			or not root:IsDescendantOf(Workspace)
			or not hasPart()
			or isOwn ~= (character == player.Character)
			or isBusy()
		then
			finish()
			return
		end
		if isOwn then
			-- It would walk off on its knees.
			local stick = WalkControls.Stick()
			local isWalking = stick ~= nil and stick.Magnitude > WALKS
			if not isWalking then
				isStickFree = true
			elseif isStickFree and WakeShot.CanSkip(elapsed) then
				finish()
				return
			end
		end
		opened.Hold()
		if not isRising and elapsed >= roarAt - WakeShot.RiseSeconds then
			isRising = true
			poser:Release()
		end
		if not hasRoared and elapsed >= roarAt then
			letRoar()
			shout()
		end
		skip.Visible = WakeShot.CanSkip(elapsed)

		local view = WakeShot.View(elapsed / seconds)
		local middle = root.Position + Vector3.new(0, view.look, 0)
		local eye = root.Position
			+ outward(kaiju.facing, view.angle) * view.reach
			+ Vector3.new(0, view.eye, 0)
		local hit = Workspace:Raycast(middle, eye - middle, ground)
		if hit then
			eye = hit.Position + hit.Normal * 4
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = WakeShot.FieldOfView
		camera.CFrame = CFrame.lookAt(eye, middle)
		camera.Focus = CFrame.new(middle)
	end)
end

function OpeningShotController:_open()
	local askedAt = os.clock()
	local isOwn = PlayerRole.IsKaiju(player)
	local patience = WakeShot.PatienceOf(isOwn)
	local kaiju = findKaiju()
	while not kaiju and os.clock() - askedAt < patience and self._phase == "Active" do
		task.wait(0.05)
		kaiju = findKaiju()
	end
	if kaiju and self._phase == "Active" and hasPart() and not isBusy() then
		self:_play(kaiju, WakeShot.Length(os.clock() - askedAt, isOwn))
	else
		self:_announce()
	end
end

-- For everybody who does not see it: heard across the whole map.
function OpeningShotController:_announce()
	local character, root = body()
	if character and root then
		roar(character, root)
	end
end

function OpeningShotController:_onRound(snapshot: any)
	local before = self._phase
	self._phase = snapshot.phase
	if snapshot.phase == before then
		return
	end
	if self._finish then
		self._finish()
	end
	if
		WakeShot.IsWanted({
			before = before,
			phase = snapshot.phase,
			hasPart = hasPart(),
			isCalm = player:GetAttribute("ReducedEffects") == true,
			isBusy = isBusy(),
		})
	then
		task.spawn(function()
			self:_open()
		end)
	elseif snapshot.phase == "Active" and before ~= "" then
		-- Somebody who joins half way through has missed it.
		self:_announce()
	end
end

function OpeningShotController:Start()
	player:SetAttribute(PanelState.Attribute.Opening, false)
	self._unsubscribe = self._rounds:OnChanged(function(snapshot)
		self:_onRound(snapshot)
	end)
end

function OpeningShotController:Destroy()
	if self._unsubscribe then
		self._unsubscribe()
		self._unsubscribe = nil
	end
	if self._finish then
		self._finish()
	end
end

return OpeningShotController
