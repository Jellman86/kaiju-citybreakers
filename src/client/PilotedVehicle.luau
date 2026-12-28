--!strict

-- The one vehicle this player is driving. It moves here, on their own device, so
-- it answers at once and glides at any frame rate; the server is told where it went
-- and may put it back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)

local player = Players.LocalPlayer

local PilotedVehicle = {}

local model: Model? = nil
local spec: VehicleDrive.Spec? = nil
local state: VehicleDrive.State? = nil
-- Where the server is taking it while its driver has no say.
local carriedTo: Vector3? = nil
local params: RaycastParams? = nil
local readInput: (() -> VehicleDrive.Input)? = nil
local resetConnection: RBXScriptConnection? = nil
-- A jet flies by rules of its own (JetFlight), which its controller knows.
export type Flyer = {
	Step: (dt: number) -> CFrame,
	Frame: () -> CFrame,
	Pace: () -> number,
	-- The server has put it somewhere.
	PutAt: (frame: CFrame) -> (),
}
local flyer: Flyer? = nil
-- How fast it catches up with that place, which is only told twenty times a second.
local CARRY_RATE = 14

local function isHeld(vehicle: Model): boolean
	local stunnedUntil = vehicle:GetAttribute(VehicleContract.Attribute.StunnedUntil)
	return type(stunnedUntil) == "number" and Workspace:GetServerTimeNow() < stunnedUntil
end

function PilotedVehicle.End()
	model, spec, state, params, readInput = nil, nil, nil, nil, nil
	carriedTo, flyer = nil, nil
	if resetConnection then
		resetConnection:Disconnect()
		resetConnection = nil
	end
end

function PilotedVehicle.Begin(
	vehicle: Model,
	vehicleSpec: VehicleDrive.Spec,
	read: () -> VehicleDrive.Input
)
	PilotedVehicle.End()
	local ignored = { vehicle :: Instance }
	if player.Character then
		table.insert(ignored, player.Character)
	end
	model = vehicle
	spec = vehicleSpec
	state = VehicleDrive.Begin(vehicle:GetPivot())
	params = VehicleDrive.Params(ignored)
	readInput = read
	resetConnection = vehicle
		:GetAttributeChangedSignal(VehicleDrive.ResetAttribute)
		:Connect(function()
			local frame = vehicle:GetAttribute(VehicleDrive.ResetAttribute)
			if typeof(frame) ~= "CFrame" then
				return
			end
			if isHeld(vehicle) and state then
				carriedTo = frame.Position
			else
				state = VehicleDrive.Begin(frame)
			end
		end)
end

function PilotedVehicle.BeginFlight(vehicle: Model, own: Flyer)
	PilotedVehicle.End()
	model = vehicle
	flyer = own
	resetConnection = vehicle
		:GetAttributeChangedSignal(VehicleDrive.ResetAttribute)
		:Connect(function()
			local frame = vehicle:GetAttribute(VehicleDrive.ResetAttribute)
			if typeof(frame) == "CFrame" then
				own.PutAt(frame)
			end
		end)
end

-- Moves the vehicle on by one frame, if this is the one being driven, and says
-- where it is now.
function PilotedVehicle.Step(vehicle: Model, dt: number): CFrame?
	if vehicle == model and flyer then
		return flyer.Step(dt)
	end
	if vehicle ~= model or not spec or not state or not params or not readInput then
		return nil
	end
	if isHeld(vehicle) then
		state.velocity = Vector3.zero
		state.speed = 0
		state.turn = 0
		if carriedTo then
			state.position = state.position:Lerp(carriedTo, 1 - math.exp(-dt * CARRY_RATE))
		end
	else
		carriedTo = nil
		VehicleDrive.Step(spec, state, readInput(), dt, params)
	end
	return VehicleDrive.Frame(state)
end

function PilotedVehicle.Is(vehicle: Model): boolean
	return vehicle == model
end

-- How fast it is going, as a share of its best, and the way it is moving.
function PilotedVehicle.Pace(): number
	if flyer then
		return flyer.Pace()
	end
	if not state or not spec then
		return 0
	end
	local flat = if VehicleDrive.Flies(spec.kind)
		then (state.velocity * Vector3.new(1, 0, 1)).Magnitude
		else math.abs(state.speed)
	return math.clamp(flat / math.max(1, VehicleDrive.TopSpeed(spec)), 0, 1)
end

function PilotedVehicle.Reversing(): boolean
	return state ~= nil and state.speed < -1
end

function PilotedVehicle.Airborne(): boolean
	return flyer ~= nil or (state ~= nil and state.airborne)
end

-- For the server.
function PilotedVehicle.Pose(): CFrame?
	if flyer then
		return flyer.Frame()
	end
	return if state then VehicleDrive.Frame(state) else nil
end

return table.freeze(PilotedVehicle)
