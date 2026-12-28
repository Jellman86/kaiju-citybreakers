--!strict

-- Watching the battle from the lobby. The server says where to look and brings that
-- part of the world along; this flies a slow circle round it and offers the next view.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudScale = require(script.Parent.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local C = Look.Color
local ATTRIBUTE = LobbyContract.Attribute

local STEP_NAME = "SpectateCamera"
local TURN_SPEED = 0.11
local CLIMB = 55
local CLIMB_STEPS = 7
local LOOK_SECONDS = 0.2
-- How far away and how high the camera flies for each kind of view, in studs.
local FLIGHT = table.freeze({
	kaiju = table.freeze({ away = 240, up = 94, lift = 22 }),
	player = table.freeze({ away = 46, up = 20, lift = 5 }),
	city = table.freeze({ away = 520, up = 250, lift = 40 }),
}) :: { [string]: { away: number, up: number, lift: number } }

local SpectateController = {}

local remote: RemoteEvent? = nil
local angle = 0
local middle: Vector3? = nil
local away, up, lift = 240, 94, 22
local wantedUp = 94
local lookedAt = 0
-- How wide the view was before, to give it back like that.
local ownFieldOfView: number? = nil

function SpectateController.IsWatching(): boolean
	return player:GetAttribute(ATTRIBUTE.Watching) ~= nil
end

function SpectateController.Begin()
	if remote and PlayerRole.IsSpectator(player) and not PanelState.IsOpen() then
		remote:FireServer(1)
	end
end

function SpectateController.End()
	if remote then
		remote:FireServer()
	end
end

-- The thing itself when it is here, which moves more smoothly than what the server
-- sends a few times a second.
local function liveTarget(kind: string): Vector3?
	local reported = player:GetAttribute(ATTRIBUTE.WatchAt)
	if typeof(reported) ~= "Vector3" then
		return nil
	end
	local character: Model? = nil
	if kind == "kaiju" then
		character = KaijuLocator.Character()
	elseif kind == "player" then
		for _, other in Players:GetPlayers() do
			if string.upper(other.DisplayName) == player:GetAttribute(ATTRIBUTE.WatchName) then
				character = other.Character
			end
		end
	end
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") and (root.Position - reported).Magnitude < 120 then
		return root.Position
	end
	return reported
end

-- How high the camera has to be for hills and towers not to hide what it follows.
local function heightToSee(focus: Vector3, around: Vector3, wanted: number): number
	local skip = {} :: { Instance }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	local kaiju = KaijuLocator.Character()
	if kaiju then
		table.insert(skip, kaiju)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	for step = 0, CLIMB_STEPS do
		local height = wanted + step * CLIMB
		local eye = around + Vector3.new(0, height, 0)
		if not Workspace:Raycast(focus, (eye - focus) * 1.08, params) then
			return height
		end
	end
	return wanted + CLIMB_STEPS * CLIMB
end

local function fly(dt: number)
	local kind = player:GetAttribute(ATTRIBUTE.Watching)
	local camera = Workspace.CurrentCamera
	local target = if type(kind) == "string" then liveTarget(kind) else nil
	if not camera or not target or type(kind) ~= "string" then
		return
	end
	local flight = FLIGHT[kind] or FLIGHT.kaiju
	local near = middle ~= nil and (middle :: Vector3 - target).Magnitude < 400
	local ease = if near then 1 - math.exp(-6 * dt) else 1
	middle = if middle and near then (middle :: Vector3):Lerp(target, ease) else target
	away += (flight.away - away) * ease
	lift += (flight.lift - lift) * ease
	angle += dt * TURN_SPEED
	local focus = (middle :: Vector3) + Vector3.new(0, lift, 0)
	-- Looks a little further round than it has got, so that it is up in time.
	local ahead = angle + TURN_SPEED
	if not near or os.clock() - lookedAt > LOOK_SECONDS then
		lookedAt = os.clock()
		local reach = Vector3.new(math.cos(ahead) * away, 0, math.sin(ahead) * away)
		wantedUp = heightToSee(focus, (middle :: Vector3) + reach, flight.up)
	end
	up += (wantedUp - up) * (if near then 1 - math.exp(-2.5 * dt) else 1)
	local eye = (middle :: Vector3)
		+ Vector3.new(math.cos(angle) * away, up, math.sin(angle) * away)
	camera.CameraType = Enum.CameraType.Scriptable
	ownFieldOfView = ownFieldOfView or camera.FieldOfView
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(eye, focus)
	camera.Focus = CFrame.new(focus)
end

local function letGo()
	middle = nil
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	-- Somebody who has joined a side has the view that goes with it (CameraController).
	if camera and ownFieldOfView and PlayerRole.IsSpectator(player) then
		camera.FieldOfView = ownFieldOfView
	end
	ownFieldOfView = nil
	if camera and humanoid then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
end

function SpectateController.Start(watchRemote: RemoteEvent)
	remote = watchRemote
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "SpectateHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 11
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -20)
	bar.Size = UDim2.fromOffset(640, 104)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	HudScale.Attach(bar, 0.72)
	local name =
		UiKit.Label(bar, UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 44), 38, C.Bone, Look.Face.Shout)
	name.TextWrapped = false
	Look.Outline(name, 5)
	local nextView = UiKit.KeyButton(
		bar,
		"NextView",
		"NEXT VIEW",
		Enum.KeyCode.Right,
		Enum.KeyCode.ButtonR1,
		C.Yellow,
		function()
			watchRemote:FireServer(1)
		end
	)
	nextView.button.Position = UDim2.fromOffset(92, 54)
	nextView.button.Size = UDim2.fromOffset(200, 50)
	local leave = UiKit.KeyButton(
		bar,
		"StopWatching",
		"BACK TO THE LOBBY",
		Enum.KeyCode.X,
		Enum.KeyCode.ButtonB,
		C.Steel,
		SpectateController.End
	)
	leave.button.Position = UDim2.fromOffset(308, 54)
	leave.button.Size = UDim2.fromOffset(240, 50)

	local flying = false
	local function sync()
		local watching = SpectateController.IsWatching()
		gui.Enabled = watching
		nextView.SetShown(watching)
		leave.SetShown(watching)
		name.Text = `WATCHING {player:GetAttribute(ATTRIBUTE.WatchName) or ""}`
		if watching == flying then
			return
		end
		flying = watching
		if watching then
			-- After the player's own camera, so that this one is what is seen.
			RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 20, fly)
		else
			RunService:UnbindFromRenderStep(STEP_NAME)
			letGo()
		end
	end
	player:GetAttributeChangedSignal(ATTRIBUTE.Watching):Connect(sync)
	player:GetAttributeChangedSignal(ATTRIBUTE.WatchName):Connect(sync)
	sync()
end

return SpectateController
