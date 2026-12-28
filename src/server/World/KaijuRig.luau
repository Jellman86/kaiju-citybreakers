--!strict

-- Turns an ordinary character rig into a kaiju. Players and the computer-run
-- kaiju wear exactly the same bodies, hull and placement rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GrowthRig = require(script.Parent.GrowthRig)
local KaijuBody = require(script.Parent.KaijuBody)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WeakSpotRig = require(script.Parent.WeakSpotRig)

local INK = Color3.fromRGB(13, 26, 31)
local MOONLIT = Color3.fromRGB(176, 206, 226)

local SPAWN_CLEARANCE_STUDS = 1

local KaijuRig = {}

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

-- Hangs one piece on its limb. A motor of its own, rather than a weld, gives the
-- client's attack poses something to turn: the hidden avatar's joints are cleared
-- by the animator, this motor's C0 is not.
local function hang(shell: Model, target: BasePart, part: BasePart, offset: CFrame)
	part.Anchored = false
	part.CFrame = target.CFrame * offset
	part.Parent = shell

	local motor = Instance.new("Motor6D")
	motor.Name = "ShellMotor"
	motor.Part0 = target
	motor.Part1 = part
	motor.C0 = offset
	motor.Parent = part
end

-- How big the pieces of a body are made for a character of this size.
local function pieceScale(character: Model): number
	return character:GetScale() / Config.StarterKaiju.ShellReferenceScale
end

-- Everything on it that has a colour, except for the weak spots, which never change.
local function paint(character: Model, shell: Instance)
	local kindId = KaijuRoster.Of(character).id
	local form = KaijuForm.Of(character)
	for _, part in shell:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if part:GetAttribute(KaijuBody.LightAttribute) then
			if not WeakSpotRig.IsGlow(kindId, part.Name) then
				part.Color = form.accent
			end
			continue
		end
		local hide = part:FindFirstChild("Hide")
		if hide and hide:IsA("SurfaceAppearance") then
			hide.Color = form.hide
			hide.EmissiveTint = form.veins
			hide.EmissiveStrength = form.veinStrength
		end
	end
	GrowthRig.Paint(shell, form)
end

-- Before it is dressed, so that everything it wears is made for this size.
function KaijuRig.Size(character: Model, kindId: string, level: number)
	character:ScaleTo(Config.StarterKaiju.PrototypeScale * KaijuForm.Get(kindId, level).scale)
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
	character:SetAttribute(KaijuGrowth.Attribute, nil)

	local shell = Instance.new("Model")
	shell.Name = KaijuRoster.ShellName
	shell:SetAttribute("OriginalCharacter", KaijuRoster.Get(kindId).name)
	shell.Parent = character
	createHeadAimPivot(character, shell)

	local scale = pieceScale(character)
	local function fit(limb: string, part: BasePart, offset: CFrame)
		local target = getBodyPart(character, limb)
		if target then
			hang(shell, target, part, offset)
		else
			part:Destroy()
		end
	end
	KaijuBody.Attach(KaijuRoster.Get(kindId).name, scale, fit)
	WeakSpotRig.Attach(kindId, scale, fit)
	WeakSpotRig.Light(shell, kindId)
	paint(character, shell)

	local highlight = Instance.new("Highlight")
	highlight.Name = "ReadabilityOutline"
	highlight.Adornee = shell
	if kindId == "perigon" then
		-- A dark edge is nothing against a black sky, and its shadow side is as black as that.
		highlight.FillColor = MOONLIT
		highlight.FillTransparency = 0.86
		highlight.OutlineColor = MOONLIT
		highlight.OutlineTransparency = 0.3
	else
		highlight.FillTransparency = 1
		highlight.OutlineColor = INK
		highlight.OutlineTransparency = 0.45
	end
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = shell
end

-- Puts on whatever this kaiju has grown that it is not wearing yet. Each evolution
-- makes it bigger, changes all its colours and adds a shape to its outline, on top of
-- what the upgrade itself grows.
function KaijuRig.Grow(character: Model, growths: { string })
	local shell = character:FindFirstChild(KaijuRoster.ShellName)
	if not shell or not shell:IsA("Model") then
		return
	end
	local kind = KaijuRoster.Of(character)
	local worn = table.clone(KaijuGrowth.List(character))
	local function fit(limb: string, part: BasePart, offset: CFrame)
		local target = getBodyPart(character, limb)
		if target then
			hang(shell, target, part, offset)
		else
			part:Destroy()
		end
	end
	for _, id in growths do
		if table.find(worn, id) then
			continue
		end
		local pieces = KaijuGrowth.PiecesOf(id, worn)
		table.insert(worn, id)
		local level = #worn
		-- First, so that the new pieces are made for the new size.
		KaijuRig.Size(character, kind.id, level)
		local scale = pieceScale(character)
		if pieces then
			GrowthRig.Attach(kind.id, pieces, scale, fit)
		end
		GrowthRig.AttachForm(kind.id, kind.name, level, scale, fit)
	end
	-- Last, so whoever hears of it finds the new pieces in place.
	character:SetAttribute(KaijuGrowth.Attribute, table.concat(worn, ","))
	paint(character, shell)
end

function KaijuRig.AddContactHull(character: Model, rootPart: BasePart)
	local previousHull = character:FindFirstChild("KaijuContactHull")
	if previousHull then
		previousHull:Destroy()
	end

	local hull = Instance.new("Part")
	hull.Name = "KaijuContactHull"
	hull.Shape = Enum.PartType.Cylinder
	hull.Size = Config.MixedScale.ContactHullSize * KaijuForm.Of(character).scale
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
	-- Without this a character that is not its usual size blows up every part that is
	-- put straight into it, on the players' side and not here: ten times too big, it
	-- was a wall nobody could see, a hundred studs in front of the kaiju.
	local original = Instance.new("Vector3Value")
	original.Name = "OriginalSize"
	original.Value = hull.Size / character:GetScale()
	original.Parent = hull
	hull.Parent = character
	hull.CollisionGroup = PlayerRole.CollisionGroup.KaijuContact

	local weld = Instance.new("WeldConstraint")
	weld.Name = "KaijuContactWeld"
	weld.Part0 = rootPart
	weld.Part1 = hull
	weld.Parent = hull
end

-- A ball round the fist it holds something up in, for the others to shoot at. The arm
-- goes up on the players' screens only, so to the server there is nothing there.
local FIST_ACROSS = 24

function KaijuRig.AddGrabFist(character: Model, rootPart: BasePart, at: Vector3): BasePart
	local ball = Instance.new("Part")
	ball.Name = "GrabFist"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * FIST_ACROSS
	ball.CFrame = rootPart.CFrame * CFrame.new(at)
	ball.Transparency = 1
	ball.Anchored = false
	ball.CanCollide = false
	ball.CanQuery = true
	ball.CanTouch = false
	ball.Massless = true
	ball.CastShadow = false
	-- For the same reason as the hull above.
	local original = Instance.new("Vector3Value")
	original.Name = "OriginalSize"
	original.Value = ball.Size / character:GetScale()
	original.Parent = ball
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rootPart
	weld.Part1 = ball
	weld.Parent = ball
	ball.Parent = character
	ball.CollisionGroup = PlayerRole.CollisionGroup.Kaiju
	return ball
end

-- `instead` is where to stand when the spawn itself will not do.
function KaijuRig.PlaceAtSpawn(
	character: Model,
	rootPart: BasePart,
	spawnName: string,
	instead: CFrame?
): boolean
	if instead then
		rootPart.CFrame = instead
		rootPart.AssemblyLinearVelocity = Vector3.zero
		rootPart.AssemblyAngularVelocity = Vector3.zero
		return true
	end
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
