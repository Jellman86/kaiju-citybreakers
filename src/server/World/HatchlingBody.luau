--!strict

-- Makes the bodies of the hatchlings and leaves them where every client can copy
-- them: the walkers are their kaiju shrunk down, the fliers and rollers are models of
-- their own. One anchored root carries the rest, so moving one is cheap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

local HatchlingBody = {}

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

local function finish(model: Model, root: BasePart, mobId: string, drop: number)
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
	model.Name = mobId
	model.Parent = folder()
end

local function assemble(mob: BroodContract.Mob, build: (model: Model) -> ())
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Parent = model
	build(model)
	finish(model, root, mob.id, mob.size.Y / 2)
end

local function shrink(mob: BroodContract.Mob, statue: Model)
	local root = statue:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local _, size = statue:GetBoundingBox()
	statue:ScaleTo(statue:GetScale() * mob.bodyHeight / math.max(size.Y, 1))
	local box, scaled = statue:GetBoundingBox()
	for _, part in statue:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			-- Hidden pieces of the rig are no use to a hatchling.
			if part.Transparency >= 0.99 then
				part.Parent = nil
			end
		elseif part:IsA("LuaSourceContainer") or part:IsA("ParticleEmitter") then
			part:Destroy()
		end
	end
	finish(statue, root, mob.id, root.Position.Y - (box.Position.Y - scaled.Y / 2))
end

-- A small storm on broad wings. The wings hang from their own welds, to be flapped.
local function stormwing(mob: BroodContract.Mob, accent: Color3)
	assemble(mob, function(model)
		local bright = accent:Lerp(Color3.new(1, 1, 1), 0.25)
		PropPieces.PlaceLit("Stormwing", CFrame.identity, model, bright)
		for _, side in { "Left", "Right" } do
			for _, piece in
				{ PropPieces.PlaceLit(`StormwingWing{side}`, CFrame.identity, model, bright) }
			do
				piece.Name = `Wing{side}`
			end
		end
	end)
end

-- A boulder with a temper: broken rock over a hot middle that shows at the joins.
local function rumbler(mob: BroodContract.Mob, accent: Color3)
	assemble(mob, function(model)
		PropPieces.Place("Rumbler", CFrame.identity, model)
		local heat = Instance.new("Part")
		heat.Name = "Heat"
		heat.Shape = Enum.PartType.Ball
		heat.Size = Vector3.one * 5
		heat.Color = accent
		heat.Material = Enum.Material.Neon
		heat.Parent = model
	end)
end

-- One body for each kind of hatchling. `createStatue` stands a kaiju up to copy.
function HatchlingBody.PublishAll(createStatue: (kaijuId: string) -> Model?)
	for _, kind in KaijuRoster.Order do
		local done = {} :: { [string]: boolean }
		for _, mob in BroodContract.Pack(kind.id) do
			if done[mob.id] then
				continue
			end
			done[mob.id] = true
			if mob.move == "Roll" then
				rumbler(mob, kind.accent)
				continue
			elseif mob.move == "Fly" then
				stormwing(mob, kind.accent)
				continue
			end
			local statue = createStatue(kind.id)
			if statue then
				shrink(mob, statue)
			end
		end
	end
end

return table.freeze(HatchlingBody)
