--!strict

-- Makes one body for each kind of hatchling and leaves them where every client can
-- copy them. All of them are models of their own (assets/blender/props). A grown one
-- is its young self, a little bigger, with a second piece drawn over it. One anchored
-- root carries the rest, so moving one is cheap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

local HatchlingBody = {}

-- A limb hangs from its own weld, for clients to swing. `at` is its hip.
type Limb = {
	prop: string,
	at: CFrame,
	move: "Leg" | "Crawl" | "Arm" | "Claw",
	-- Where in the stride it is, in half turns.
	phase: number,
	lit: boolean,
}

local function limb(prop: string, at: CFrame, move: any, phase: number, lit: boolean?): Limb
	return { prop = prop, at = at, move = move, phase = phase, lit = lit == true }
end

local function snaplingLimbs(): { Limb }
	local limbs = {} :: { Limb }
	for _, side in { 1, -1 } do
		for index, leg in { { -0.6, 18 }, { 0.7, -8 }, { 1.9, -34 } } do
			table.insert(
				limbs,
				limb(
					"SnaplingLeg",
					CFrame.new(side * 1.9, 3.6, leg[1])
						* CFrame.Angles(
							0,
							math.rad(leg[2] * side + (if side < 0 then 180 else 0)),
							0
						),
					"Crawl",
					index + (if side > 0 then 0 else 1)
				)
			)
		end
		table.insert(
			limbs,
			limb("SnaplingClaw", CFrame.new(side * 2.6, 4.2, -1.6), "Claw", side * 0.5, true)
		)
	end
	return limbs
end

-- The walkers, by the young one's id. Their origin is on the ground between the feet.
local WALKERS: { [string]: { Limb } } = {
	Zapling = {
		limb("ZaplingLeg", CFrame.new(1, 3, -0.9), "Leg", 0),
		limb("ZaplingLeg", CFrame.new(-1, 3, -0.9), "Leg", 1),
		limb("ZaplingLeg", CFrame.new(1, 3, 1.5), "Leg", 1),
		limb("ZaplingLeg", CFrame.new(-1, 3, 1.5), "Leg", 0),
	},
	Cragling = {
		limb("CraglingLeg", CFrame.new(1.3, 2.9, 0.4), "Leg", 0),
		limb("CraglingLeg", CFrame.new(-1.3, 2.9, 0.4), "Leg", 1),
		limb("CraglingArm", CFrame.new(3.2, 6.6, -0.2), "Arm", 1, true),
		limb("CraglingArm", CFrame.new(-3.2, 6.6, -0.2), "Arm", 0, true),
	},
	Snapling = snaplingLimbs(),
	Greyling = {
		limb("GreylingLeg", CFrame.new(0.6, 3.4, 0), "Leg", 0),
		limb("GreylingLeg", CFrame.new(-0.6, 3.4, 0), "Leg", 1),
		limb("GreylingArm", CFrame.new(0.95, 5.2, 0), "Arm", 1),
		limb("GreylingArm", CFrame.new(-0.95, 5.2, 0), "Arm", 0),
	},
}

local function folder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(BroodContract.BodiesName)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = BroodContract.BodiesName
	created.Parent = ReplicatedStorage
	return created
end

local function finish(model: Model, root: BasePart, mob: BroodContract.Mob, drop: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CastShadow = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if part ~= root then
				local weld = Instance.new("Weld")
				weld.Part0 = root
				weld.Part1 = part
				weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
				weld.Parent = part
				part.Massless = true
				part.Anchored = false
			end
		end
	end
	root.Transparency = 1
	root.Anchored = true
	model.PrimaryPart = root
	-- How far its soles are below the root.
	model:SetAttribute("SoleDrop", drop)
	model.Name = mob.id
	model.Parent = folder()
end

local function lerpWhite(color: Color3, share: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), share)
end

local function walker(model: Model, kind: string, glow: Color3, scale: number)
	PropPieces.PlaceLit(kind, CFrame.identity, model, glow, scale)
	for _, piece in WALKERS[kind] do
		local hip = piece.at.Rotation + piece.at.Position * scale
		local parts = if piece.lit
			then { PropPieces.PlaceLit(piece.prop, hip, model, glow, scale) }
			else { PropPieces.Place(piece.prop, hip, model, scale) }
		for _, part in parts do
			part.Name = "Limb"
			part:SetAttribute(BroodContract.LimbAttribute.Hip, hip)
			part:SetAttribute(BroodContract.LimbAttribute.Move, piece.move)
			part:SetAttribute(BroodContract.LimbAttribute.Phase, piece.phase)
		end
	end
end

-- A small storm on broad wings.
local function stormwing(model: Model, accent: Color3, scale: number)
	local glow = accent
	PropPieces.PlaceLit("Stormwing", CFrame.identity, model, glow, scale)
	for _, side in { "Left", "Right" } do
		for _, piece in
			{ PropPieces.PlaceLit(`StormwingWing{side}`, CFrame.identity, model, glow, scale) }
		do
			piece.Name = `Wing{side}`
		end
	end
end

-- What flies out of a sky nest, whoever woke it. Clients give it that kaiju's colour.
local function razorwing(model: Model, scale: number)
	local glow = Color3.new(1, 1, 1)
	PropPieces.PlaceLit("Razorwing", CFrame.identity, model, glow, scale)
	for _, side in { "Left", "Right" } do
		for _, piece in
			{ PropPieces.PlaceLit(`RazorwingWing{side}`, CFrame.identity, model, glow, scale) }
		do
			piece.Name = `Wing{side}`
		end
	end
end

-- A ray that glows from below, with a lit sting at the end of its tail.
local function rayling(model: Model, accent: Color3, scale: number)
	local shine = lerpWhite(accent, 0.35)
	local function tint(piece: BasePart, name: string)
		piece.Name = name
		local sheet = piece:FindFirstChildOfClass("SurfaceAppearance")
		if sheet then
			sheet.Color = shine
		end
	end
	tint(PropPieces.Place("Ray", CFrame.identity, model, scale), "Ray")
	for _, side in { "Left", "Right" } do
		tint(PropPieces.Place(`RayWing{side}`, CFrame.identity, model, scale), `Wing{side}`)
	end
	for _, light in
		{ { Vector3.new(0, -0.7, -0.6), 1.7 }, { Vector3.new(0, 0.1, 8), 1.1 } } :: { { any } }
	do
		local glow = Instance.new("Part")
		glow.Name = "Glow"
		glow.Shape = Enum.PartType.Ball
		glow.Size = Vector3.one * light[2] * scale
		glow.Position = light[1] * scale
		glow.Color = accent
		glow.Material = Enum.Material.Neon
		glow.Parent = model
	end
end

-- A boulder with a temper: broken rock over a hot middle that shows at the joins.
local function rumbler(model: Model, accent: Color3, scale: number)
	PropPieces.Place("Rumbler", CFrame.identity, model, scale)
	local heat = Instance.new("Part")
	heat.Name = "Heat"
	heat.Shape = Enum.PartType.Ball
	heat.Size = Vector3.one * 5 * scale
	heat.Color = accent
	heat.Material = Enum.Material.Neon
	heat.Parent = model
end

local function make(mob: BroodContract.Mob, accent: Color3)
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Parent = model
	-- A piece of a Splitstone is a small Rumbler.
	local kind = mob.elderOf or (if mob.id == "Pebblet" then "Rumbler" else mob.id)
	local scale = mob.bodyHeight / BroodContract.GetMob(kind).bodyHeight
	if WALKERS[kind] then
		walker(model, kind, accent, scale)
	elseif kind == "Rumbler" then
		rumbler(model, accent, scale)
	elseif kind == "Razorwing" then
		razorwing(model, scale)
	elseif kind == "Rayling" then
		rayling(model, accent, scale)
	elseif kind == "Gloamling" then
		-- One great eye with a few long threads under it.
		PropPieces.PlaceLit(kind, CFrame.identity, model, accent, scale)
	else
		stormwing(model, accent, scale)
	end
	if mob.elderOf then
		local prop = if kind == "Rayling" then "RayElder" else `{kind}Elder`
		PropPieces.PlaceLit(prop, CFrame.identity, model, accent, scale)
	end
	finish(model, root, mob, if WALKERS[kind] then 0 else mob.size.Y / 2)
end

-- One body for each kind of hatchling, in its kaiju's colour.
function HatchlingBody.PublishAll()
	for _, kind in KaijuRoster.Order do
		for _, mob in BroodContract.KindsOf(kind.id) do
			make(mob, kind.accent)
		end
	end
	-- `Place` stops the server for a model that is missing. A round is worth more than a nest.
	if PropPieces.Has("Razorwing") then
		make(BroodContract.Razorwing, Color3.new(1, 1, 1))
	else
		warn("The sky nest's models are missing")
	end
end

return table.freeze(HatchlingBody)
