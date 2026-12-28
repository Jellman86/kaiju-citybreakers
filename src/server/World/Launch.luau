--!strict

-- Hurts a commander and, if the blow was big enough, sends them flying. The server
-- alone decides who is thrown and how hard. A knocked-out body belongs to it, so it
-- throws that one itself. A living one is moved by its owner's device, which is told
-- how; a device that ignores it gains nothing but staying where the kaiju is. In the air
-- both can steer, and a few who are knocked out may still save themselves (Flights).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local FlightRules = require(ReplicatedStorage.Shared.FlightRules)
local Flights = require(script.Parent.Flights)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local Launch = {}

local LOOK_SECONDS = 0.1
local SEAT_SECONDS = 0.5
-- How long a knocked-out body lies still before it is cleared away.
local LIE_SECONDS = 1.1
-- A gun or vehicle wrecked with the kaiju further off than this was not its doing.
local EJECT_RANGE = 320
-- Joins the body to the root, so the two stay together while the limbs hang loose.
local ROOT_JOINT = "Root"
-- On a joint that has hung loose: how strong it is otherwise. Kept on the joint and not in a
-- table, so it can neither be lost during a flight nor outlive the body.
local TORQUE_ATTRIBUTE = "FullTorque"

-- Counts up with every throw, so an older one never ends a newer one.
local throws = setmetatable({} :: { [Model]: number }, { __mode = "k" }) :: any
-- Whoever is about to be thrown clear of a crash of their own doing, and how fast.
local crashes = {} :: { [Model]: { velocity: Vector3, seconds: number } }
local CRASH_SECONDS = 0.5

local function setLimp(character: Model, limp: boolean)
	for _, joint in character:GetDescendants() do
		if joint:IsA("AnimationConstraint") and joint.Name ~= ROOT_JOINT then
			local full = joint:GetAttribute(TORQUE_ATTRIBUTE)
			if limp then
				if full == nil then
					joint:SetAttribute(TORQUE_ATTRIBUTE, joint.MaxTorque)
				end
				joint.MaxTorque = 0
			elseif type(full) == "number" then
				joint.MaxTorque = full
			end
			joint.IsKinematic = not limp
		end
	end
end

-- Who moves this body from now on: a player's device, or the server.
local function handTo(character: Model, owner: Player?)
	for _, part in BodyThrow.Parts(character) do
		if part.AssemblyRootPart == part and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(owner)
		end
	end
end

-- `cleared` is for somebody thrown clear of a crash: they are in the air for longer, and it
-- counts as a flight.
local function tumble(
	character: Model,
	humanoid: Humanoid,
	velocity: Vector3,
	cleared: { from: Vector3, seconds: number }?
)
	-- A crash has worked out its own already (RamRules).
	local longest = if cleared
		then cleared.seconds
		else LaunchRules.Longest(LaunchRules.LongestTumble, workspace.Gravity)
	local turn = (throws[character] or 0) + 1
	throws[character] = turn
	setLimp(character, true)
	-- Before the throw itself, which is what every device waits for.
	character:SetAttribute(LaunchRules.ClearedAttribute, if cleared then cleared.from else nil)
	character:SetAttribute(LaunchRules.TumbleAttribute, velocity)
	task.spawn(function()
		local startedAt = os.clock()
		while character.Parent and humanoid.Health > 0 do
			task.wait(LOOK_SECONDS)
			local middle = BodyThrow.Middle(character)
			local elapsed = os.clock() - startedAt
			if
				not middle
				or elapsed > longest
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
			character:SetAttribute(LaunchRules.ClearedAttribute, nil)
		end
	end)
end

-- Turned a little one way or the other if that is a longer flight, so that a throw
-- ends down the street more often than against the nearest wall. `gravity` is what pulls at
-- them on the way.
local function towardsRoom(
	character: Model,
	at: Vector3,
	velocity: Vector3,
	gravity: number
): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local kaiju = KaijuLocator.Character()
	params.FilterDescendantsInstances = if kaiju then { character, kaiju } else { character }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local top, reach = LaunchRules.Arc(velocity, gravity)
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

-- `breaks` is for somebody with a chance to save themselves: what their humanoid was set to
-- do when it dies, before the blow.
local function fling(
	character: Model,
	humanoid: Humanoid,
	from: Vector3,
	velocity: Vector3,
	breaks: boolean?
)
	local turn = (throws[character] or 0) + 1
	throws[character] = turn
	-- An older flight ends here, and any chance it had with it.
	Flights.Drop(character)
	character:SetAttribute(LaunchRules.TumbleAttribute, nil)
	character:SetAttribute(LaunchRules.ClearedAttribute, nil)
	-- Before the flight itself, which is what every device waits for.
	character:SetAttribute(FlightRules.Attribute.Chance, if breaks ~= nil then true else nil)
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
		if throws[character] ~= turn then
			return
		elseif middle then
			Flights.Begin(character, humanoid, middle, breaks)
		end
		BodyThrow.Send(character, velocity)
		local startedAt = os.clock()
		local longest = LaunchRules.Longest(LaunchRules.LongestFlight, workspace.Gravity)
		local stillFor = 0
		while character.Parent and os.clock() - startedAt < longest do
			local waited = task.wait(LOOK_SECONDS)
			-- Thrown again, or holding on to something.
			if throws[character] ~= turn then
				return
			end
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
		if throws[character] ~= turn then
			return
		end
		Flights.GiveUp(character)
		if character.Parent then
			character:SetAttribute(LaunchRules.GoneAttribute, true)
		end
	end)
end

-- As good as knocked out. They hang on to a sliver of health while they are in the air, and
-- lose that as well unless they get hold of the kaiju's back.
local function dangle(
	character: Model,
	humanoid: Humanoid,
	from: Vector3,
	velocity: Vector3,
	breaks: boolean
)
	humanoid.Health = math.min(humanoid.Health, FlightRules.SpareHealth)
	-- The server has the body from here on, and its humanoid must not try to stand. It takes
	-- all of it, before the limbs come loose.
	handTo(character, nil)
	humanoid.PlatformStand = true
	setLimp(character, true)
	fling(character, humanoid, from, velocity, breaks)
end

-- Ends a flight with them upright again. If they were as good as knocked out, they are not
-- any more. Says whether they were.
local function straighten(character: Model): boolean
	throws[character] = (throws[character] or 0) + 1
	local chance = Flights.Drop(character)
	setLimp(character, false)
	character:SetAttribute(LaunchRules.TumbleAttribute, nil)
	character:SetAttribute(LaunchRules.ClearedAttribute, nil)
	character:SetAttribute(LaunchRules.FlungAttribute, nil)
	character:SetAttribute(FlightRules.Attribute.Chance, nil)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and chance then
		humanoid.PlatformStand = false
		humanoid.BreakJointsOnDeath = chance.breaks
		humanoid.Health = math.max(humanoid.Health, humanoid.MaxHealth * FlightRules.SavedShare)
	end
	return chance ~= nil
end

-- Somebody in the air has got hold of something. See to it first that they really can: this
-- tells everybody that they are saved.
function Launch.Steady(character: Model)
	if straighten(character) then
		character:SetAttribute(FlightRules.Attribute.Saved, workspace:GetServerTimeNow())
	end
end

-- Their own device moves them again.
function Launch.HandBack(character: Model)
	local player = Players:GetPlayerFromCharacter(character)
	if player and player.Parent == Players then
		handTo(character, player)
	end
end

-- Takes somebody who might still have saved themselves out of the air, because the fight is
-- over for them: they are leaving, their city has fallen or the round is decided. It is no
-- knock-out, and nobody has been saved either. Leaves everybody else alone.
function Launch.Cancel(character: Model)
	if Flights.HasChance(character) then
		straighten(character)
		Launch.HandBack(character)
	end
end

function Launch.CancelAll()
	for _, player in Players:GetPlayers() do
		if player.Character then
			Launch.Cancel(player.Character)
		end
	end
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
	elseif Flights.HasChance(character) then
		-- Knocked out already, but for the chance. A second blow, or the sea, would end it
		-- early and be a second flight.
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
	local plan = if free and damage >= before
		then Flights.Plan(character, humanoid, kind, at)
		else nil
	if plan then
		dangle(character, humanoid, at, plan.velocity, breaks)
		return true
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
			-- The server moves this body, and the machines under a city on the moon only pull
			-- at the ones that devices move (MoonController).
			fling(character, humanoid, at, towardsRoom(character, at, velocity, workspace.Gravity))
		else
			tumble(character, humanoid, velocity)
		end
	end
	return true
end

-- They have just crashed what they are driving on purpose (RamService), and leave it at this
-- speed, limp for no longer than this. Say so right before it is wrecked.
function Launch.Crash(character: Model, velocity: Vector3, seconds: number)
	local crash = { velocity = velocity, seconds = seconds }
	crashes[character] = crash
	task.delay(CRASH_SECONDS, function()
		if crashes[character] == crash then
			crashes[character] = nil
		end
	end)
end

-- Throws somebody clear of a gun or vehicle the kaiju has just wrecked. True if they are off
-- across the city and need no parachute.
function Launch.Eject(character: Model, root: BasePart): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local kaiju = KaijuLocator.Character()
	local crash = crashes[character]
	crashes[character] = nil
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if crash then
		local at = root.Position
		tumble(
			character,
			humanoid,
			towardsRoom(character, at, crash.velocity, MoonRules.GravityAt(at)),
			{ from = at, seconds = crash.seconds }
		)
		return true
	end
	local from = if kaiju then kaiju:GetPivot().Position else nil
	if not kaiju or not from or (from - root.Position).Magnitude > EJECT_RANGE then
		return false
	end
	local velocity =
		LaunchRules.Velocity("Eject", from, root.Position, kaiju:GetPivot().LookVector, false)
	if velocity then
		tumble(character, humanoid, velocity)
	end
	return false
end

return table.freeze(Launch)
