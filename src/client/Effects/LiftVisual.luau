--!strict

-- Perigon's Lift as everybody sees it: the ground lights up, rocks and rings of pale
-- light climb off it, everything hangs there, and then it all comes down at once.
-- LiftField says how high cars and vehicles are drawn meanwhile. If the player looking
-- is a commander on foot inside it, this is also what holds them up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local LiftField = require(script.Parent.LiftField)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

type Rock = { part: BasePart, foot: Vector3, distance: number, seed: number, spin: Vector3 }
type Hoop = { parts: { BasePart }, offset: number }

local LiftVisual = {}

local combat = Config.Combat
local WHITE = Color3.new(1, 1, 1)
local DUST = Color3.fromRGB(196, 196, 206)
-- assets/sky/sea_sky.py
local STREAKS = "rbxassetid://111704995833487"
local HOOP_PIECES = 20
local HOOP_SECONDS = 0.95
local HOOP_RISE = 74
local ROCKS = { "MoonBoulder", "MoonSlab" }
-- How fast somebody in the air can swim for the edge, and how hard they are held at
-- their height.
local SWIM_SPEED = 13
local HOLD = 7
local localPlayer = Players.LocalPlayer
local random = Random.new()

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function piece(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function groundUnder(position: Vector3): Vector3
	local hit =
		workspace:Raycast(position + Vector3.new(0, 30, 0), Vector3.new(0, -90, 0), groundParams)
	return if hit then hit.Position else position
end

local function rocks(folder: Folder, foot: Vector3, count: number): { Rock }
	local list = {} :: { Rock }
	for index = 1, count do
		-- Spread evenly, and never two in one place.
		local distance = 20 + (combat.LiftRadius - 26) * math.sqrt(index / count)
		local turn = index * 2.399 + random:NextNumber(-0.2, 0.2)
		local at = groundUnder(foot + Vector3.new(math.cos(turn), 0, math.sin(turn)) * distance)
		local size = random:NextNumber(0.13, 0.3) * (if index % 4 == 0 then 1.8 else 1)
		local part = PropPieces.Place(
			ROCKS[index % 2 + 1],
			CFrame.new(at - Vector3.new(0, 4, 0)),
			folder,
			size
		)
		part.CanCollide = false
		part.CanQuery = false
		table.insert(list, {
			part = part,
			foot = at,
			distance = distance,
			seed = index * 1.7,
			spin = random:NextUnitVector() * random:NextNumber(0.5, 1.6),
		})
	end
	return list
end

local function hoops(folder: Folder, color: Color3, count: number): { Hoop }
	local list = {} :: { Hoop }
	for index = 1, count do
		local parts = {} :: { BasePart }
		for _ = 1, HOOP_PIECES do
			table.insert(parts, piece("Hoop", Vector3.one, color, folder))
		end
		table.insert(list, { parts = parts, offset = index / count })
	end
	return list
end

local moveParts = {} :: { BasePart }
local moveFrames = {} :: { CFrame }

-- Each ring starts as wide as the field and draws in as it climbs.
local function stepHoop(hoop: Hoop, foot: Vector3, elapsed: number, strength: number)
	local along = (elapsed / HOOP_SECONDS + hoop.offset) % 1
	local out = combat.LiftRadius * (0.98 - 0.3 * along)
	local height = 1 + HOOP_RISE * along ^ 1.4
	local length = out * math.pi * 2 / #hoop.parts * 1.03
	local clear = 1 - strength * 0.75 * math.sin(math.pi * math.min(1, along * 1.02)) ^ 0.7
	for index, part in hoop.parts do
		part.Size = Vector3.new(length, 1.1 * (1 - 0.5 * along), 0.6)
		part.Transparency = clear
		table.insert(moveParts, part)
		table.insert(
			moveFrames,
			CFrame.new(foot + Vector3.new(0, height, 0))
				* CFrame.Angles(0, index / #hoop.parts * math.pi * 2 + along * 0.8, 0)
				* CFrame.new(0, 0, -out)
		)
	end
end

-- The light the kaiju stands in, streaming upward.
local function column(folder: Folder, foot: Vector3, color: Color3): { Beam }
	local anchor = piece("Column", Vector3.one, color, folder)
	anchor.CFrame = CFrame.new(foot)
	local beams = {} :: { Beam }
	for index, shape in { { 96, 150, 1.1 }, { 40, 70, 1.9 } } do
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		high.Position = Vector3.new(0, 150, 0)
		low.Parent, high.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.Width0, beam.Width1 = shape[1], shape[2]
		beam.Texture = STREAKS
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = shape[3]
		beam.Color = ColorSequence.new(color:Lerp(WHITE, if index == 1 then 0.2 else 0.6))
		beam.LightEmission = 0.9
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = anchor
		table.insert(beams, beam)
	end
	return beams
end

local function showColumn(beams: { Beam }, strength: number)
	for index, beam in beams do
		local clear = 1 - strength * (if index == 1 then 0.45 else 0.6)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, clear),
			NumberSequenceKeypoint.new(0.5, 1 - (1 - clear) * 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Holds a commander on foot at the height everything else is. They can swim for the
-- edge, and the server's own blow throws them when it comes down.
local function carry(field: LiftField.Field, elapsed: number, floor: number?): number?
	if
		localPlayer:GetAttribute(PlayerRole.Attribute) ~= PlayerRole.Human
		or not VehicleContract.IsOnFoot(localPlayer)
	then
		return floor
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or root.Anchored
		or not humanoid
		or humanoid.Health <= 0
		or character:GetAttribute(LaunchRules.TumbleAttribute) ~= nil
	then
		return floor
	end
	local offset = root.Position - field.center
	local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if distance >= combat.LiftRadius or math.abs(offset.Y) > combat.LiftRadius then
		return nil
	end
	local stood = floor or root.Position.Y
	if elapsed < combat.LiftWindupSeconds then
		return stood
	end
	local wanted = stood + LiftRules.Height(elapsed, distance, 1)
	local swim = humanoid.MoveDirection * SWIM_SPEED
	-- Never pulled down through somebody already higher up, on a roof or a jetpack.
	local rise = if LiftRules.IsDropping(elapsed)
		then -130
		else math.max(-4, (wanted - root.Position.Y) * HOLD)
	root.AssemblyLinearVelocity = Vector3.new(swim.X, rise, swim.Z)
	return stood
end

local function slam(character: Model, foot: Vector3, accent: Color3, reduced: boolean)
	Sfx.Play("LiftDrop", foot)
	CameraShake.AddAt(foot, 1, 700)
	CombatVisuals.Flash(foot + Vector3.new(0, 6, 0), accent:Lerp(WHITE, 0.6), 24)
	CombatVisuals.Shockring(foot + Vector3.new(0, 2, 0), combat.LiftRadius, accent)
	CombatVisuals.Shockring(
		foot + Vector3.new(0, 4, 0),
		combat.LiftRadius * 0.6,
		accent:Lerp(WHITE, 0.6)
	)
	DustPool.Burst(CFrame.new(foot + Vector3.new(0, 2, 0)), {
		count = if reduced then 14 else 40,
		size = 22,
		speed = 60,
		lifetime = 2.4,
		color = DUST,
		area = Vector3.new(120, 2, 120),
		spread = 80,
		opacity = 0.6,
	})
	local level = KaijuForm.Level(character)
	for index = 1, if reduced then 0 else level * 2 do
		local heading = index / (level * 2) * math.pi * 2
		CombatVisuals.Surge(
			character,
			foot + Vector3.new(math.cos(heading), 0, math.sin(heading)) * combat.LiftRadius * 0.7,
			50 + 26 * level,
			4 + level * 1.5
		)
	end
end

-- `center` is the middle of the kaiju that does it.
function LiftVisual.Play(character: Model, center: Vector3)
	local accent = KaijuForm.Of(character).accent
	local reduced = localPlayer:GetAttribute("ReducedEffects") == true
	local field = LiftField.Begin(character, center)
	local foot = groundUnder(center - Vector3.new(0, 24, 0))
	local folder = Instance.new("Folder")
	folder.Name = "Lift"
	folder.Parent = workspace

	local across = combat.LiftRadius * 2
	local disc = piece("Reach", Vector3.new(0.5, across, across), accent, folder)
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = CFrame.new(foot + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local beams = column(folder, foot, accent)
	local stones = rocks(folder, foot, if reduced then 10 else 28)
	local rings = hoops(folder, accent:Lerp(WHITE, 0.35), if reduced then 1 else 3)
	Sfx.Play("LiftUp", center)

	local dustAt, shown = 0, -1
	local floor: number? = nil
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function()
		local elapsed = LiftField.Elapsed(field)
		if not elapsed then
			connection:Disconnect()
			if not field.cancelled then
				slam(character, foot, accent, reduced)
			end
			folder:Destroy()
			return
		end
		local strength = math.clamp(elapsed / combat.LiftWindupSeconds, 0, 1)
			* (if LiftRules.IsDropping(elapsed) then 0.4 else 1)
		if strength ~= shown then
			shown = strength
			disc.Transparency = 1 - 0.09 * strength
			showColumn(beams, strength)
		end
		table.clear(moveParts)
		table.clear(moveFrames)
		for _, hoop in rings do
			stepHoop(hoop, foot, elapsed, strength)
		end
		for _, rock in stones do
			-- They tremble in the ground before they go.
			local height = LiftRules.Height(elapsed, rock.distance, rock.seed)
			local turn = rock.spin * math.max(0, elapsed - combat.LiftWindupSeconds)
			local loose = if height <= 0 then math.sin(elapsed * 60 + rock.seed) * 0.3 else 0
			table.insert(moveParts, rock.part)
			table.insert(
				moveFrames,
				CFrame.new(rock.foot + Vector3.new(0, height * 1.25 - 1 + strength + loose, 0))
					* CFrame.Angles(turn.X, turn.Y + rock.seed, turn.Z)
			)
		end
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		floor = carry(field, elapsed, floor)
		if elapsed - dustAt > 0.2 and not LiftRules.IsDropping(elapsed) then
			dustAt = elapsed
			CameraShake.AddAt(foot, 0.12, 400)
			-- Dust that goes straight up and does not come back.
			DustPool.Burst(CFrame.new(foot + Vector3.new(0, 2, 0)), {
				count = if reduced then 3 else 9,
				size = 9,
				speed = 16,
				lifetime = 1.6,
				color = DUST,
				area = Vector3.new(130, 2, 130),
				spread = 8,
				opacity = 0.4,
				acceleration = Vector3.new(0, 14, 0),
			})
		end
	end)
end

return table.freeze(LiftVisual)
