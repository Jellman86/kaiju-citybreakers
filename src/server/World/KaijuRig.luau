--!strict

-- Turns an ordinary character rig into a kaiju. Players and the computer-run
-- kaiju wear exactly the same bodies, hull and placement rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyKit = require(script.Parent.BodyKit)
local BrontideBody = require(script.Parent.BrontideBody)
local Config = require(ReplicatedStorage.Shared.Config)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TectonBody = require(script.Parent.TectonBody)
local WeakSpotRig = require(script.Parent.WeakSpotRig)

local SPAWN_CLEARANCE_STUDS = 1
local BODIES: { [string]: (attach: BodyKit.Attach) -> () } = {
	brontide = BrontideBody.Attach,
	tecton = TectonBody.Attach,
}

local KaijuRig = {}

local function scaledOffset(offset: CFrame, scale: number): CFrame
	return CFrame.new(offset.Position * scale) * offset.Rotation
end

local function getBodyPart(character: Model, name: string): BasePart?
	local bodyPart = character:FindFirstChild(name, true)
	if bodyPart and bodyPart:IsA("BasePart") then
		return bodyPart
	end
	return nil
end

local function createHeadAimPivot(character: Model, shell: Model)
	local head = getBodyPart(character, "Head")
	if not head then
		return
	end

	local pivot = Instance.new("Part")
	pivot.Name = "HeadAimPivot"
	pivot.Size = Vector3.one
	pivot.CFrame = head.CFrame
	pivot.Transparency = 1
	pivot.Anchored = false
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Massless = true
	pivot.CastShadow = false
	pivot.Parent = shell

	local motor = Instance.new("Motor6D")
	motor.Name = "HeadAimMotor"
	motor.Part0 = head
	motor.Part1 = pivot
	motor.Parent = pivot
end

local function createShellPart(
	parent: Instance,
	target: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: string
): BasePart
	local part: BasePart
	if shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
		if shape == "Ellipsoid" then
			-- Ball parts cannot stretch, so rounded anatomy uses a sphere mesh.
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end
	part.Name = name
	part.Size = size
	part.CFrame = target.CFrame * offset
	part.Color = color
	part.Material = material
	part.Anchored = false
	part.CanCollide = false
	-- The rounded pieces are the flesh: what a player can see, a shell can hit. The
	-- avatar underneath has no tail, hunch or shoulders of its own.
	part.CanQuery = shape == "Ellipsoid"
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent

	-- A dedicated shell motor keeps the procedural skin attached to the
	-- invisible avatar while giving client-side attack poses a persistent visual
	-- pivot. Animator-owned body-joint transforms are cleared by the avatar pass;
	-- this motor's C0 is not.
	local motor = Instance.new("Motor6D")
	motor.Name = "ShellMotor"
	motor.Part0 = target
	motor.Part1 = part
	motor.C0 = offset
	motor.Parent = part

	return part
end

local function attachShellPart(
	character: Model,
	parent: Instance,
	targetName: string,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: string
)
	local target = getBodyPart(character, targetName)
	if target then
		local shellScale = Config.StarterKaiju.PrototypeScale
			/ Config.StarterKaiju.ShellReferenceScale
		createShellPart(
			parent,
			target,
			name,
			size * shellScale,
			scaledOffset(offset, shellScale),
			color,
			material,
			shape
		)
	end
end

function KaijuRig.HideAvatar(character: Model)
	local shell = character:FindFirstChild(KaijuRoster.ShellName)
	for _, descendant in character:GetDescendants() do
		if shell and descendant:IsDescendantOf(shell) then
			continue
		end
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CastShadow = false
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1
		end
	end
end

function KaijuRig.Dress(character: Model, kindId: string)
	local previousShell = character:FindFirstChild(KaijuRoster.ShellName)
	if previousShell then
		previousShell:Destroy()
	end

	KaijuRig.HideAvatar(character)

	local shell = Instance.new("Model")
	shell.Name = KaijuRoster.ShellName
	shell:SetAttribute("OriginalCharacter", KaijuRoster.Get(kindId).name)
	shell.Parent = character
	createHeadAimPivot(character, shell)

	local attachBody = BODIES[kindId] or BrontideBody.Attach
	local function attach(target, name, size, offset, color, material, shape)
		attachShellPart(character, shell, target, name, size, offset, color, material, shape)
	end
	attachBody(attach)
	WeakSpotRig.Attach(kindId, shell, attach)

	local highlight = Instance.new("Highlight")
	highlight.Name = "ReadabilityOutline"
	highlight.Adornee = shell
	highlight.FillTransparency = 1
	highlight.OutlineColor = Color3.fromRGB(13, 26, 31)
	highlight.OutlineTransparency = 0.45
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = shell
end

function KaijuRig.AddContactHull(character: Model, rootPart: BasePart)
	local previousHull = character:FindFirstChild("KaijuContactHull")
	if previousHull then
		previousHull:Destroy()
	end

	local hull = Instance.new("Part")
	hull.Name = "KaijuContactHull"
	hull.Shape = Enum.PartType.Cylinder
	hull.Size = Config.MixedScale.ContactHullSize
	hull.CFrame = rootPart.CFrame
		* CFrame.new(Config.MixedScale.ContactHullOffset)
		* CFrame.Angles(0, 0, math.rad(90))
	hull.Transparency = 1
	hull.Anchored = false
	hull.CanCollide = true
	hull.CanQuery = false
	hull.CanTouch = false
	hull.Massless = true
	hull.CastShadow = false
	hull.Parent = character
	hull.CollisionGroup = PlayerRole.CollisionGroup.KaijuContact

	local weld = Instance.new("WeldConstraint")
	weld.Name = "KaijuContactWeld"
	weld.Part0 = rootPart
	weld.Part1 = hull
	weld.Parent = hull
end

function KaijuRig.PlaceAtSpawn(character: Model, rootPart: BasePart, spawnName: string): boolean
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	local spawn = world and world:FindFirstChild(spawnName)
	if not spawn or not spawn:IsA("SpawnLocation") then
		warn(`[KaijuRig] Generated {spawnName} is unavailable`)
		return false
	end

	local boundingCFrame, boundingSize = character:GetBoundingBox()
	local characterBottom = boundingCFrame.Position.Y - boundingSize.Y / 2
	local rootToBottom = math.max(rootPart.Position.Y - characterBottom, 0)
	local spawnTop = spawn.Position.Y + spawn.Size.Y / 2
	local rootPosition = Vector3.new(
		spawn.Position.X,
		spawnTop + rootToBottom + SPAWN_CLEARANCE_STUDS,
		spawn.Position.Z
	)
	local lookVector = spawn.CFrame.LookVector
	local horizontalLook = Vector3.new(lookVector.X, 0, lookVector.Z)
	if horizontalLook.Magnitude < 0.001 then
		horizontalLook = Vector3.new(0, 0, -1)
	else
		horizontalLook = horizontalLook.Unit
	end

	rootPart.CFrame = CFrame.lookAt(rootPosition, rootPosition + horizontalLook)
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	return true
end

-- A defeated kaiju pitches forward and lies still until the round is cleared.
function KaijuRig.Topple(model: Model, rootPart: BasePart)
	rootPart.Anchored = true
	local start = model:GetPivot()
	local _, size = model:GetBoundingBox()
	local startedAt = os.clock()
	while model.Parent and os.clock() - startedAt < 1.6 do
		local alpha = math.clamp((os.clock() - startedAt) / 1.6, 0, 1) ^ 2.4
		model:PivotTo(
			start
				* CFrame.new(0, -size.Y * 0.36 * alpha, 0)
				* CFrame.Angles(-math.rad(82) * alpha, 0, 0)
		)
		task.wait()
	end
end

return table.freeze(KaijuRig)
