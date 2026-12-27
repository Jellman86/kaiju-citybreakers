--!strict
-- Puts newly uploaded props into src/world/Props.rbxm.
--
--     lune run merge.luau Props.rbxm <pieces.txt> <set>.json [<set>.json ...]
--
-- pieces.txt holds what Studio printed after InsertService:LoadAsset, one line each:
--     <name> <mesh id>          a piece
--     SA <upload> <colour> <normal> <roughness> <metalness>    the sheets of the pieces round it
-- The .json files are the ones props.py writes. They say how big each piece is and where
-- its middle is; Blender's front is turned round to Roblox's here.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local CFrame, Vector3, Color3 = roblox.CFrame, roblox.Vector3, roblox.Color3
local Enum = roblox.Enum :: any

local all = roblox.deserializeModel(fs.readFile(process.args[1]))[1]
local lines = string.split(fs.readFile(process.args[2]), "\n")
-- A plain piece and a lit one to start from, with the settings all props share.
local plain, lit = all:FindFirstChild("StrikeSub") :: any, all:FindFirstChild("StrikeSub_Glow") :: any
local made = 0
for at = 3, #process.args do
	local set = serde.decode("json", fs.readFile(process.args[at])) :: any
	local ids, sheets = {}, nil
	-- The sheets that belong to this set are printed after its first piece.
	local held = nil
	for _, line in lines do
		local words = string.split(line, " ")
		if words[1] == "SA" then
			if held and not sheets then
				sheets = words
			end
			held = nil
		elseif set[words[1]] then
			ids[words[1]] = words[2]
			held = words[1]
		else
			held = nil
		end
	end
	assert(sheets, "no sheets for " .. process.args[at])
	for name, shape in set do
		assert(ids[name], "no mesh for " .. name)
		local old = all:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local isGlass = string.find(name, "Glass$") ~= nil
		local part = (if isGlass or not shape.sheet then lit else plain):Clone() :: any
		local size, middle = shape.size, shape.center
		part.Name = name
		part.MeshId = `rbxassetid://{ids[name]}`
		part.Size = Vector3.new(size[1], size[2], size[3])
		part.InitialSize = part.Size
		part.PivotOffset = CFrame.new(middle[1], -middle[2], middle[3], -1, 0, 0, 0, 1, 0, 0, 0, -1)
		-- What is as big as a house may be drawn simpler from far away.
		part.RenderFidelity = if math.max(size[1], size[2], size[3]) > 60
			then Enum.RenderFidelity.Automatic
			else Enum.RenderFidelity.Precise
		part.CastShadow = shape.sheet and part.RenderFidelity == Enum.RenderFidelity.Automatic
		if isGlass then
			part.Material = Enum.Material.Glass
			part.Transparency = 0.78
			part.Color = Color3.fromRGB(190, 226, 232)
		end
		local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
		if sheet then
			sheet.ColorMap, sheet.NormalMap = sheets[3], sheets[4]
			sheet.RoughnessMap, sheet.MetalnessMap = sheets[5], sheets[6]
		end
		part.Parent = all
		made += 1
	end
end
local sorted = all:GetChildren()
table.sort(sorted, function(a, b)
	return a.Name < b.Name
end)
for _, piece in sorted do
	piece.Parent = nil :: any
end
for _, piece in sorted do
	piece.Parent = all
end
fs.writeFile(process.args[1], roblox.serializeModel({ all }))
print(`{made} pieces put in, {#all:GetChildren()} in all`)
