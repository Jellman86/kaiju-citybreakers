--!strict

-- Every special place has a light of its own (PlaceMoods). This finds the one the camera is
-- near, has it drawn (PlaceMoodScene) and turns the light of the whole sky over to it on the
-- way in and back again on the way out.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PlaceMoodScene = require(script.Parent.Parent.World.PlaceMoodScene)
local PlaceMoods = require(script.Parent.Parent.World.PlaceMoods)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local LOOK_SECONDS = 0.4
-- Beyond the edge of a place, before it is drawn, and before it is put away.
local SEEN, FORGOTTEN = 420, 560
-- How much the light has to change before the sky is asked to change with it.
local STEP = 0.02

local PlaceMoodController = {}
PlaceMoodController.__index = PlaceMoodController

function PlaceMoodController.new(skyController: any)
	return setmetatable({
		_sky = skyController,
		_place = nil :: WorldPlan.WildPlace?,
		_scene = nil :: any,
		_folder = nil :: Folder?,
		_grade = nil :: ColorCorrectionEffect?,
		_lookClock = 1,
		_shaded = 0,
		_connections = {} :: { RBXScriptConnection },
	}, PlaceMoodController)
end

local function nearest(eye: Vector3): (WorldPlan.WildPlace?, number)
	local best: WorldPlan.WildPlace?, short = nil, math.huge
	for _, place in WorldPlan.WildPlaces do
		local away = ((place.center - eye) * FLAT).Magnitude - place.flat
		if away < short then
			best, short = place, away
		end
	end
	return best, short
end

function PlaceMoodController:_leave()
	if self._scene then
		self._scene:Destroy()
		self._scene = nil
	end
	self._place = nil
	self:_shade(nil, 0)
end

function PlaceMoodController:_look(eye: Vector3)
	local place, away = nearest(eye)
	local current = self._place
	if current and (place ~= current or away > FORGOTTEN) then
		self:_leave()
	end
	if place and place ~= self._place and away < SEEN then
		local mood = PlaceMoods.For(place.id)
		if mood then
			self._place = place
			self._scene = PlaceMoodScene.new(
				place,
				mood,
				self._folder,
				player:GetAttribute("ReducedEffects") == true
			)
		end
	end
end

function PlaceMoodController:_shade(mood: PlaceMoods.Mood?, share: number)
	local isEnd = share == 0 or share == 1
	if share == self._shaded or (not isEnd and math.abs(share - self._shaded) < STEP) then
		return
	end
	self._shaded = share
	self._sky:SetShade(mood, share)
	local grade = self._grade :: ColorCorrectionEffect
	grade.Enabled = share > 0 and mood ~= nil
	if mood then
		grade.TintColor = WHITE:Lerp(mood.tint, share)
		grade.Saturation = mood.saturation * share
		grade.Contrast = mood.contrast * share
	end
end

local function bodyAt(): Vector3?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root.Position else nil
end

function PlaceMoodController:_step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	self._lookClock += dt
	if self._lookClock >= LOOK_SECONDS then
		self._lookClock = 0
		self:_look(eye)
	end
	local place, scene = self._place :: WorldPlan.WildPlace?, self._scene
	if place and scene then
		scene:Step(dt, eye, bodyAt())
		self:_shade(PlaceMoods.For(place.id), PlaceMoods.Within(place.flat, eye - place.center))
	end
end

function PlaceMoodController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "PlaceMoods"
	folder.Parent = Workspace
	self._folder = folder
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "PlaceMood"
	grade.Enabled = false
	grade.Parent = Lighting
	self._grade = grade
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self:_step(dt)
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("ReducedEffects"):Connect(function()
			self:_leave()
		end)
	)
end

function PlaceMoodController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._grade then
		self:_leave()
		self._grade:Destroy()
		self._grade = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return PlaceMoodController
