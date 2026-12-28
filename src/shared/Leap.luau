--!strict

-- Gets a kaiju off the ground, by its own jump or by a bomb. Roblox's jump does nothing
-- for a body ten times the usual size, so this gives it the speed itself. Whoever
-- simulates the body runs this: a player's own device, or the server for the computer's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BlowRules = require(ReplicatedStorage.Shared.BlowRules)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)

type Phase = "Ground" | "Crouch" | "Lift" | "Air"

-- How hard a throw is held to its course, in studs a second squared.
local HOLD = 6000
-- Stopped for this long, it has hit something and drops.
local BLOCKED_SECONDS = 0.12

local Leap = {}
Leap.__index = Leap

function Leap.new(onLanded: () -> ())
	local self = setmetatable({
		_phase = "Ground" :: Phase,
		_since = -math.huge,
		-- How much higher than usual it is going.
		_times = 1,
		_root = nil :: BasePart?,
		_humanoid = nil :: Humanoid?,
		-- Which way a throw is carrying it, and what keeps that up.
		_drift = nil :: Vector3?,
		_carrier = nil :: { Instance }?,
		-- Since when something in the way has had it stopped.
		_blockedAt = nil :: number?,
		-- Where its own jump began, and whether it is to come down fists first.
		_startY = 0,
		_dives = false,
		-- A long leap that it asked for itself, though it is carried like a throw.
		_isOwn = false,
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
function Leap:Begin(character: Model, busy: boolean, times: number?): boolean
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
	self._times = times or 1
	self._startY, self._dives, self._isOwn = root.Position.Y, false, true
	self:_enter("Crouch")
	return true
end

-- Only out of its own jump: a kaiju that has been thrown has no say in it.
function Leap:CanDive(): boolean
	return (self._phase == "Lift" or self._phase == "Air") and self._isOwn and not self._dives
end

-- Down again at once, as soon as it is high enough.
function Leap:Dive()
	self._dives = self:CanDive()
	if self._dives then
		self:_drop()
	end
end

function Leap:_stepDive(root: BasePart)
	local velocity, slam = root.AssemblyLinearVelocity, BlowRules.Slam
	local isHigh = root.Position.Y - self._startY >= slam.LeastRise
	if self._dives and velocity.Y > -slam.DiveSpeed * 0.8 and (isHigh or velocity.Y < 12) then
		root.AssemblyLinearVelocity =
			Vector3.new(velocity.X * slam.Keeps, -slam.DiveSpeed, velocity.Z * slam.Keeps)
	end
end

-- Roblox's legs brake a body in the air, harder the fewer frames there are, so a throw
-- would come down short and shortest on a slow device. This holds the speed along the
-- ground for as long as the throw lasts. What it runs into still stops it.
function Leap:_hold(root: BasePart, drift: Vector3)
	self:_drop()
	local attachment = Instance.new("Attachment")
	attachment.Name = "ThrowPoint"
	attachment.Parent = root
	local carrier = Instance.new("LinearVelocity")
	carrier.Name = "ThrowCarrier"
	carrier.Attachment0 = attachment
	carrier.RelativeTo = Enum.ActuatorRelativeTo.World
	carrier.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	carrier.PrimaryTangentAxis = Vector3.xAxis
	carrier.SecondaryTangentAxis = Vector3.zAxis
	carrier.PlaneVelocity = Vector2.new(drift.X, drift.Z)
	carrier.MaxForce = root.AssemblyMass * HOLD
	carrier.Parent = root
	self._drift = drift
	self._carrier = { attachment, carrier }
end

function Leap:_drop()
	for _, piece in self._carrier or {} do
		piece:Destroy()
	end
	self._drift, self._carrier, self._blockedAt = nil, nil, nil
end

-- Sends it flying, whatever it was doing. `isOwn` is for a leap that it meant to make.
function Leap:Throw(character: Model, velocity: Vector3, isOwn: boolean?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	self._humanoid, self._root = humanoid, root
	self._startY, self._dives, self._isOwn = root.Position.Y, false, isOwn == true
	self:_hold(root, velocity * Vector3.new(1, 0, 1))
	self:_enter("Lift")
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = velocity
end

-- A wall in the way takes the speed out of it for good, but one bad frame does not.
function Leap:_carry(root: BasePart)
	local drift = self._drift
	if not drift or drift.Magnitude <= 1 then
		return
	end
	if root.AssemblyLinearVelocity:Dot(drift.Unit) / drift.Magnitude >= 0.4 then
		self._blockedAt = nil
		return
	end
	local now = os.clock()
	local blockedAt = self._blockedAt or now
	self._blockedAt = blockedAt
	if now - blockedAt >= BLOCKED_SECONDS and now - self._since > LeapRules.LiftSeconds then
		self:_drop()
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
				Vector3.new(velocity.X, LeapRules.Speed(workspace.Gravity, self._times), velocity.Z)
		end
	elseif self._phase == "Lift" then
		if not grounded then
			self:_enter("Air")
		elseif
			LeapRules.IsDown({
				grounded = grounded,
				walking = humanoid:GetState() ~= Enum.HumanoidStateType.Freefall,
				elapsed = elapsed,
				rise = root.Position.Y - self._startY,
				climb = root.AssemblyLinearVelocity.Y,
			})
		then
			self:_land()
		else
			self:_stepDive(root)
		end
	elseif grounded then
		self:_land()
	else
		self:_stepDive(root)
	end
end

function Leap:_land()
	self:_enter("Ground")
	self:_drop()
	self._dives = false
	self._onLanded()
end

function Leap:Reset()
	self._phase = "Ground"
	self._dives = false
	self:_drop()
	self._root, self._humanoid = nil, nil
end

function Leap:Destroy()
	self._connection:Disconnect()
	self:_drop()
end

return Leap
