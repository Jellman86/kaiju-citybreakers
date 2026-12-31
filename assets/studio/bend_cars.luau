-- Gives every street vehicle a set of bones, so a thrown one can crumple where it
-- hits. Paste into Studio's command bar (or run through the Studio MCP) in the Edit
-- data model. `UPLOAD = true` makes one permanent Mesh asset per vehicle on the
-- account that is signed in; put the IDs it prints into PropKit's `bent` fields.
-- Source meshes: the IDs in src/shared/World/PropKit.luau, made for this project.
local AssetService = game:GetService("AssetService")
local UPLOAD = false
-- "island" for the cars of the cities on Earth, "moon" for those of the moon. Theirs need
-- their `mesh` fields filled in and MoonFactory in ReplicatedStorage.Props first.
local MAP = "moon"

local PropKit = require(game.ReplicatedStorage.Shared.World.PropKit)
local CarRules = require(game.ReplicatedStorage.Shared.CarryRules)
local CrumpleRules = require(game.ReplicatedStorage.Shared.CrumpleRules)

local function bend(definition: PropKit.Definition): (EditableMesh, number)
	local mesh = AssetService:CreateEditableMeshAsync(
		Content.fromUri(definition.mesh),
		{ FixedSize = false }
	)
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	local points = {}
	for _, vertex in mesh:GetVertices() do
		local position = mesh:GetPosition(vertex)
		points[vertex] = position
		low, high = low:Min(position), high:Max(position)
	end
	local size, middle = high - low, (low + high) / 2
	local bones = {}
	for _, joint in CrumpleRules.Joints(definition.size) do
		local position = middle + size * joint.at
		table.insert(bones, {
			position = position,
			id = mesh:AddBone({
				Name = joint.name,
				CFrame = CFrame.new(position),
				Virtual = false,
			}),
		})
	end
	local reach = CrumpleRules.Reach(size)
	for vertex, position in points do
		local near = {}
		for _, bone in bones do
			local share = math.max(1e-3, 1 - (bone.position - position).Magnitude / reach)
			table.insert(near, { id = bone.id, weight = share * share })
		end
		table.sort(near, function(a, b)
			return a.weight > b.weight
		end)
		local ids, weights, total = {}, {}, 0
		for index = 1, 4 do
			ids[index], weights[index] = near[index].id, near[index].weight
			total += near[index].weight
		end
		for index = 1, 4 do
			weights[index] /= total
		end
		mesh:SetVertexBones(vertex, ids)
		mesh:SetVertexBoneWeights(vertex, weights)
	end
	return mesh, #bones
end

local made = {}
-- The painted ones are the same mesh again.
for _, kind in if MAP == "moon" then CarRules.MoonVehicles else CarRules.CarsOn(MAP) do
	local definition = PropKit.GetDefinition(kind)
	if MAP == "moon" and not definition.standIn then
		table.insert(made, `{kind} has no mesh of its own yet`)
		continue
	end
	local mesh, count = bend(definition)
	if UPLOAD then
		local ok, result, id = pcall(function()
			return AssetService:CreateAssetAsync(mesh, Enum.AssetType.Mesh, {
				Name = `{kind} bendable`,
				Description = "Street vehicle with bones for crumpling",
			})
		end)
		table.insert(made, `{kind} {ok} {result} {id}`)
	else
		table.insert(made, `{kind} {count} bones`)
	end
	mesh:Destroy()
	task.wait()
end
return table.concat(made, "\n")
