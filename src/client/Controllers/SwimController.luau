--!strict

-- Swims this player's commander about in The Deep (SwimRules): outside the domes, and in a
-- city once the sea has broken in. The engine's own swimming state gives the strokes and
-- the lean; it wants water it can see, and there is none, so the states that would end it
-- are switched off for as long as it lasts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ControlMode = require(script.Parent.Parent.ControlMode)
local DeepWater = require(script.Parent.Parent.World.DeepWater)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local JetpackController = require(script.Parent.JetpackController)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SeatController = require(script.Parent.SeatController)
local SprintController = require(script.Parent.SprintController)
local SwimRules = require(ReplicatedStorage.Shared.SwimRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local State = Enum.HumanoidStateType
local ENDS_IT = {
	State.FallingDown,
	State.Freefall,
	State.GettingUp,
	State.Jumping,
	State.Landed,
	State.Running,
	State.RunningNoPhysics,
	State.Climbing,
}

local player = Players.LocalPlayer
local SwimController = {}

type Swim = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	force: VectorForce,
	was: { [Enum.HumanoidStateType]: boolean },
	liftUntil: number,
}

local swim: Swim? = nil
local airborne = 0
local wasWet = false
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
ground.IgnoreWater = true
ground.RespectCanCollide = true

function SwimController.IsSwimming(): boolean
	return swim ~= nil
end

local function stop()
	local now = swim
	if not now then
		return
	end
	swim = nil
	airborne = 0
	now.force:Destroy()
	JetpackController.SetInWater(false)
	if now.humanoid.Parent then
		for state, enabled in now.was do
			now.humanoid:SetStateEnabled(state, enabled)
		end
		if now.humanoid.Health > 0 and now.humanoid:GetState() == State.Swimming then
			now.humanoid:ChangeState(State.Freefall)
		end
	end
	-- Getting into a boat ends a swim too, and there Space must not mean "jump out".
	SeatController.Sync()
end

local function start(character: Model, humanoid: Humanoid, root: BasePart, lift: boolean)
	local attachment = root:FindFirstChild("RootAttachment")
		or root:FindFirstChild("RootRigAttachment")
	if not attachment or not attachment:IsA("Attachment") then
		return
	end
	local force = Instance.new("VectorForce")
	force.Name = "Buoyancy"
	force.ApplyAtCenterOfMass = true
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.Attachment0 = attachment
	force.Parent = root
	local was = {}
	for _, state in ENDS_IT do
		was[state] = humanoid:GetStateEnabled(state)
		humanoid:SetStateEnabled(state, false)
	end
	humanoid:ChangeState(State.Swimming)
	swim = {
		character = character,
		humanoid = humanoid,
		root = root,
		force = force,
		was = was,
		liftUntil = if lift then os.clock() + SwimRules.LiftSeconds else 0,
	}
	JetpackController.SetInWater(true)
end

-- How far down the ground is from the soles of their feet, if it is near.
local function gapUnder(now: Swim): number?
	ground.FilterDescendantsInstances = { now.character }
	local feet = now.humanoid.HipHeight + now.root.Size.Y / 2
	local hit = workspace:Raycast(
		now.root.Position,
		Vector3.new(0, -(feet + SwimRules.StandGap + 2), 0),
		ground
	)
	return if hit then hit.Distance - feet else nil
end

-- How much further up they may go: to the glass of the dome they are in, or as far from
-- the bottom as the sea is made for.
local function roomOver(position: Vector3): number
	for _, city in WorldPlan.CitiesOf(WorldPlan.Deep.id) do
		local dome = WorldPlan.DomeOf(city)
		if FloodRules.IsInside(dome, position + Vector3.new(0, 4, 0)) then
			local flat = ((position - dome.center) * Vector3.new(1, 0, 1)).Magnitude
			local glass = dome.height * math.sqrt(math.max(0, 1 - (flat / dome.radius) ^ 2))
			return dome.center.Y + glass - SwimRules.GlassMargin - position.Y
		end
	end
	ground.FilterDescendantsInstances = if player.Character then { player.Character } else {}
	local bottom = workspace:Raycast(position, Vector3.new(0, -600, 0), ground)
	return if bottom then SwimRules.HighestOverBottom - bottom.Distance else 0
end

local function canSwim(character: Model): boolean
	return player:GetAttribute("RoundActive") == true
		and PlayerRole.IsHuman(player)
		and ControlMode.Get() == "OnFoot"
		and character:GetAttribute(LaunchRules.TumbleAttribute) == nil
		and character:GetAttribute(LaunchRules.FlungAttribute) == nil
		and character:GetAttribute(GrabRules.Attribute.HeldBy) == nil
end

local function step(dt: number)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or humanoid.Sit
		or humanoid.SeatPart
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
		or WorldPlan.RegionAt(root.Position.X) ~= WorldPlan.Deep
		or not canSwim(character)
	then
		wasWet = false
		stop()
		return
	end
	if swim and swim.character ~= character then
		stop()
	end
	-- Up to the neck before it counts, and the feet out before it is over.
	local at = root.Position + Vector3.new(0, if swim then -2 else 2, 0)
	local isWet = not DeepWater.IsDry(at)
	local cityId = DeepWater.DomeAt(root.Position, 0)
	local rises = isWet and not wasWet and cityId ~= nil and airborne == 0
	wasWet = isWet
	if not isWet then
		stop()
		return
	end
	local up = JetpackController.IsHeld()
	if not swim then
		local stands = humanoid.FloorMaterial ~= Enum.Material.Air
		airborne = if stands then 0 else airborne + dt
		if rises or airborne > SwimRules.AfterSeconds then
			start(character, humanoid, root, rises)
			if rises then
				root.AssemblyLinearVelocity = Vector3.new(
					root.AssemblyLinearVelocity.X,
					SwimRules.LiftSpeed,
					root.AssemblyLinearVelocity.Z
				)
			end
		end
	end
	local now = swim
	if not now then
		return
	end
	local isLifted = os.clock() < now.liftUntil
	local gap = gapUnder(now)
	local velocity = root.AssemblyLinearVelocity
	if gap and gap < SwimRules.StandGap and not up and not isLifted and velocity.Y < 2 then
		stop()
		humanoid:ChangeState(State.Running)
		return
	end
	if humanoid:GetState() ~= State.Swimming then
		humanoid:ChangeState(State.Swimming)
	end
	now.force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else root.CFrame.LookVector
	local wanted =
		SwimRules.Wanted(humanoid.MoveDirection, look, up or isLifted, SprintController.IsRunning())
	root.AssemblyLinearVelocity = SwimRules.Step(velocity, wanted, roomOver(root.Position), dt)
end

function SwimController.Start()
	RunService.PreSimulation:Connect(step)
	player.CharacterRemoving:Connect(stop)
end

return SwimController
