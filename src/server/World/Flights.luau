--!strict

-- Bodies in the air that the server has hold of: it leans on them the way their player
-- steers, and for a few it holds off the knock-out for as long as they can still reach the
-- kaiju's back (FlightRules). A humanoid that has died never gets up again, so whoever has a
-- chance is kept at a sliver of health and only dies once it has gone. Nothing runs while
-- nobody is flying.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local FlightRules = require(ReplicatedStorage.Shared.FlightRules)

export type Chance = {
	-- What the humanoid was set to do when it dies, before the blow.
	breaks: boolean,
	nearAt: number,
	pressedAt: number,
	-- Nothing else hurts them for as long as it lasts.
	shield: ForceField,
}
type Flight = {
	humanoid: Humanoid,
	middle: BasePart,
	parts: { BasePart },
	startedAt: number,
	velocity: Vector3,
	way: Vector3,
	-- Until it hits something for the first time.
	steers: boolean,
	chance: Chance?,
}
-- What has to be asked of whoever knows about the kaiju's back (ClimbService).
export type Climb = {
	back: () -> (Model?, BasePart?),
	mayHold: (player: Player) -> boolean,
	-- They have got to it. False if there is no holding on after all.
	catch: (character: Model) -> boolean,
}

local ATTRIBUTE = FlightRules.Attribute
-- The first push goes on for a few steps, and is not a knock.
local PUSHED_SECONDS = 0.25
local LONGEST_STEP = 1 / 15
-- A flight is looked at in so many pieces for a wall in the way.
local PIECES = 5

local Flights = {}

local climb: Climb? = nil
local flights = {} :: { [Model]: Flight }
local stepping: RBXScriptConnection? = nil

function Flights.SetClimb(links: Climb)
	climb = links
end

local function isClear(plan: FlightRules.Plan, at: Vector3, params: RaycastParams): boolean
	local from = at + Vector3.new(0, 2, 0)
	for piece = 1, PIECES do
		local to = FlightRules.At(plan, at, plan.seconds * piece / PIECES, workspace.Gravity)
		if workspace:Raycast(from, to - from, params) then
			return false
		end
		from = to
	end
	return true
end

-- How a blow that knocks this commander out has to throw them for them to have a chance,
-- or nil if they have none.
function Flights.Plan(
	character: Model,
	humanoid: Humanoid,
	kind: string,
	at: Vector3
): FlightRules.Plan?
	local links = climb
	local player = Players:GetPlayerFromCharacter(character)
	if not links or not player then
		return nil
	end
	local kaiju, spot = links.back()
	if
		not kaiju
		or not spot
		or not FlightRules.MayHave({
			kind = kind,
			isFree = humanoid.SeatPart == nil
				and character:FindFirstChildOfClass("ForceField") == nil,
			hasUsed = character:GetAttribute(ATTRIBUTE.Used) == true,
			mayHold = links.mayHold(player),
		})
	then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, kaiju }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	-- Round the side they are on, if there is nothing in the way there.
	local middle = kaiju:GetPivot()
	local best: FlightRules.Plan?, widest = nil, -1
	for _, side in { 1, -1 } do
		local plan = FlightRules.Plan(
			at,
			spot.Position,
			spot.AssemblyLinearVelocity,
			side,
			workspace.Gravity
		)
		if plan then
			local offset = (plan.goal - at) / 2 + at - middle.Position
			local room = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if room > widest and isClear(plan, at, params) then
				best, widest = plan, room
			end
		end
	end
	if best then
		character:SetAttribute(ATTRIBUTE.Used, true)
	end
	return best
end

-- Past it, or into a wall. They are knocked out from here on, wherever they are.
local function lose(character: Model, flight: Flight)
	if flight.chance then
		flight.chance.shield:Destroy()
	end
	flight.chance = nil
	character:SetAttribute(ATTRIBUTE.Chance, nil)
	if flight.humanoid.Health > 0 then
		flight.humanoid.BreakJointsOnDeath = false
		flight.humanoid.Health = 0
	end
end

-- Says where the back is, for as long as there is a chance of it.
local function stepChance(character: Model, flight: Flight, chance: Chance, now: number): BasePart?
	local links = climb
	local _, spot
	if links then
		_, spot = links.back()
	end
	if not links or not spot or flight.humanoid.Health <= 0 then
		lose(character, flight)
		return nil
	end
	local position = flight.middle.Position
	if FlightRules.IsWithin(position, flight.velocity, spot.Position) then
		chance.nearAt = now
	end
	if
		FlightRules.Catches(now - chance.nearAt, now - chance.pressedAt) and links.catch(character)
	then
		return nil
	end
	if
		FlightRules.IsOver({
			elapsed = now - flight.startedAt,
			sinceNear = now - chance.nearAt,
			struck = not flight.steers,
			position = position,
			velocity = flight.velocity,
			back = spot.Position,
		})
	then
		lose(character, flight)
		return nil
	end
	return spot
end

local function step(dt: number)
	local seconds = math.min(dt, LONGEST_STEP)
	local now = os.clock()
	local gravity = workspace.Gravity
	-- Dying and grabbing hold both tell others, who may throw somebody else.
	for character, flight in table.clone(flights) do
		if not flight.middle:IsDescendantOf(workspace) then
			Flights.Drop(character)
			continue
		end
		local velocity = flight.middle.AssemblyLinearVelocity
		if
			now - flight.startedAt > PUSHED_SECONDS
			and FlightRules.Struck(flight.velocity, velocity, dt, gravity)
		then
			flight.steers = false
		end
		flight.velocity = velocity
		local chance = flight.chance
		local spot = if chance then stepChance(character, flight, chance, now) else nil
		if flights[character] ~= flight then
			continue
		elseif not flight.steers then
			if not flight.chance then
				Flights.Drop(character)
			end
			continue
		end
		local push = FlightRules.Push(
			flight.way,
			flight.middle.Position,
			velocity,
			gravity,
			flight.chance ~= nil,
			if spot then spot.Position else nil
		)
		if flight.chance then
			push += Vector3.new(0, gravity - FlightRules.Weight(gravity), 0)
		end
		if push.Magnitude > 0.01 then
			BodyThrow.Lean(flight.parts, push, seconds)
		end
	end
end

local function shielded(character: Model): ForceField
	local shield = Instance.new("ForceField")
	shield.Name = "FlightShield"
	shield.Visible = false
	shield.Parent = character
	return shield
end

-- `breaks` is for whoever has a chance: what their humanoid did when it died before.
function Flights.Begin(character: Model, humanoid: Humanoid, middle: BasePart, breaks: boolean?)
	flights[character] = {
		humanoid = humanoid,
		middle = middle,
		parts = BodyThrow.Parts(character),
		startedAt = os.clock(),
		velocity = middle.AssemblyLinearVelocity,
		way = Vector3.zero,
		steers = true,
		chance = if breaks ~= nil
			then {
				breaks = breaks,
				nearAt = -math.huge,
				pressedAt = -math.huge,
				shield = shielded(character),
			}
			else nil,
	}
	if not stepping then
		stepping = RunService.PreSimulation:Connect(step)
	end
end

-- Lets go of it. Says what chance it still had.
function Flights.Drop(character: Model): Chance?
	local flight = flights[character]
	flights[character] = nil
	if next(flights) == nil and stepping then
		stepping:Disconnect()
		stepping = nil
	end
	local chance = if flight then flight.chance else nil
	if chance then
		chance.shield:Destroy()
	end
	return chance
end

-- Whether they are in the air and may still save themselves.
function Flights.HasChance(character: Model): boolean
	local flight = flights[character]
	return flight ~= nil and flight.chance ~= nil
end

-- The flight is over, whatever became of it.
function Flights.GiveUp(character: Model)
	local flight = flights[character]
	if flight then
		if flight.chance then
			lose(character, flight)
		end
		Flights.Drop(character)
	end
end

-- `way` is clean already (FlightRules.Clean).
function Flights.Steer(character: Model, way: Vector3)
	local flight = flights[character]
	if flight then
		flight.way = way
	end
end

-- They want to grab hold. False if they have no such chance.
function Flights.Press(character: Model): boolean
	local flight = flights[character]
	local chance = if flight then flight.chance else nil
	if chance then
		chance.pressedAt = os.clock()
	end
	return chance ~= nil
end

return table.freeze(Flights)
