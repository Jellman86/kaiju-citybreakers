--!strict

-- A kaiju's own evolution, as it sees it: two seconds of nothing but itself. The camera
-- goes round it while it roars, black bars close in, and its new strength is written
-- across the screen. The server keeps it from harm for as long (KaijuService.Shelter).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)

local C = Look.Color
local STEP = "EvolveScene"
local SECONDS = 2.3
-- Studs from the middle of the body, and how far round it goes.
local REACH, TURN = 92, math.rad(70)

local EvolveScene = {}
EvolveScene.Attribute = PanelState.Scene

local playing = false

local function bar(parent: Instance, top: boolean): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = C.Ink
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0, if top then 0 else 1)
	frame.Position = UDim2.fromScale(0, if top then 0 else 1)
	frame.Size = UDim2.fromScale(1, 0)
	frame.Parent = parent
	return frame
end

function EvolveScene.Play(
	character: Model,
	title: string,
	stat: string,
	icon: string,
	color: Color3
)
	local player = Players.LocalPlayer
	local root = character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if playing or not camera or not root or not root:IsA("BasePart") then
		return
	end
	playing = true
	player:SetAttribute(EvolveScene.Attribute, true)
	local gui = Instance.new("ScreenGui")
	gui.Name = "EvolveScene"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 40
	gui.Parent = player:WaitForChild("PlayerGui")
	local quick = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local bars = { bar(gui, true), bar(gui, false) }
	for _, frame in bars do
		TweenService:Create(frame, quick, { Size = UDim2.fromScale(1, 0.12) }):Play()
	end
	local stage = Instance.new("Frame")
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.fromScale(0.5, 0.88)
	stage.Size = UDim2.fromOffset(1000, 190)
	stage.BackgroundTransparency = 1
	stage.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale =
		math.clamp(math.min(camera.ViewportSize.X / 1060, camera.ViewportSize.Y / 640), 0.4, 1.8)
	scale.Parent = stage
	local scratches = Look.Shape(stage, "Scratches", color)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	scratches.Position = UDim2.fromOffset(520, 74)
	scratches.Size = UDim2.fromOffset(900, 168)
	local function words(said: string, size: number, y: number, paint: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromOffset(550, y)
		label.Size = UDim2.fromOffset(760, size + 10)
		label.FontFace = Look.Face.Shout
		label.TextSize = size
		label.TextColor3 = paint
		label.Text = said
		label.Rotation = -2
		label.ZIndex = 3
		label.Parent = stage
		Look.Outline(label, size / 11)
		return label
	end
	local name = words(string.upper(title), 92, 66, C.Bone)
	local under = words(stat, 44, 142, color)
	local picture = Look.Icon(stage, icon, 120, C.Bone)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromOffset(100, 80)
	picture.ZIndex = 3
	Look.Pop(name, 2.4, 0.3)
	Look.Pop(under, 0.2, 0.5)
	Look.Pop(picture, 2.4, 0.3)

	-- Nothing else belongs in the picture. Whatever was on comes back after it.
	local others = {} :: { ScreenGui }
	for _, other in (gui.Parent :: Instance):GetChildren() do
		if other:IsA("ScreenGui") and other ~= gui and other.Enabled then
			table.insert(others, other)
		end
	end
	local function setOthers(shown: boolean)
		for _, other in others do
			other.Enabled = shown
		end
	end

	local held = camera.CFrame
	local heldType = camera.CameraType
	-- Starts in front of it and a little to one side.
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	facing = if facing.Magnitude > 0.01 then facing.Unit else -Vector3.zAxis
	local startAngle = math.atan2(facing.Z, facing.X) - TURN / 2
	local startedAt = os.clock()
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	local still = player:GetAttribute("ReducedEffects") == true
	local function finish()
		RunService:UnbindFromRenderStep(STEP)
		gui:Destroy()
		setOthers(true)
		camera.CameraType = heldType
		camera.CFrame = held
		playing = false
		player:SetAttribute(EvolveScene.Attribute, nil)
	end
	-- After whatever else moves the camera, and before it is shaken.
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 4, function()
		local share = (os.clock() - startedAt) / SECONDS
		if share >= 1 or not root.Parent then
			finish()
			return
		end
		setOthers(false)
		if still then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		local angle = startAngle + TURN * share
		local middle = root.Position + Vector3.new(0, 8, 0)
		local reach = REACH - 14 * share
		local eye = middle
			+ Vector3.new(math.cos(angle) * reach, -6 + share * 14, math.sin(angle) * reach)
		local hit = Workspace:Raycast(middle, eye - middle, ground)
		if hit then
			eye = hit.Position + hit.Normal * 4
		end
		camera.CFrame = CFrame.lookAt(eye, middle)
		if share > 0.86 then
			for _, frame in bars do
				frame.Size = UDim2.fromScale(1, 0.12 * (1 - share) / 0.14)
			end
			scale.Scale *= 0.94
		end
	end)
end

return table.freeze(EvolveScene)
