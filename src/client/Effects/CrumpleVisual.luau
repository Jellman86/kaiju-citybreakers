--!strict

-- Crumples a street vehicle where it was hit. It is swapped for the same car hung on
-- bones, and those are thrown about by CrumpleRules, so no two wrecks look alike.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CrumpleRules = require(ReplicatedStorage.Shared.CrumpleRules)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)

local CrumpleVisual = {}

-- Metal gives way in an instant, but not in no time at all.
local SECONDS = 0.13
-- Each one is drawn by itself, unlike the cars in the street. Past this many, the
-- ones trodden on are only squashed.
local MOST_TRODDEN = 14

type Cage = {
	bones: { { bone: Bone, at: Vector3, is: CFrame } },
	size: Vector3,
	step: RBXScriptConnection?,
}

local cages = setmetatable({} :: { [MeshPart]: Cage }, { __mode = "k" }) :: any
local random = Random.new()
local trodden = 0

local function cageOf(part: MeshPart): (MeshPart?, Cage?)
	local cage = cages[part] :: Cage?
	if cage then
		return part, cage
	end
	local bent = PropKit.CloneBent(part.Name, part.Size)
	local definition = PropKit.GetDefinition(part.Name)
	if not bent or not definition then
		return nil, nil
	end
	bent.CFrame = part.CFrame
	bent.Parent = part.Parent
	part:Destroy()
	local bones = {}
	for _, joint in CrumpleRules.Joints(definition.size) do
		local bone = bent:FindFirstChild(joint.name)
		if bone and bone:IsA("Bone") then
			table.insert(bones, { bone = bone, at = joint.at, is = CFrame.identity })
		end
	end
	local made: Cage = { bones = bones, size = bent.Size, step = nil }
	cages[bent] = made
	return bent, made
end

-- `blow` points, in the world, from the middle of the car at whatever it ran into.
-- Returns the part that stands in for it from now on, or nil when it cannot crumple
-- and has been left as it was.
function CrumpleVisual.Hit(part: MeshPart, blow: Vector3, strength: number): MeshPart?
	if blow.Magnitude < 0.01 then
		return nil
	end
	local bent, cage = cageOf(part)
	if not bent or not cage then
		return nil
	end
	if cage.step then
		cage.step:Disconnect()
	end
	local inside = bent.CFrame:VectorToObjectSpace(blow.Unit)
	local from, to = {}, {}
	for index, entry in cage.bones do
		local more =
			CrumpleRules.Bend(cage.size, entry.at, entry.is.Position, inside, strength, random)
		from[index] = entry.bone.Transform
		to[index] = CFrame.new(entry.is.Position + more.Position)
			* entry.is.Rotation
			* more.Rotation
		entry.is = to[index]
	end
	local startedAt = os.clock()
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function()
		local alpha = math.min((os.clock() - startedAt) / SECONDS, 1)
		if not bent.Parent then
			step:Disconnect()
			return
		end
		local eased = 1 - (1 - alpha) * (1 - alpha)
		for index, entry in cage.bones do
			entry.bone.Transform = from[index]:Lerp(to[index], eased)
		end
		if alpha >= 1 then
			step:Disconnect()
			cage.step = nil
		end
	end)
	cage.step = step
	return bent
end

-- Under a kaiju's foot: the roof comes down on the seats.
function CrumpleVisual.Tread(part: MeshPart): MeshPart?
	if trodden >= MOST_TRODDEN then
		return nil
	end
	local blow = Vector3.new(random:NextNumber(-0.35, 0.35), 1, random:NextNumber(-0.35, 0.35))
	local bent = CrumpleVisual.Hit(part, blow, 1)
	if bent then
		trodden += 1
		bent.Destroying:Once(function()
			trodden -= 1
		end)
	end
	return bent
end

return table.freeze(CrumpleVisual)
