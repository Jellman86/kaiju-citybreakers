--!strict

-- Pushes a vehicle along the ground, or through the air if that is where it is: the sea
-- coming in through a dome does it, and so does a kaiju. It slides fast at first and comes to
-- rest, or stops at the first wall. A player in it is told where it went, and drives on from there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)

local STEP_SECONDS = 0.05
-- Where a vehicle feels for walls: across it, from its middle.
local FEELERS = { -4, 0, 4 }
local NOSE = 9

type Slide = { push: Vector3, furthest: number, seconds: number, gone: number, startedAt: number }

local slides = {} :: { [Model]: Slide }
local connection: RBXScriptConnection? = nil
local clock = 0

local VehicleShove = {}

local function hasRoom(model: Model, frame: CFrame, step: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local across = step.Unit:Cross(Vector3.yAxis)
	for _, side in FEELERS do
		local from = frame.Position + across * side + Vector3.new(0, 2, 0)
		if workspace:Raycast(from, step + step.Unit * NOSE, params) then
			return false
		end
	end
	return true
end

local function move(model: Model, slide: Slide, now: number): boolean
	local health = model:GetAttribute(VehicleContract.Attribute.Health)
	if not model:IsDescendantOf(workspace) or type(health) ~= "number" or health <= 0 then
		return false
	end
	local done = math.clamp((now - slide.startedAt) / slide.seconds, 0, 1)
	local wanted = slide.furthest * (1 - (1 - done) ^ 2)
	local step = slide.push * (wanted - slide.gone)
	slide.gone = wanted
	if step.Magnitude > 0.01 then
		local frame = model:GetPivot()
		if not hasRoom(model, frame, step) then
			return false
		end
		model:PivotTo(frame + step)
		model:SetAttribute(VehicleDrive.ResetAttribute, frame + step)
	end
	return done < 1
end

local function sweep(dt: number)
	clock += dt
	if clock < STEP_SECONDS then
		return
	end
	clock = 0
	local now = os.clock()
	for model, slide in slides do
		if not move(model, slide, now) then
			slides[model] = nil
		end
	end
	if next(slides) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

-- `push` is which way, one stud long. A new one takes over from whatever moved it before.
function VehicleShove.Push(model: Model, push: Vector3, furthest: number, seconds: number)
	slides[model] =
		{ push = push, furthest = furthest, seconds = seconds, gone = 0, startedAt = os.clock() }
	if not connection then
		connection = RunService.Heartbeat:Connect(sweep)
	end
end

function VehicleShove.Clear()
	table.clear(slides)
end

return table.freeze(VehicleShove)
