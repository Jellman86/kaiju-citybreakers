--!strict

-- What a commander's taunt looks like (TauntRules): a wave, a flex, a dance step, or "come on
-- then!", with a badge over their head so that a giant can see it from up there. Each client
-- draws it for itself, from what the server has put on the body. HeldWeapon calls Step once it
-- has put the weapon where it belongs, so the two never pull at the same arm. While nobody is
-- at it, that is one look at an empty table.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(script.Parent.Limbs)
local Look = require(script.Parent.Parent.Look)
local Sfx = require(script.Parent.Sfx)
local Sights = require(script.Parent.Parent.Sights)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)

-- Along which way a limb points, and which way its front looks: to the right, up, and ahead.
type Limb = { along: Vector3, front: Vector3 }
type Pose = {
	limbs: { [string]: Limb },
	-- These turn from where they are at rest.
	turns: { [string]: CFrame },
}
type Show = {
	character: Model,
	owner: Player,
	kind: string,
	beganAt: number,
	-- 0 is whatever they were doing, 1 is all taunt.
	weight: number,
	isEnding: boolean,
	joints: { [string]: any },
	badge: BillboardGui?,
}

local TauntVisual = {}

local IN_SECONDS, OUT_SECONDS = 0.18, 0.14
-- Further off than this nobody could tell.
local RANGE = 700
local BADGE_RANGE = 450
local BADGE = 58
local ICONS = table.freeze({
	Wave = "Person",
	Flex = "Fist",
	Dance = "Star",
	Beckon = "Roar",
}) :: { [string]: string }
-- A whistle like that of something falling, higher the cheekier it is.
local PITCH = table.freeze({ Wave = 1.5, Flex = 1.25, Dance = 1.7, Beckon = 1.35 }) :: {
	[string]: number,
}

local player = Players.LocalPlayer
local active = {} :: { [Model]: Show }

local function limb(ax: number, ay: number, az: number, fx: number, fy: number, fz: number): Limb
	return { along = Vector3.new(ax, ay, az), front = Vector3.new(fx, fy, fz) }
end

local function wave(at: number): Pose
	local sway = math.sin(at * 11)
	return {
		limbs = {
			LeftShoulder = limb(-0.9, 0.55, 0.1, 0.55, 0.9, 0),
			LeftElbow = limb(0.1 + 0.55 * sway, 1, 0.1, 1, 0, 0),
		},
		turns = {
			Waist = CFrame.Angles(0, 0, 0.07 * math.sin(at * 5.5)),
			Neck = CFrame.Angles(0, 0, 0.1 * math.sin(at * 5.5)),
		},
	}
end

local function flex(at: number): Pose
	-- Three pumps, and a look at each arm.
	local pump = math.abs(math.sin(at * 4))
	return {
		limbs = {
			LeftShoulder = limb(-1, 0.1 + 0.2 * pump, 0.1, 0.1, 1, 0),
			LeftElbow = limb(0.5 * pump, 1, 0.1, 1, 0, 0),
			RightShoulder = limb(1, 0.1 + 0.2 * pump, 0.1, -0.1, 1, 0),
			RightElbow = limb(-0.5 * pump, 1, 0.1, -1, 0, 0),
			LeftHip = limb(-0.3, -1, 0, 0, 0, 1),
			RightHip = limb(0.3, -1, 0, 0, 0, 1),
			LeftKnee = limb(-0.1, -1, 0, 0, 0, 1),
			RightKnee = limb(0.1, -1, 0, 0, 0, 1),
		},
		turns = {
			Root = CFrame.new(0, -0.1, 0),
			Waist = CFrame.Angles(0.1, 0, 0),
			Neck = CFrame.Angles(0, 0.7 * math.sin(at * 2.3), 0),
		},
	}
end

local function dance(at: number): Pose
	local beat = math.sin(at * 9)
	local bounce = math.abs(beat)
	local left, right = math.max(0, beat), math.max(0, -beat)
	return {
		limbs = {
			LeftShoulder = limb(-0.8, 0.1 + 0.9 * left, 0.4, 0.3, 1, -0.2),
			LeftElbow = limb(0.15, 1, 0.2, 1, 0, 0),
			RightShoulder = limb(0.8, 0.1 + 0.9 * right, 0.4, -0.3, 1, -0.2),
			RightElbow = limb(-0.15, 1, 0.2, -1, 0, 0),
			LeftHip = limb(-0.2, -1, 0.25 + 0.3 * bounce, 0, 0.3, 1),
			RightHip = limb(0.2, -1, 0.25 + 0.3 * bounce, 0, 0.3, 1),
			LeftKnee = limb(0, -1, -0.2 - 0.3 * bounce, 0, -0.2, 1),
			RightKnee = limb(0, -1, -0.2 - 0.3 * bounce, 0, -0.2, 1),
		},
		turns = {
			Root = CFrame.new(0.3 * beat, -0.1 - 0.15 * bounce, 0)
				* CFrame.Angles(0, 0.3 * beat, 0),
			Waist = CFrame.Angles(0, -0.45 * beat, 0.12 * beat),
			Neck = CFrame.Angles(0, 0.3 * beat, 0),
		},
	}
end

local function beckon(at: number): Pose
	-- The arm stays out and the hand keeps coming back: this way, if you dare.
	local curl = 0.5 - 0.5 * math.cos(at * 8)
	local lift = curl * math.rad(105)
	return {
		limbs = {
			LeftShoulder = limb(-0.2, -0.15, 1, 0, 1, 0.15),
			LeftElbow = limb(0, math.sin(lift), math.cos(lift), 0, math.cos(lift), -math.sin(lift)),
		},
		turns = {
			Waist = CFrame.Angles(0.14, 0.2, 0),
			Neck = CFrame.Angles(0.12 * curl, 0, 0),
		},
	}
end

local POSES: { [string]: (at: number) -> Pose } = table.freeze({
	Wave = wave,
	Flex = flex,
	Dance = dance,
	Beckon = beckon,
}) :: any

local function badgeFor(character: Model, kind: string): BillboardGui?
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local badge = Instance.new("BillboardGui")
	badge.Name = "TauntBadge"
	badge.Adornee = head
	badge.Size = UDim2.fromOffset(BADGE * 1.3, BADGE)
	badge.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	-- It sits on their head, however far off they are.
	badge.SizeOffset = Vector2.new(0, 0.5)
	badge.MaxDistance = BADGE_RANGE
	badge.LightInfluence = 0
	badge.ResetOnSpawn = false
	local art = Instance.new("Frame")
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromScale(1, 1)
	art.BackgroundTransparency = 1
	art.Parent = badge
	Look.Shape(art, "Burst", Look.Color.Yellow).ZIndex = 1
	local icon = Look.Icon(art, ICONS[kind], math.round(BADGE * 0.56), Look.Color.Ink)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 2
	badge.Parent = player:WaitForChild("PlayerGui")
	Look.Pop(art, 0.3, 0.3)
	return badge
end

local function letGo(show: Show)
	show.isEnding = true
	if show.badge then
		show.badge:Destroy()
		show.badge = nil
	end
end

local function changed(owner: Player, character: Model)
	local kind = character:GetAttribute(TauntRules.Attribute)
	local current = active[character]
	if type(kind) ~= "string" or not POSES[kind] then
		if current then
			letGo(current)
		end
		return
	end
	if current then
		letGo(current)
	end
	active[character] = {
		character = character,
		owner = owner,
		kind = kind,
		beganAt = os.clock(),
		weight = 0,
		isEnding = false,
		joints = {},
		badge = badgeFor(character, kind),
	}
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		Sfx.Play("Flung", root.Position, 0.8, nil, PITCH[kind])
	end
end

-- Its own player sees it stop at once. Everybody else hears of it from the server.
local function hasMoved(show: Show, root: BasePart): boolean
	if show.owner ~= player then
		return false
	end
	local humanoid = show.character:FindFirstChildOfClass("Humanoid")
	return humanoid == nil
		or humanoid.Health <= 0
		or humanoid.MoveDirection.Magnitude > 0.1
		or root.AssemblyLinearVelocity.Magnitude > TauntRules.StandSpeed * 1.5
		or Sights.Held()
end

local function pose(
	character: Model,
	joints: { [string]: any },
	kind: string,
	at: number,
	weight: number,
	root: BasePart
)
	local shape = POSES[kind](at)
	local function joint(name: string): any
		local found = joints[name]
		if not found or not found:IsDescendantOf(character) then
			found = Limbs.Joint(character, name)
			joints[name] = found
		end
		return found
	end
	local frame = root.CFrame
	-- To the right, up and ahead of them, in the world.
	local function world(way: Vector3): Vector3
		return frame.RightVector * way.X + frame.UpVector * way.Y + frame.LookVector * way.Z
	end
	for name, turn in shape.turns do
		local motor = joint(name)
		if motor then
			motor.Transform = motor.Transform:Lerp(turn, weight)
		end
	end
	for name, way in shape.limbs do
		local motor = joint(name)
		if motor then
			Limbs.Reach(motor, world(way.along), world(way.front), weight)
		end
	end
end

-- For a body that is nobody's, such as the copies behind the results: in this pose `at` seconds
-- into it, and nothing else moves its joints.
function TauntVisual.Strike(character: Model, kind: string, at: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and POSES[kind] then
		pose(character, {}, kind, at, 1, root)
	end
end

-- After the animator and the weapon, and before the joints are used.
function TauntVisual.Step(dt: number)
	if next(active) == nil then
		return
	end
	local camera = workspace.CurrentCamera
	for character, show in active do
		local root = character:FindFirstChild("HumanoidRootPart")
		if not character:IsDescendantOf(workspace) or not root or not root:IsA("BasePart") then
			letGo(show)
			active[character] = nil
			continue
		end
		if not show.isEnding and hasMoved(show, root) then
			letGo(show)
		end
		show.weight = if show.isEnding
			then show.weight - dt / OUT_SECONDS
			else math.min(1, show.weight + dt / IN_SECONDS)
		if show.weight <= 0 then
			active[character] = nil
		elseif camera and (root.Position - camera.CFrame.Position).Magnitude < RANGE then
			pose(character, show.joints, show.kind, os.clock() - show.beganAt, show.weight, root)
		end
	end
end

-- They fire, or do something else with their hands.
function TauntVisual.Cut(character: Model?)
	local show = if character then active[character] else nil
	if show and not show.isEnding then
		letGo(show)
	end
end

function TauntVisual.Start()
	local function watchBody(owner: Player, character: Model)
		-- Both go when the body does.
		character:GetAttributeChangedSignal(TauntRules.Attribute):Connect(function()
			changed(owner, character)
		end)
		if character:GetAttribute(TauntRules.Attribute) ~= nil then
			changed(owner, character)
		end
	end
	local function watch(owner: Player)
		owner.CharacterAdded:Connect(function(character)
			watchBody(owner, character)
		end)
		if owner.Character then
			watchBody(owner, owner.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
end

return table.freeze(TauntVisual)
