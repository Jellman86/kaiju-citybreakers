--!strict

-- Hurts a commander and, if the blow was big enough, sends them flying. The server
-- alone decides who is thrown and how hard. A knocked-out body belongs to it, so it
-- throws that one itself. A living one is moved by its owner's device, which is told
-- how; a device that ignores it gains nothing but staying where the kaiju is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local Launch = {}

local LOOK_SECONDS = 0.1
local SEAT_SECONDS = 0.5
-- How long a knocked-out body lies still before it is cleared away.
local LIE_SECONDS = 1.1
local LONGEST_FLIGHT_SECONDS = 6
-- A gun or vehicle wrecked with the kaiju further off than this was not its doing.
local EJECT_RANGE = 320
-- Joins the body to the root, so the two stay together while the limbs hang loose.
local ROOT_JOINT = "Root"

-- Counts up with every throw, so an older one never ends a newer one.
local throws = setmetatable({} :: { [Model]: number }, { __mode = "k" }) :: any
local torques = setmetatable({} :: { [Instance]: number }, { __mode = "k" }) :: any

local function setLimp(character: Model, limp: boolean)
	for _, joint in character:GetDescendants() do
		if joint:IsA("AnimationConstraint") and joint.Name ~= ROOT_JOINT then
			if limp then
				torques[joint] = torques[joint] or joint.MaxTorque
				joint.MaxTorque = 0
			elseif torques[joint] then
				joint.MaxTorque = torques[joint]
			end
			joint.IsKinematic = not limp
		end
	end
end

local function tumble(character: Model, humanoid: Humanoid, velocity: Vector3)
	local turn = (throws[character] or 0) + 1
	throws[character] = turn
	setLimp(character, true)
	character:SetAttribute(LaunchRules.TumbleAttribute, velocity)
	task.spawn(function()
		local startedAt = os.clock()
		while character.Parent and humanoid.Health > 0 do
			task.wait(LOOK_SECONDS)
			local middle = BodyThrow.Middle(character)
			local elapsed = os.clock() - startedAt
			if
				not middle
				or elapsed > LaunchRules.LongestTumble
				or (
					elapsed > LaunchRules.ShortestTumble
					and middle.AssemblyLinearVelocity.Magnitude < LaunchRules.RestingSpeed
				)
			then
				break
			end
		end
		if throws[character] == turn and character.Parent and humanoid.Health > 0 then
			setLimp(character, false)
			character:SetAttribute(LaunchRules.TumbleAttribute, nil)
		end
	end)
end

-- Turned a little one way or the other if that is a longer flight, so that a throw
-- ends down the street more often than against the nearest wall.
local function towardsRoom(character: Model, at: Vector3, velocity: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local kaiju = KaijuLocator.Character()
	params.FilterDescendantsInstances = if kaiju then { character, kaiju } else { character }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local top, reach = LaunchRules.Arc(velocity, workspace.Gravity)
	local best, furthest = velocity, -1
	for _, degrees in LaunchRules.Turns do
		local turned = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(velocity)
		local way = Vector3.new(turned.X, 0, turned.Z)
		way = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
		local rise = way * reach / 2 + Vector3.new(0, top, 0)
		local start = at + Vector3.new(0, 2, 0)
		local wall = workspace:Raycast(start, rise, params)
		local flown = 0
		if wall then
			flown = wall.Distance / rise.Magnitude * 0.5
		else
			local fall = way * reach / 2 - Vector3.new(0, top, 0)
			local floor = workspace:Raycast(start + rise, fall, params)
			flown = 0.5 + (if floor then floor.Distance / fall.Magnitude * 0.5 else 0.5)
		end
		if flown > furthest + LaunchRules.WorthTurning then
			best, furthest = turned, flown
		end
	end
	return best
end

local function fling(character: Model, humanoid: Humanoid, from: Vector3, velocity: Vector3)
	throws[character] = (throws[character] or 0) + 1
	character:SetAttribute(LaunchRules.TumbleAttribute, nil)
	character:SetAttribute(LaunchRules.FlungAttribute, from)
	humanoid.Sit = false
	task.spawn(function()
		-- The seat takes a moment to let go, and would hold on to the throw.
		local letGoBy = os.clock() + SEAT_SECONDS
		while humanoid.SeatPart and os.clock() < letGoBy do
			task.wait()
		end
		local middle = BodyThrow.Middle(character)
		if middle and middle:CanSetNetworkOwnership() then
			middle:SetNetworkOwner(nil)
		end
		BodyThrow.Send(character, velocity)
		local startedAt = os.clock()
		local stillFor = 0
		while character.Parent and os.clock() - startedAt < LONGEST_FLIGHT_SECONDS do
			local waited = task.wait(LOOK_SECONDS)
			local body = BodyThrow.Middle(character)
			if not body then
				break
			end
			stillFor = if body.AssemblyLinearVelocity.Magnitude < LaunchRules.RestingSpeed
				then stillFor + waited
				else 0
			if stillFor >= LIE_SECONDS then
				break
			end
		end
		if character.Parent then
			character:SetAttribute(LaunchRules.GoneAttribute, true)
		end
	end)
end

-- One blow from the kaiju to a commander. Says whether it did anything.
function Launch.Strike(
	character: Model,
	humanoid: Humanoid,
	damage: number,
	from: Vector3,
	kind: string,
	ahead: Vector3?,
	isNobodys: boolean?
): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	local at = root.Position
	local free = not root.Anchored
	local before = humanoid.Health
	local breaks = humanoid.BreakJointsOnDeath
	if free then
		-- In one piece, or there would be nothing to throw.
		humanoid.BreakJointsOnDeath = false
	end
	if not isNobodys then
		character:SetAttribute(RampageRules.StruckAttribute, workspace:GetServerTimeNow())
	end
	humanoid:TakeDamage(damage)
	local knockedOut = humanoid.Health <= 0
	if not knockedOut then
		humanoid.BreakJointsOnDeath = breaks
	end
	-- A shield that took the damage takes the blow as well.
	if not free or humanoid.Health >= before then
		return humanoid.Health < before
	end
	-- Whoever lives stays in their seat; whoever does not is knocked out of it.
	if humanoid.SeatPart and not knockedOut then
		return true
	end
	local velocity = LaunchRules.Velocity(kind, from, at, ahead or Vector3.zero, knockedOut)
	if velocity then
		if knockedOut then
			velocity *= RoundTwist.FlingTimes()
			fling(character, humanoid, at, towardsRoom(character, at, velocity))
		else
			tumble(character, humanoid, velocity)
		end
	end
	return true
end

-- Throws somebody clear of a gun or vehicle the kaiju has just wrecked.
function Launch.Eject(character: Model, root: BasePart)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local kaiju = KaijuLocator.Character()
	if not humanoid or humanoid.Health <= 0 or not kaiju then
		return
	end
	local from = kaiju:GetPivot().Position
	if (from - root.Position).Magnitude > EJECT_RANGE then
		return
	end
	local velocity =
		LaunchRules.Velocity("Eject", from, root.Position, kaiju:GetPivot().LookVector, false)
	if velocity then
		tumble(character, humanoid, velocity)
	end
end

return table.freeze(Launch)
