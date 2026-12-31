--!strict

-- A kaiju's own evolution, as it sees it: two seconds of nothing but itself. The camera
-- goes round it while it roars, black bars close in, and its new strength is written
-- across the screen. The server keeps it from harm for as long (KaijuService.Shelter).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Look = require(script.Parent.Parent.Look)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local PanelState = require(script.Parent.Parent.PanelState)
local SceneStage = require(script.Parent.SceneStage)

local C = Look.Color
local STEP = "EvolveScene"
local SECONDS = 2.3
-- Studs from the middle of the body for each time its size, and how far round it goes.
local REACH, TURN = 78, math.rad(70)
-- Where it may start instead when a tower stands in the way of the front.
local SIDES = table.freeze({ 0, 65, -65, 130, -130, 180 })

local EvolveScene = {}
EvolveScene.Attribute = PanelState.Scene

local playing = false

-- Round to the first side from which nothing stands in front of it, or else the clearest.
local function clearSide(character: Model, middle: Vector3, front: number, reach: number): number
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local best, bestClear = front, -1
	for _, side in SIDES do
		local start = front + math.rad(side)
		local clear = 1
		for _, share in { 0, 0.5, 1 } do
			local angle = start + TURN * share
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
			local hit = Workspace:Raycast(middle, out, params)
			clear = math.min(clear, if hit then hit.Distance / reach else 1)
		end
		if clear >= 1 then
			return start
		elseif clear > bestClear then
			best, bestClear = start, clear
		end
	end
	return best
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
	-- Nothing else belongs in the picture.
	local screen = SceneStage.Open("EvolveScene")
	local stage = Instance.new("Frame")
	stage.AnchorPoint = Vector2.new(0.5, 1)
	stage.Position = UDim2.fromScale(0.5, SceneStage.Foot)
	stage.Size = UDim2.fromOffset(1000, 190)
	stage.BackgroundTransparency = 1
	stage.Parent = screen.gui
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

	local held = camera.CFrame
	local heldType = camera.CameraType
	-- Starts in front of it and a little to one side.
	local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	facing = if facing.Magnitude > 0.01 then facing.Unit else -Vector3.zAxis
	local size = KaijuForm.Of(character).scale
	local startAngle =
		clearSide(character, root.Position, math.atan2(facing.Z, facing.X) - TURN / 2, REACH * size)
	local startedAt = os.clock()
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	local still = player:GetAttribute("ReducedEffects") == true
	local function finish()
		RunService:UnbindFromRenderStep(STEP)
		screen.Close()
		if player.Character == character and player:GetAttribute("RoundActive") == true then
			camera.CameraType = heldType
			camera.CFrame = held
		else
			-- The round, or this kaiju, was over first: whoever has the view now takes it.
			camera.CameraType = Enum.CameraType.Custom
		end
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
		screen.Hold()
		if still then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		local angle = startAngle + TURN * share
		local middle = root.Position + Vector3.new(0, 7 * size, 0)
		local reach = (REACH - 12 * share) * size
		local eye = middle
			+ Vector3.new(
				math.cos(angle) * reach,
				(-6 + share * 13) * size,
				math.sin(angle) * reach
			)
		local hit = Workspace:Raycast(middle, eye - middle, ground)
		if hit then
			eye = hit.Position + hit.Normal * 4
		end
		camera.CFrame = CFrame.lookAt(eye, middle)
		if share > 0.86 then
			screen.SetBars((1 - share) / 0.14)
			scale.Scale *= 0.94
		end
	end)
end

return table.freeze(EvolveScene)
