--!strict

-- Lifts this player's own kaiju off the ground. Roblox's jump does nothing for a body
-- ten times the usual size, so this gives it the speed itself, once it has crouched.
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
	self._onLanded()
end

function Leap:Reset()
	self._phase = "Ground"
	self._root, self._humanoid = nil, nil
end

function Leap:Destroy()
	self._connection:Disconnect()
end

return Leap
