--!strict

-- The small machine that flies along with whoever found it (TreasureRules). The server
-- says who has one and what it shot at last; where it hangs is for each client to see to.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.CombatVisuals)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local HelperVisual = {}

local TONES: { [string]: Color3 } = table.freeze({
	HelperGuardian = Color3.fromRGB(255, 190, 60),
	HelperRay = Color3.fromRGB(70, 240, 200),
	HelperPod = Color3.fromRGB(176, 96, 255),
})
local SCALE = 0.52
-- Where the gun of each one is, from its middle.
local MUZZLE: { [string]: Vector3 } = table.freeze({
	HelperGuardian = Vector3.new(2.76, -0.36, -2),
	HelperRay = Vector3.new(0, -0.98, -1.78),
	HelperPod = Vector3.new(0, 0.33, -2.5),
})
local SEEN = 600
-- Higher over somebody in a vehicle, which is wider than they are.
local OVER_VEHICLE = Vector3.new(0, 15, 4)
local FOLLOW, TURN = 5, 9
local WATCH_SECONDS = 1
local KICK = 1.3

type Shown = {
	kind: string,
	character: Model,
	body: BasePart,
	lit: BasePart,
	light: PointLight,
	frame: CFrame,
	phase: number,
	target: Vector3?,
	shotAt: number,
}

local shown = {} :: { [Player]: Shown }
local watched = {} :: { [Player]: RBXScriptConnection }

local function drop(owner: Player)
	local current = shown[owner]
	if current then
		shown[owner] = nil
		current.body:Destroy()
		current.lit:Destroy()
	end
end

local function make(owner: Player, kind: string, character: Model, at: CFrame): Shown
	local tone = TONES[kind] or TONES.HelperPod
	local body, lit = PropPieces.PlaceLit(kind, at, Workspace, tone, SCALE)
	lit.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = tone
	light.Range = 14
	light.Brightness = 1.4
	light.Parent = lit
	local made: Shown = {
		kind = kind,
		character = character,
		body = body,
		lit = lit,
		light = light,
		frame = at,
		phase = owner.UserId % 7,
		target = nil,
		shotAt = -math.huge,
	}
	shown[owner] = made
	return made
end

local function onShot(owner: Player)
	local current = shown[owner]
	local target = owner:GetAttribute(TreasureRules.HelperShotAttribute)
	if current and typeof(target) == "Vector3" then
		current.target, current.shotAt = target, os.clock()
		local from = current.frame.Position
		if (target - from).Magnitude > 1 then
			CombatVisuals.Zap(
				-- It has only begun to turn, so this is where the gun will be.
				CFrame.lookAt(from, target) * ((MUZZLE[current.kind] or MUZZLE.HelperPod) * SCALE),
				target,
				TONES[current.kind] or TONES.HelperPod
			)
		end
	end
end

local function step(owner: Player, eye: Vector3, dt: number)
	local kind = owner:GetAttribute(TreasureRules.HelperAttribute)
	local character = owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		type(kind) ~= "string"
		or not character
		or not root
		or not root:IsA("BasePart")
		or (root.Position - eye).Magnitude > SEEN
	then
		drop(owner)
		return
	end
	local current = shown[owner]
	if current and (current.kind ~= kind or current.character ~= character) then
		drop(owner)
		current = nil
	end
	local offset = if VehicleContract.IsOnFoot(owner)
		then TreasureRules.HelperOffset
		else OVER_VEHICLE
	local goal = root.CFrame:PointToWorldSpace(offset)
	local made = current or make(owner, kind, character, CFrame.new(goal))
	local now = os.clock()
	goal += Vector3.new(0, math.sin(now * 2.3 + made.phase) * 0.7, 0)
	local from = made.frame.Position
	local at = if (goal - from).Magnitude > 90
		then goal
		else from:Lerp(goal, 1 - math.exp(-FOLLOW * dt))
	local target = made.target
	local isWatching = target ~= nil and now - made.shotAt < WATCH_SECONDS
	local way = if isWatching then (target :: Vector3) - at else root.CFrame.LookVector
	way = if way.Magnitude > 0.1 then way.Unit else -Vector3.zAxis
	local facing =
		made.frame.Rotation:Lerp(CFrame.lookAlong(Vector3.zero, way), 1 - math.exp(-TURN * dt))
	made.frame = facing + at
	local kick = math.max(0, 1 - (now - made.shotAt) / 0.22) * KICK
	local drawn = made.frame * CFrame.new(0, 0, kick)
	made.body:PivotTo(drawn)
	made.lit:PivotTo(drawn)
	made.light.Brightness = 1.4 + kick * 3
end

function HelperVisual.Start()
	local function watch(owner: Player)
		watched[owner] = owner
			:GetAttributeChangedSignal(TreasureRules.HelperShotAttribute)
			:Connect(function()
				onShot(owner)
			end)
	end
	for _, owner in Players:GetPlayers() do
		watch(owner)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(owner)
		drop(owner)
		local connection = watched[owner]
		if connection then
			watched[owner] = nil
			connection:Disconnect()
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		for _, owner in Players:GetPlayers() do
			step(owner, camera.CFrame.Position, math.min(dt, 0.1))
		end
	end)
end

return table.freeze(HelperVisual)
