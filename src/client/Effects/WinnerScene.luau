--!strict

-- Whoever won stands behind the results: the kaiju in what is left of the city, or the
-- commanders in front of the kaiju they brought down. One that lost to cities nobody commands
-- lies there by itself. By then the server has cleared the round
-- and sent everybody back to the lobby, so these are this device's own copies of the bodies,
-- made in the last moment of the finale. HudController runs it. It goes when the results do.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuPoser = require(script.Parent.KaijuPoser)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local RoarVisual = require(script.Parent.RoarVisual)
local TauntVisual = require(script.Parent.TauntVisual)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer

local WinnerScene = {}
WinnerScene.__index = WinnerScene

-- Seconds of only the winner before the card comes down over the top half.
WinnerScene.Beat = 2.4

local FIELD_OF_VIEW = 50
-- How much there is to see from top to bottom at one stud away.
local SPAN = 2 * math.tan(math.rad(FIELD_OF_VIEW / 2))
-- The feet are this far below the middle of the picture, as a share of its height. Somebody
-- lying down reaches out towards the camera.
local FOOT, FALLEN_FOOT = 0.45, 0.36
-- What of the height of the picture they take: on their own, and under the card.
local KAIJU_NEAR, KAIJU_FAR = 0.82, 0.5
local PEOPLE_NEAR, PEOPLE_FAR = 0.62, 0.42
-- And how far off all of one that is lying down is seen, as a share of its length.
local FALLEN_NEAR, FALLEN_FAR, FALLEN_SHARE = 0.66, 0.8, 0.42
-- Where the card is so tall that this would be hidden, they are drawn smaller, to a limit: half
-- of it by going further off, which on its own would lead out of a dome, and half by a wider
-- picture.
local LEAST, CARD_GAP = 0.27, 0.03
local PERSON = 6
local APART = 4.6
-- From the middle of a kaiju that lies there to the people in front of it, as a share of its
-- length: far enough to see what it is. Nearer only where there is something in the way.
local BEFORE_KAIJU = table.freeze({ 0.5, 0.36, 0.26 })
-- How far round from its face they stand, so that all of it is behind them.
local BESIDE = 1
-- From a core that is still standing.
local BEFORE_CORE = table.freeze({ 110, 85 })
local IN_PLACE = table.freeze({ 0 })
-- Cars are only drawn, so nothing that looks for a way can find them, and some still drive.
-- None of them comes this near to the people or to the camera.
local CAR_REACH, SWEEP_SECONDS = 15, 0.25
-- How far to each side it has to be clear, as a share of how far off the camera is.
local EDGE = 0.75
-- What stops a look this close to what is looked for is part of it.
local TOUCHING = 45
local ROAR_EVERY = 7
local WAYS = 16
local DOWN = Vector3.new(0, -160, 0)
-- A place that costs this much has a wall across it, or stands under water.
local WORST_SPOT = 9
-- How bright the lamp on people is, where 0.9 is not enough.
local LAMPS: { [string]: number } = table.freeze({ moon = 1.3, deep = 1.4 })
-- What is left of it where the sun does the work, and how much of the sun that takes.
local IN_THE_SUN = 0.25
local SUN_IN_FACE = 0.1
local OWN_POSE = "Flex"
local POSES = table.freeze({ "Wave", "Dance", "Flex" })

type Body = { model: Model, root: BasePart }
type Cast = {
	kaiju: Body?,
	people: { Body },
	-- From the feet of whoever it is about to the camera, along the ground.
	feet: Vector3,
	way: Vector3,
	height: number,
	near: number,
	far: number,
	-- What of the picture's height they take from there.
	share: number,
	foot: number,
	roars: boolean,
}

-- `takeCar` takes the nearest car within reach of a place off the street, and says if it did.
function WinnerScene.new(takeCar: (at: Vector3, reach: number) -> boolean)
	return setmetatable({
		_takeCar = takeCar,
		_sweptAt = 0,
		_cast = nil :: Cast?,
		-- What the copy was made of, and it has to be gone before the copy can stand there.
		_original = nil :: Model?,
		_startedAt = nil :: number?,
		_roarAt = 0,
		_hasRoared = false,
		_poser = nil :: any,
		_lamp = nil :: BasePart?,
	}, WinnerScene)
end

local function flat(way: Vector3): Vector3?
	local level = Vector3.new(way.X, 0, way.Z)
	return if level.Magnitude > 0.01 then level.Unit else nil
end

local function rootOf(model: Model?): BasePart?
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- A body to look at and nothing else: nobody's character, and nothing that anything in the game
-- could take for the one it was made of.
local function copy(of: Model): Body?
	local wasArchivable = of.Archivable
	of.Archivable = true
	local model = of:Clone()
	of.Archivable = wasArchivable
	local root = rootOf(model)
	if not model or not root then
		return nil
	end
	model.Name = "Winner"
	for _, tag in model:GetTags() do
		model:RemoveTag(tag)
	end
	for _, thing in model:GetDescendants() do
		for _, tag in thing:GetTags() do
			thing:RemoveTag(tag)
		end
		if thing:IsA("BasePart") then
			thing.CanCollide, thing.CanTouch, thing.CanQuery = false, false, false
			thing.LocalTransparencyModifier = 0
		elseif
			thing:IsA("LuaSourceContainer")
			or thing:IsA("Highlight")
			or thing:IsA("BillboardGui")
			or thing:IsA("Sound")
			or thing:IsA("Animator")
			or thing:IsA("ForceField")
		then
			thing:Destroy()
		elseif thing:IsA("JointInstance") or thing:IsA("WeldConstraint") then
			-- Whatever they were sitting in or holding on to stays behind.
			local one, other = thing.Part0, thing.Part1
			if
				(one and not one:IsDescendantOf(model))
				or (other and not other:IsDescendantOf(model))
			then
				thing:Destroy()
			end
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
	end
	root.Anchored = true
	return { model = model, root = root }
end

local function sight(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local bodies = {} :: { Instance }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(bodies, other.Character)
		end
	end
	local ai = KaijuLocator.Ai()
	if ai then
		table.insert(bodies, ai)
	end
	params.FilterDescendantsInstances = bodies
	return params
end

-- The way round `from` with the best view of somebody standing one of `outs` from it: as near to
-- `wanted` as it can be with level ground, above water, nothing in between, and all of `behind`
-- to be seen behind them. Returns their feet as well.
local function findSpot(
	from: Vector3,
	wanted: Vector3,
	outs: { number },
	reach: number,
	height: number,
	behind: { Vector3 }?
): (Vector3?, Vector3)
	local params = sight()
	local best, bestCost, bestWay = nil :: Vector3?, math.huge, wanted
	local function blocked(start: Vector3, finish: Vector3): number
		local hit = Workspace:Raycast(start, finish - start, params)
		return if hit then 1 - hit.Distance / (finish - start).Magnitude else 0
	end
	local function isSeen(start: Vector3, thing: Vector3): boolean
		local hit = Workspace:Raycast(start, thing - start, params)
		return hit == nil or (hit.Position - thing).Magnitude < TOUCHING
	end
	for index = 0, WAYS - 1 do
		local turn = (if index % 2 == 0 then 1 else -1) * math.ceil(index / 2) * math.pi * 2 / WAYS
		local way = CFrame.Angles(0, turn, 0):VectorToWorldSpace(wanted)
		for place, out in outs do
			local above = from + way * out + Vector3.new(0, 60, 0)
			local ground = Workspace:Raycast(above, DOWN, params)
			if not ground then
				continue
			end
			local feet = ground.Position
			local middle = feet + Vector3.new(0, height * 0.6, 0)
			local eye = feet + way * reach + Vector3.new(0, height * 0.5, 0)
			local cost = math.abs(turn)
				+ (place - 1) * 0.4
				+ math.abs(feet.Y - from.Y) / math.max(20, height * 0.2)
				+ blocked(middle, eye) * 4
			-- Nothing at the edges of the picture either, wherever the camera drifts to.
			local side = way:Cross(Vector3.yAxis) * reach
			for _, edge in { -EDGE, EDGE } do
				local drifted = eye + side * edge * 0.2
				if
					Workspace:Raycast(drifted, middle + side * edge - drifted, params)
					or Workspace:Raycast(middle, drifted - middle, params)
				then
					cost += 1.5
				end
			end
			for _, thing in behind or {} do
				if not isSeen(eye, thing) then
					cost += 2.5
				end
			end
			if not WorldPlan.IsDeep(feet.X) then
				params.IgnoreWater = false
				local surface = Workspace:Raycast(above, DOWN, params)
				params.IgnoreWater = true
				if surface and surface.Position.Y > feet.Y + 1 then
					cost += 8
				end
			end
			if cost < bestCost then
				best, bestCost, bestWay = feet, cost, way
			end
		end
	end
	-- Worse than this there is a wall in front of them, or nothing of it all to be seen.
	return if bestCost < WORST_SPOT then best else nil, bestWay
end

-- Whoever is waiting to come back is in pieces, or lies hidden where they were thrown to.
local function isStanding(one: Player): boolean
	local character = one.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return humanoid ~= nil and humanoid.Health > 0
end

local function commanders(snapshot: Types.RoundSnapshot): { Player }
	local found = {} :: { Player }
	for id in snapshot.assignedCities or {} do
		local one = Players:GetPlayerByUserId(tonumber(id) or 0)
		if one and one ~= player and tostring(snapshot.kaijuUserId) ~= id and isStanding(one) then
			table.insert(found, one)
		end
	end
	table.sort(found, function(a, b)
		return a.UserId < b.UserId
	end)
	local assigned = snapshot.assignedCities
	if
		assigned
		and assigned[tostring(player.UserId)]
		and snapshot.kaijuUserId ~= player.UserId
		and isStanding(player)
	then
		table.insert(found, 1, player)
	end
	return found
end

-- Side by side and facing the camera, with whoever is looking in the middle.
local function lineUp(team: { Player }, feet: Vector3, way: Vector3): { Body }
	local people = {} :: { Body }
	local side = way:Cross(Vector3.yAxis)
	-- Two or four of them are in the middle together.
	local shift = if #team % 2 == 0 then side * APART / 2 else Vector3.zero
	local params = sight()
	for _, one in team do
		local body = if one.Character then copy(one.Character) else nil
		if not body then
			continue
		end
		local place = #people
		local step = (if place % 2 == 0 then 1 else -1) * math.ceil(place / 2) * APART
		local humanoid = body.model:FindFirstChildOfClass("Humanoid")
		local up = (if humanoid then humanoid.HipHeight else 2) + body.root.Size.Y / 2
		local spot = feet + shift + side * step - way * (if place > 0 then 1.5 else 0)
		-- On a kerb or a slope each has ground of their own.
		local ground =
			Workspace:Raycast(spot + Vector3.new(0, 5, 0), Vector3.new(0, -10, 0), params)
		local at = (if ground then ground.Position else spot) + Vector3.new(0, up, 0)
		body.model:PivotTo(CFrame.lookAt(at, at + way) * CFrame.Angles(0, -0.12 * step / APART, 0))
		table.insert(people, body)
	end
	return people
end

-- Whether the sun is on their faces. There is no air on the moon to soften it, so a lamp on
-- top of it leaves a face with nothing on it.
local function isSunlit(cast: Cast): boolean
	local sun = Lighting:GetSunDirection()
	return sun.Y > 0
		and sun:Dot(cast.way) > SUN_IN_FACE
		and not Workspace:Raycast(cast.feet + Vector3.new(0, 5, 0), sun * 600)
end

-- So that nobody stands there as a shadow, whichever side the sun is on.
local function lamp(at: Vector3, isLit: boolean): BasePart
	local part = Instance.new("Part")
	part.Name = "WinnerLamp"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = at
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 240, 214)
	light.Range = 30
	light.Brightness = (LAMPS[MapRoster.InPlay().id] or 0.9) * (if isLit then IN_THE_SUN else 1)
	light.Parent = part
	part.Parent = Workspace
	return part
end

local function castKaiju(character: Model, root: BasePart, focus: Vector3): Cast?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local body = copy(character)
	if not humanoid or not body then
		return nil
	end
	local up = humanoid.HipHeight + root.Size.Y / 2
	local height = body.model:GetExtentsSize().Y
	local far = height / KAIJU_FAR / SPAN
	-- With the city behind it.
	local from = root.Position - Vector3.new(0, up, 0)
	local outward = root.Position - focus
	local wanted = (if outward.Magnitude > 20 then flat(outward) else nil)
		or flat(root.CFrame.LookVector)
		or Vector3.xAxis
	local feet, way = findSpot(from, wanted, IN_PLACE, far, height)
	if not feet then
		body.model:Destroy()
		return nil
	end
	local at = feet + Vector3.new(0, up, 0)
	body.model:PivotTo(CFrame.lookAt(at, at + way) * CFrame.Angles(0, 0.3, 0))
	return {
		kaiju = body,
		people = {},
		feet = feet,
		way = way,
		height = height,
		near = height / KAIJU_NEAR / SPAN,
		far = far,
		share = KAIJU_FAR,
		foot = FOOT,
		roars = true,
	}
end

-- From beside its face, as nobody is there to stand in front of it.
local function castFallen(down: Model, root: BasePart): Cast?
	local tall = down:GetExtentsSize().Magnitude
	local head = down:FindFirstChild("Head")
	local along = (
		if head and head:IsA("BasePart") then flat(head.Position - root.Position) else nil
	) or Vector3.xAxis
	local middle = if head and head:IsA("BasePart")
		then root.Position:Lerp(head.Position, 0.45)
		else root.Position
	local far = tall * FALLEN_FAR
	local wanted = CFrame.Angles(0, BESIDE, 0):VectorToWorldSpace(along)
	local feet, way = findSpot(middle, wanted, IN_PLACE, far, tall * 0.3)
	local body = if feet then copy(down) else nil
	return if feet and body
		then {
			kaiju = body,
			people = {},
			feet = feet,
			way = way,
			height = tall * 0.3,
			near = tall * FALLEN_NEAR,
			far = far,
			share = FALLEN_SHARE,
			foot = FALLEN_FOOT,
			roars = false,
		}
		else nil
end

local function castPeople(snapshot: Types.RoundSnapshot, down: Model?): Cast?
	local team = commanders(snapshot)
	-- The more of them there are, the further off they are seen from.
	local wider = math.max(0, #team - 1) * 2.4
	local far = PERSON / PEOPLE_FAR / SPAN + wider
	local head = if down then down:FindFirstChild("Head") else nil
	local root = rootOf(down)
	local from, wanted, outs, behind
	if down and root and head and head:IsA("BasePart") then
		local tall = down:GetExtentsSize().Magnitude
		local away = flat(head.Position - root.Position) or Vector3.xAxis
		wanted = CFrame.Angles(0, BESIDE, 0):VectorToWorldSpace(away)
		-- Its chest and its head beside them, and not only its legs.
		from = root.Position:Lerp(head.Position, 0.35)
		outs = {} :: { number }
		for place, share in BEFORE_KAIJU do
			outs[place] = tall * share
		end
		behind = { head.Position, from, from - away * tall * 0.2 }
	else
		local assigned = snapshot.assignedCities
		local own = if assigned then assigned[tostring(player.UserId)] else nil
		for _, core in snapshot.coreSnapshots or {} do
			if core.position and core.state ~= "Destroyed" and (not from or core.cityId == own) then
				from = core.position
			end
		end
		wanted, outs = Vector3.xAxis, BEFORE_CORE
		behind = if from then { from + Vector3.new(0, 25, 0) } else nil
	end
	if #team == 0 and down and root then
		return castFallen(down, root)
	elseif not from or #team == 0 then
		return nil
	end
	local feet, way = findSpot(from, wanted, outs, far, PERSON, behind)
	if not feet then
		return nil
	end
	local people = lineUp(team, feet, way)
	if #people == 0 then
		return nil
	end
	return {
		kaiju = if down then copy(down) else nil,
		people = people,
		feet = feet,
		way = way,
		height = PERSON,
		near = PERSON / PEOPLE_NEAR / SPAN + wider,
		far = far,
		share = PEOPLE_FAR,
		foot = FOOT,
		roars = false,
	}
end

-- While everybody is still where it ended. False if there is nobody to show.
function WinnerScene:Prepare(snapshot: Types.RoundSnapshot, focus: Vector3): boolean
	self:End()
	local character = KaijuLocator.Character()
	local root = rootOf(character)
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local isUp = humanoid ~= nil and humanoid.Health > 0
	if snapshot.winnerTeam == "Kaiju" then
		self._cast = if character and root and isUp then castKaiju(character, root, focus) else nil
	else
		self._cast = castPeople(snapshot, if isUp then nil else character)
	end
	self._original = if self._cast and self._cast.kaiju then character else nil
	return self._cast ~= nil
end

-- Whether the kaiju it was made from has gone.
function WinnerScene:IsClear(): boolean
	local original = self._original
	return original == nil or not original:IsDescendantOf(Workspace)
end

function WinnerScene:Start()
	local cast = self._cast
	if not cast or self._startedAt then
		return
	end
	self._startedAt = os.clock()
	self._original = nil
	if cast.kaiju then
		cast.kaiju.model.Parent = Workspace
		self._poser = KaijuPoser.new()
	end
	for _, body in cast.people do
		body.model.Parent = Workspace
	end
	if #cast.people > 0 then
		self._lamp = lamp(cast.feet + cast.way * 7 + Vector3.new(0, 7, 0), isSunlit(cast))
	end
	self._roarAt, self._hasRoared, self._sweptAt = 0.15, false, 0
end

function WinnerScene:IsOn(): boolean
	return self._startedAt ~= nil
end

function WinnerScene:Elapsed(): number
	return if self._startedAt then os.clock() - self._startedAt else 0
end

-- Along the line that they stand in, and on from there to the camera and past it.
function WinnerScene:_sweep(cast: Cast, eye: Vector3)
	local side = cast.way:Cross(Vector3.yAxis)
	local places = { cast.feet - side * APART * 2, cast.feet, cast.feet + side * APART * 2 }
	local toEye = (eye - cast.feet) * Vector3.new(1, 0, 1)
	for share = 0.5, 1.5, 0.5 do
		table.insert(places, cast.feet + toEye * share)
	end
	for _, place in places do
		-- There is an end to them, whatever it says.
		for _ = 1, 6 do
			if not self._takeCar(place, CAR_REACH) then
				break
			end
		end
	end
end

-- Every frame, after whatever else has moved the camera. `room` is what the card leaves free at
-- the bottom, as a share of the height of the screen.
function WinnerScene:Step(room: number)
	local cast, camera = self._cast, Workspace.CurrentCamera
	if not cast or not self._startedAt or not camera then
		return
	end
	local isCalm = player:GetAttribute("ReducedEffects") == true
	local elapsed = self:Elapsed()
	-- Close to, and then back until there is room for the card.
	local along = if isCalm then 1 else math.clamp((elapsed - 0.9) / WinnerScene.Beat, 0, 1)
	local eased = along * along * (3 - 2 * along)
	local less = math.sqrt(math.max(1, cast.share / math.max(LEAST, room - CARD_GAP)))
	local distance = cast.near + (cast.far * less - cast.near) * eased
	local span = SPAN * (1 + (less - 1) * eased)
	local drift = if isCalm then 0 else math.sin(elapsed * 0.22) * 0.12
	local way = CFrame.Angles(0, drift, 0):VectorToWorldSpace(cast.way)
	local eye = cast.feet + way * distance + Vector3.new(0, cast.height * 0.3, 0)
	local middle = cast.feet + Vector3.new(0, distance * span * cast.foot, 0)
	if #cast.people > 0 and os.clock() >= self._sweptAt then
		self._sweptAt = os.clock() + SWEEP_SECONDS
		self:_sweep(cast, eye)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = math.deg(2 * math.atan(span / 2))
	camera.CFrame = CFrame.lookAt(eye, middle)
	camera.Focus = CFrame.new(middle)

	local kaiju = cast.kaiju
	if kaiju and cast.roars and elapsed >= self._roarAt then
		if self._hasRoared then
			-- Over the numbers it only shows off. Nobody can read with that in their ears.
			local kind = KaijuRoster.Of(kaiju.model).id
			self._poser:Play(kaiju.model, KaijuPoser.Bellow(kind, true))
		else
			RoarVisual.Play(self._poser, kaiju.model, kaiju.root.Position, true)
		end
		self._hasRoared = true
		self._roarAt = elapsed + ROAR_EVERY
	end
	for index, body in cast.people do
		TauntVisual.Strike(
			body.model,
			if index == 1 then OWN_POSE else POSES[(index - 2) % #POSES + 1],
			elapsed + index * 0.4
		)
	end
end

function WinnerScene:End()
	if self._poser then
		self._poser:Destroy()
		self._poser = nil
	end
	if self._lamp then
		self._lamp:Destroy()
		self._lamp = nil
	end
	local cast = self._cast
	self._cast, self._startedAt, self._original = nil, nil, nil
	if cast then
		if cast.kaiju then
			cast.kaiju.model:Destroy()
		end
		for _, body in cast.people do
			body.model:Destroy()
		end
	end
end

return WinnerScene
