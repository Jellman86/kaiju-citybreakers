--!strict

-- Draws the hatchlings. The server only moves a box about twelve times a second;
-- this puts a small, busy animal on it that climbs out of the ground, scampers,
-- rolls or flaps, snaps at what it is eating and goes off with a squeak. The grown
-- ones show their trick when it works.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local InView = require(script.Parent.Parent.InView)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local RISE_SECONDS = 0.9
-- Razorwings are fast, and seen from far off. They leave a line in the air from each wing tip.
local DART_FAR, DART_JUMPED, DART_RATE = 1400, 90, 14
local TRAIL_SECONDS, TRAIL_WIDE = 0.45, 0.8
local MOUTH = Vector3.new(0, 0.2, -11)
local LUNGE_SECONDS = 0.3
local FOLLOW_RATE = 11
local STRIDE = 7.5
local HOP = 0.7
-- Past this, one is redrawn every third frame. One behind the camera every sixth, and
-- further off than the second there is no seeing its legs move.
local FAR_DISTANCE, LIMBS_DISTANCE = 420, 700
-- Past this its limbs move every second frame, and only the body every one.
local NEAR_DISTANCE = 160
local EARTH = Color3.fromRGB(128, 104, 82)
-- One of them says something every so many seconds.
local CALL_EVERY = NumberRange.new(5, 16)
-- How much of its pace it has to be going at for its feet to be heard.
local HEARD_PACE = 0.35
local INK = Color3.fromRGB(26, 20, 44)
local AIR = Color3.fromRGB(226, 240, 250)
local LIMB = BroodContract.LimbAttribute

type Wing = { weld: Weld, rest: CFrame, side: number }
-- `hip` is the joint, measured from the middle of the feet.
type Limb = { weld: Weld, rest: CFrame, hip: CFrame, move: string, phase: number }
type Hatchling = {
	mob: BroodContract.Mob,
	wings: { Wing },
	limbs: { Limb },
	rolled: number,
	model: Model,
	root: BasePart,
	body: Model?,
	drop: number,
	size: number,
	frame: CFrame,
	bornAt: number,
	phase: number,
	-- Which step it is on, and when it next has something to say.
	stride: number,
	callAt: number,
	pace: number,
	lungedAt: number,
	accent: Color3,
	connections: { RBXScriptConnection },
	-- How long since it last moved, and which frames are its own when it is far away.
	wait: number,
	turn: number,
}

local frameCount = 0

-- Nothing runs this far between two frames: it was moved there.
local JUMPED = 28

local HatchlingController = {}
HatchlingController.__index = HatchlingController

function HatchlingController.new()
	return setmetatable({
		_brood = {} :: { [Model]: Hatchling },
		_connections = {} :: { RBXScriptConnection },
	}, HatchlingController)
end

local function burst(position: Vector3, color: Color3, count: number, size: number, speed: number)
	DustPool.Burst(CFrame.new(position), {
		count = count,
		size = size,
		speed = speed,
		lifetime = 0.8,
		color = color,
		area = Vector3.new(4, 1, 4),
		spread = 60,
		opacity = 0.75,
	})
end

-- From the tip of each wing, for as long as it lives.
local function trail(record: Hatchling, body: Model)
	for _, wing in body:GetChildren() do
		local side = if wing.Name == "WingLeft" then -1 elseif wing.Name == "WingRight" then 1 else 0
		if side == 0 or not wing:IsA("BasePart") or wing.Material == Enum.Material.Neon then
			continue
		end
		local ends = {}
		for index = 0, 1 do
			local at = Instance.new("Attachment")
			at.Position = Vector3.new(side * (wing.Size.X / 2 - 0.3 - index * TRAIL_WIDE), 0, 0)
			at.Parent = wing
			ends[index + 1] = at
		end
		local line = Instance.new("Trail")
		line.Attachment0, line.Attachment1 = ends[1], ends[2]
		line.Lifetime = TRAIL_SECONDS
		line.MinLength = 1
		line.LightEmission = 0.8
		line.LightInfluence = 0
		line.FaceCamera = true
		line.Color = ColorSequence.new(record.accent)
		line.Transparency = NumberSequence.new(0.35, 1)
		line.Parent = wing
	end
end

function HatchlingController:_dress(record: Hatchling)
	local bodies = ReplicatedStorage:FindFirstChild(BroodContract.BodiesName)
	local template = if bodies then bodies:FindFirstChild(record.mob.id) else nil
	if not template or not template:IsA("Model") then
		return
	end
	local body = template:Clone()
	local drop = body:GetAttribute("SoleDrop")
	record.drop = if type(drop) == "number" then drop else record.mob.bodyHeight / 2
	body.Name = "HatchlingBody"
	local growth = tonumber(record.model:GetAttribute(BroodContract.GrowthAttribute)) or 0
	local isDart = record.mob.move == "Dart"
	if growth > 0 then
		record.size = BroodContract.SizeAt(record.mob, growth)
		body:ScaleTo(record.size)
		record.drop *= record.size
	end
	if growth > 0 and not isDart then
		local aura = Instance.new("Highlight")
		aura.FillColor = record.accent
		-- A giant grows as much as it likes; its glow does not.
		local shine = math.min(growth, 3)
		aura.FillTransparency = 0.9 - 0.08 * shine
		aura.OutlineColor = record.accent
		aura.OutlineTransparency = 0.5 - 0.12 * shine
		aura.DepthMode = Enum.HighlightDepthMode.Occluded
		aura.Parent = body
	end
	for _, weld in body:GetDescendants() do
		local wing = weld.Parent
		if not weld:IsA("Weld") or not wing then
			continue
		end
		local hip = wing:GetAttribute(LIMB.Hip)
		if typeof(hip) == "CFrame" then
			table.insert(record.limbs, {
				weld = weld,
				rest = weld.C0,
				hip = hip.Rotation + hip.Position * record.size,
				move = tostring(wing:GetAttribute(LIMB.Move)),
				phase = (tonumber(wing:GetAttribute(LIMB.Phase)) or 0) * math.pi,
			})
		elseif string.sub(wing.Name, 1, 4) == "Wing" then
			table.insert(record.wings, {
				weld = weld,
				rest = weld.C0,
				side = if wing.Name == "WingLeft" then -1 else 1,
			})
		end
	end
	if isDart then
		trail(record, body)
	end
	if growth > 0 or isDart then
		-- The lights on it take after its kaiju's.
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
				part.Color = record.accent
			end
		end
	end
	body.Parent = Workspace
	record.body = body
end

-- What a grown one has just done to `position`, on top of its bite.
local function showTrick(record: Hatchling, position: Vector3)
	local trick = record.mob.trick
	local from = record.frame.Position
	if trick == "Arc" then
		CombatVisuals.Zap(from, position, record.accent)
		CombatVisuals.Sparks(position, record.accent, 10, 26)
	elseif trick == "Toss" then
		CombatVisuals.Shockring(position, 12, AIR)
		burst(position, AIR, 9, 4, 34)
		Sfx.Play("Heave", position)
	elseif trick == "Stamp" then
		local feet = position - Vector3.new(0, record.root.Size.Y / 2 - 0.6, 0)
		CombatVisuals.Shockring(feet, BroodContract.Trick.StampReach, record.accent)
		burst(feet, EARTH, 12, 7, 30)
		Sfx.Play("BoulderHit", feet)
		CameraShake.AddAt(feet, 0.28, 130)
	elseif trick == "Grip" then
		CombatVisuals.Flash(position, record.accent, 7)
		CombatVisuals.Sparks(position, record.accent, 14, 20)
		Sfx.Play("Bump", position)
	elseif trick == "Ink" then
		DustPool.Burst(CFrame.new(position), {
			count = 14,
			size = 9,
			speed = 9,
			lifetime = BroodContract.Trick.InkSeconds,
			color = INK,
			area = Vector3.new(16, 6, 16),
			spread = 180,
			opacity = 0.92,
		})
		Sfx.Play("Splash", position)
	elseif trick == "Blink" then
		-- `position` is where it no longer is.
		record.frame = record.root.CFrame
		for _, at in { position, record.frame.Position } do
			CombatVisuals.Flash(at, record.accent, 6)
			CombatVisuals.Sparks(at, record.accent, 8, 12)
		end
		Sfx.Play("WhirlpoolBurst", record.frame.Position, 0.3)
	elseif trick == "Gaze" then
		CombatVisuals.Zap(from, position, record.accent)
		CombatVisuals.Flash(position, record.accent, 9)
		CombatVisuals.Shockring(position, 11, record.accent)
		Sfx.Play("Pulse", position)
	end
end

local function nextCall(): number
	return CALL_EVERY.Min + math.random() * (CALL_EVERY.Max - CALL_EVERY.Min)
end

-- The nest draws its own eggs (NestController). All there is to do here is show a hit.
local function watchEgg(instance: Model, root: BasePart)
	local last = math.huge
	instance:GetAttributeChangedSignal(EnemyContract.Attribute.Health):Connect(function()
		local health = instance:GetAttribute(EnemyContract.Attribute.Health)
		if type(health) == "number" and health < last then
			last = health
			CombatVisuals.Flash(root.Position, Color3.fromRGB(255, 236, 190), 7)
			CombatVisuals.Sparks(root.Position, Color3.fromRGB(255, 220, 180), 4, 20)
		end
	end)
end

function HatchlingController:_add(instance: Instance)
	if not instance:IsA("Model") or self._brood[instance] then
		return
	end
	local root = instance:WaitForChild("Body", 5)
	if not root or not root:IsA("BasePart") or not instance:IsDescendantOf(Workspace) then
		return
	end
	local mob = BroodContract.GetMob(instance:GetAttribute(BroodContract.MobAttribute))
	if mob.move == "Still" then
		watchEgg(instance, root)
		return
	end
	local kind = KaijuRoster.Get(instance:GetAttribute(KaijuRoster.CharacterAttribute))
	local growth = tonumber(instance:GetAttribute(BroodContract.GrowthAttribute)) or 0
	local record: Hatchling = {
		mob = mob,
		wings = {},
		limbs = {},
		rolled = 0,
		model = instance,
		root = root,
		body = nil,
		drop = 0,
		size = 1,
		frame = root.CFrame,
		bornAt = os.clock(),
		phase = math.random() * 6,
		stride = 0,
		callAt = os.clock() + nextCall(),
		pace = 0,
		lungedAt = -math.huge,
		accent = if growth > 0 then KaijuForm.Get(kind.id, growth).accent else kind.accent,
		connections = {},
		wait = 0,
		turn = math.random(6),
	}
	self._brood[instance] = record
	self:_dress(record)
	if mob.move == "Dart" then
		-- Its egg goes to pieces round it (NestController).
		Sfx.Play("RazorCall", root.Position)
	else
		local feet = root.Position - Vector3.new(0, root.Size.Y / 2, 0)
		burst(feet, EARTH, 7, 5, 16)
		Sfx.Play("Crunch", feet, 0.7)
	end
	local health = math.huge
	table.insert(
		record.connections,
		instance:GetAttributeChangedSignal(BroodContract.BiteAttribute):Connect(function()
			record.lungedAt = os.clock()
			local target = instance:GetAttribute(BroodContract.ZapAttribute)
			if record.mob.move == "Dart" and typeof(target) == "Vector3" then
				CombatVisuals.Spit(record.frame * (MOUTH * record.size), target, record.accent)
			elseif record.mob.move == "Fly" and typeof(target) == "Vector3" then
				CombatVisuals.Zap(record.frame.Position, target, record.accent)
			else
				Sfx.Play("Bite", record.frame.Position)
			end
		end)
	)
	table.insert(
		record.connections,
		instance:GetAttributeChangedSignal(BroodContract.TrickAttribute):Connect(function()
			local position = instance:GetAttribute(BroodContract.TrickAttribute)
			if typeof(position) == "Vector3" then
				showTrick(record, position)
			end
		end)
	)
	table.insert(
		record.connections,
		instance:GetAttributeChangedSignal(EnemyContract.Attribute.Health):Connect(function()
			local now = instance:GetAttribute(EnemyContract.Attribute.Health)
			if type(now) == "number" and now < health then
				health = now
				CombatVisuals.Flash(record.frame.Position, Color3.fromRGB(255, 236, 190), 4)
			end
		end)
	)
	table.insert(
		record.connections,
		instance:GetAttributeChangedSignal(BroodContract.StateAttribute):Connect(function()
			self:_remove(instance)
		end)
	)
end

function HatchlingController:_remove(instance: Instance)
	local record = self._brood[instance :: Model]
	if not record then
		return
	end
	self._brood[instance :: Model] = nil
	for _, connection in record.connections do
		connection:Disconnect()
	end
	local position = record.frame.Position
	local state = instance:GetAttribute(BroodContract.StateAttribute)
	if state == "Burst" then
		CombatVisuals.Explosion(position, record.mob.blastRadius or 12)
	elseif state == "Defeated" then
		-- It bursts into light and dust. Nothing here bleeds.
		if record.mob.move == "Dart" then
			CombatVisuals.Flash(position, record.accent, 18)
			CombatVisuals.Sparks(position, record.accent, 22, 60)
			CombatVisuals.Shockring(position, 16, record.accent)
			Sfx.Play("RazorCall", position)
		end
		CombatVisuals.Flash(position, record.accent, 9)
		DustPool.Burst(CFrame.new(position), {
			count = 9,
			size = 3.4,
			speed = 22,
			lifetime = 0.7,
			color = record.accent,
			area = Vector3.one * 3,
			spread = 180,
			glow = 1,
			opacity = 0.85,
		})
		Sfx.Play("HatchlingCry", position)
	else
		burst(position - Vector3.new(0, 3, 0), EARTH, 5, 4, 10)
	end
	if record.body then
		record.body:Destroy()
	end
end

-- Legs go in opposite pairs, claws and arms reach out with each bite.
local function swingLimbs(record: Hatchling, lunge: number)
	local pace = record.pace
	for _, limb in record.limbs do
		local stride = math.sin(record.phase + limb.phase)
		local hip = limb.hip
		local turned: CFrame
		if limb.move == "Leg" then
			turned = hip * CFrame.Angles(math.rad(34) * stride * pace, 0, 0)
		elseif limb.move == "Arm" then
			turned = hip * CFrame.Angles(math.rad(26 * stride * pace + 80 * lunge), 0, 0)
		elseif limb.move == "Crawl" then
			-- Its leg points out along its own X: round for the stride, up for the step.
			local lift = math.max(0, math.cos(record.phase + limb.phase)) * pace
			turned = CFrame.new(hip.Position)
				* CFrame.Angles(0, math.rad(20) * stride * pace, 0)
				* hip.Rotation
				* CFrame.Angles(0, 0, math.rad(22) * lift)
		else
			local side = if limb.phase > 0 then 1 else -1
			turned = hip
				* CFrame.Angles(
					math.rad(6 * stride + 38 * lunge),
					math.rad(side * (8 * stride * (1 - pace) + 26 * lunge)),
					0
				)
		end
		limb.weld.C0 = turned * hip:Inverse() * limb.rest
	end
end

-- Feet, and now and then a growl. The wings of those that fly have no feet to be heard by.
local function voice(record: Hatchling, position: Vector3, now: number)
	local stride = record.phase // math.pi
	local move = record.mob.move
	if stride ~= record.stride then
		record.stride = stride
		if record.pace > HEARD_PACE and move ~= "Fly" and move ~= "Roll" then
			Sfx.Play("PackSteps", position, 1, record.size)
		end
	end
	if now >= record.callAt then
		record.callAt = now + nextCall()
		Sfx.Play("PackCall", position, 1, record.size)
	end
end

-- On long wings: deep strokes as it climbs, hardly any at full speed with its wings drawn back.
local function soar(record: Hatchling, body: Model, now: number, dt: number)
	local before = record.frame.Position
	record.frame = if (record.root.Position - before).Magnitude > DART_JUMPED
		then record.root.CFrame
		else record.frame:Lerp(record.root.CFrame, 1 - math.exp(-DART_RATE * dt))
	local position = record.frame.Position
	local speed = if dt > 0 then (position - before).Magnitude / dt else 0
	record.pace += (math.clamp(speed / record.mob.speed, 0, 1) - record.pace) * (1 - math.exp(
		-4 * dt
	))
	local effort =
		math.clamp(1.1 - record.pace + math.max(0, record.frame.LookVector.Y) * 1.4, 0.14, 1)
	record.phase += dt * (4 + 7 * effort)
	local stroke = record.phase // (math.pi * 2)
	if stroke ~= record.stride then
		record.stride = stroke
		if effort > 0.45 then
			Sfx.Play("Wings", position, 0.7 * effort)
		end
	end
	if now >= record.callAt then
		record.callAt = now + nextCall()
		Sfx.Play("RazorCall", position, 0.8)
	end
	local flap = math.sin(record.phase)
	body:PivotTo(
		record.frame
			* CFrame.new(0, -flap * 1.1 * effort, 0)
			* CFrame.Angles(math.rad(flap * 4 * effort), 0, 0)
	)
	local lift, back = math.rad(5 + flap * (4 + 30 * effort)), math.rad(20 * record.pace)
	for _, wing in record.wings do
		wing.weld.C0 = CFrame.Angles(0, -wing.side * back, wing.side * lift) * wing.rest
	end
end

function HatchlingController:_step(record: Hatchling, now: number, dt: number, hasLimbs: boolean)
	local body = record.body
	if not record.root:IsDescendantOf(Workspace) then
		self:_remove(record.model)
		return
	end
	if record.mob.move == "Dart" then
		if body then
			soar(record, body, now, dt)
		else
			self:_dress(record)
		end
		return
	end
	local before = record.frame.Position
	record.frame = if (record.root.Position - before).Magnitude > JUMPED
		then record.root.CFrame
		else record.frame:Lerp(record.root.CFrame, 1 - math.exp(-FOLLOW_RATE * dt))
	local position = record.frame.Position
	local moved = ((position - before) * Vector3.new(1, 0, 1)).Magnitude
	local speed = if dt > 0 then moved / dt else 0
	record.pace += (math.clamp(speed / record.mob.speed, 0, 1) - record.pace) * (1 - math.exp(
		-9 * dt
	))
	record.phase += moved / STRIDE * math.pi + dt * (1 - record.pace) * 2.2
	if not body then
		self:_dress(record)
		return
	end
	voice(record, position, now)
	if record.mob.move == "Fly" then
		local flap = math.sin(now * 8.5 + record.phase)
		body:PivotTo(
			record.frame
				* CFrame.new(0, flap * -0.5, 0)
				* CFrame.Angles(math.rad(-12 * record.pace), 0, math.rad(math.sin(now * 2.3) * 8))
		)
		for _, wing in record.wings do
			wing.weld.C0 = CFrame.Angles(0, 0, wing.side * math.rad(8 + flap * 34)) * wing.rest
		end
		return
	elseif record.mob.move == "Roll" then
		local out = math.clamp((now - record.bornAt) / RISE_SECONDS, 0, 1)
		record.rolled += moved / (record.mob.bodyHeight * record.size / 2)
		body:PivotTo(
			record.frame
				* CFrame.new(0, (1 - out) ^ 2 * -record.mob.bodyHeight * record.size, 0)
				* CFrame.Angles(-record.rolled, 0, 0)
		)
		return
	end
	local swing = math.sin(record.phase)
	local hop = math.abs(swing) * HOP * record.pace
	local breath = math.abs(swing) * 0.12 * (1 - record.pace)
	local risen = math.clamp((now - record.bornAt) / RISE_SECONDS, 0, 1)
	local buried = (1 - risen) ^ 2 * -record.mob.bodyHeight * record.size
	-- A quick lunge forward and back, head first.
	local bite = math.clamp((now - record.lungedAt) / LUNGE_SECONDS, 0, 1)
	local lunge = math.sin(bite * math.pi)
	local ground = -record.root.Size.Y / 2 + record.drop
	body:PivotTo(
		record.frame
			* CFrame.new(0, ground + hop + breath + buried, -lunge * 2.8)
			* CFrame.Angles(
				math.rad(-7 * record.pace - 20 * lunge),
				math.rad(swing * 4 * record.pace),
				math.rad(math.cos(record.phase) * 4 * record.pace)
			)
	)
	if hasLimbs then
		swingLimbs(record, lunge)
	end
end

function HatchlingController:Start()
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(BroodContract.Tag):Connect(function(instance)
			self:_add(instance)
		end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(BroodContract.Tag):Connect(function(instance)
			-- The reason arrives with it, or a moment later.
			task.delay(0.1, function()
				self:_remove(instance)
			end)
		end)
	)
	for _, instance in CollectionService:GetTagged(BroodContract.Tag) do
		task.spawn(function()
			self:_add(instance)
		end)
	end
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			local now = os.clock()
			local camera = Workspace.CurrentCamera
			if not camera then
				return
			end
			local view = InView.Of(camera)
			frameCount += 1
			for _, record in self._brood do
				record.wait += dt
				local offset = record.frame.Position - view.eye
				local distance = offset.Magnitude
				local reach = record.mob.bodyHeight * record.size
				local isBehind = offset:Dot(view.look) < -reach
				-- Beside the picture its shadow may be in it, and it is soon looked at.
				local isUnseen = isBehind or not InView.Sees(view, offset, reach * 2)
				local every = if isBehind
					then 6
					elseif isUnseen or distance > (if record.mob.move == "Dart"
						then DART_FAR
						else FAR_DISTANCE) then 3
					else 1
				local turn = frameCount + record.turn
				if turn % every == 0 then
					self:_step(
						record,
						now,
						math.min(record.wait, 0.1),
						not isUnseen
							and distance < LIMBS_DISTANCE
							and (distance < NEAR_DISTANCE or every > 1 or turn % 2 == 0)
					)
					record.wait = 0
				end
			end
		end)
	)
end

function HatchlingController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for model in table.clone(self._brood) do
		self:_remove(model)
	end
end

return HatchlingController
