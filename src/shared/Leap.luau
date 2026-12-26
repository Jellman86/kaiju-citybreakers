--!strict

-- Gets a kaiju off the ground, by its own jump or by a bomb. Roblox's jump does nothing
-- for a body ten times the usual size, so this gives it the speed itself. Whoever
-- simulates the body runs this: a player's own device, or the server for the computer's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LeapRules = require(ReplicatedStorage.Shared.LeapRules)

type Phase = "Ground" | "Crouch" | "Lift" | "Air"

local Leap = {}
Leap.__index = Leap

function Leap.new(onLanded: () -> ())
	local self = setmetatable({
		_phase = "Ground" :: Phase,
		_since = -math.huge,
		_root = nil :: BasePart?,
		_humanoid = nil :: Humanoid?,
		-- Which way a bomb is carrying it. Its legs would stop that at once otherwise.
		_drift = nil :: Vector3?,
		_onLanded = onLanded,
	}, Leap)
	self._connection = RunService.PreSimulation:Connect(function()
		self:_step()
	end)
	return self
end

function Leap:_enter(phase: Phase)
	self._phase = phase
	self._since = os.clock()
end

function Leap:IsUp(): boolean
	return self._phase ~= "Ground"
end

-- False when it cannot jump now.
function Leap:Begin(character: Model, busy: boolean): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		self:IsUp()
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
		or not LeapRules.CanLeap({
			grounded = humanoid.FloorMaterial ~= Enum.Material.Air,
			rested = os.clock() - self._since,
			busy = busy,
		})
	then
		return false
	end
	self._humanoid, self._root = humanoid, root
	self:_enter("Crouch")
	return true
end

-- Sends it flying, whatever it was doing.
function Leap:Throw(character: Model, velocity: Vector3)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	self._humanoid, self._root = humanoid, root
	self._drift = velocity * Vector3.new(1, 0, 1)
	self:_enter("Lift")
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = velocity
end

-- A wall in the way takes the speed out of it for good.
function Leap:_carry(root: BasePart)
	local drift = self._drift
	if drift and drift.Magnitude > 1 then
		local velocity = root.AssemblyLinearVelocity
		local kept = math.clamp(velocity:Dot(drift.Unit) / drift.Magnitude, 0, 1)
		if os.clock() - self._since > LeapRules.LiftSeconds and kept < 0.4 then
			self._drift = nil
			return
		end
		root.AssemblyLinearVelocity = Vector3.new(drift.X, velocity.Y, drift.Z)
	end
end

function Leap:_step()
	if self._phase == "Ground" then
		return
	end
	local root, humanoid = self._root, self._humanoid
	if not root or not humanoid or not root.Parent or humanoid.Health <= 0 then
		self:Reset()
		return
	end
	local elapsed = os.clock() - self._since
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	self:_carry(root)
	if self._phase == "Crouch" then
		if elapsed >= LeapRules.CrouchSeconds then
			self:_enter("Lift")
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			local velocity = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity =
				Vector3.new(velocity.X, LeapRules.Speed(workspace.Gravity), velocity.Z)
		end
	elseif self._phase == "Lift" then
		if not grounded then
			self:_enter("Air")
		elseif elapsed >= LeapRules.LiftSeconds then
			self:_land()
		end
	elseif grounded then
		self:_land()
	end
end

function Leap:_land()
	self:_enter("Ground")
	self._drift = nil
	self._onLanded()
end

function Leap:Reset()
	self._phase = "Ground"
	self._root, self._humanoid, self._drift = nil, nil, nil
end

function Leap:Destroy()
	self._connection:Disconnect()
end

return Leap
