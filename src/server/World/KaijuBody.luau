--!strict

-- The visible kaiju: one sculpted mesh per limb, plus the neon pieces that go out
-- when a weak spot breaks. The meshes and their texture sheets are made by the
-- scripts in assets/blender/kaiju. Units are the 4x reference avatar.
local ServerStorage = game:GetService("ServerStorage")

export type Fit = (limb: string, part: BasePart, offset: CFrame) -> ()
export type Volume = { limb: string, size: Vector3, position: Vector3 }

local KaijuBody = {}

-- Roblox's importer turned every mesh half a circle about its own middle.
local IMPORT_TURN = CFrame.Angles(0, math.pi, 0)
-- On the pieces that are nothing but light: eyes, lures and weak spots.
KaijuBody.LightAttribute = "KaijuLight"

-- What a shot can hit. Meshes answer no raycasts: these follow the same shape and
-- cost next to nothing. Arms and legs are written for the right side.
type Hits = { center: { Volume }, right: { Volume } }
local v3 = Vector3.new
local HITS: { [string]: Hits } = {
	Brontide = {
		center = {
			{ limb = "UpperTorso", size = v3(12, 11, 8), position = v3(0, 0.6, 0) },
			{ limb = "UpperTorso", size = v3(18, 9, 8), position = v3(0, 5.5, 3.4) },
			{ limb = "LowerTorso", size = v3(9.5, 8, 7.6), position = v3(0, 0, 0.2) },
			{ limb = "LowerTorso", size = v3(3.4, 6, 8), position = v3(0, -3, 8.6) },
			{ limb = "HeadAimPivot", size = v3(7, 6, 7), position = v3(0, 0.9, -1) },
			{ limb = "HeadAimPivot", size = v3(4.8, 4.6, 5.4), position = v3(0, -0.6, -6.6) },
		},
		right = {
			{ limb = "UpperArm", size = v3(5.8, 8, 5.8), position = v3(0.6, 0.4, 0) },
			{ limb = "LowerArm", size = v3(6.4, 7.4, 6.2), position = v3(0.6, -0.2, 0) },
			{ limb = "Hand", size = v3(5, 5, 5), position = v3(0.3, -1.4, -1) },
			{ limb = "UpperLeg", size = v3(6, 9, 7), position = v3(0.5, 0.3, 0) },
			{ limb = "LowerLeg", size = v3(5.2, 7.4, 6), position = v3(0.4, 0, 0) },
			{ limb = "Foot", size = v3(6.4, 3.4, 8.6), position = v3(0.5, 0, -1.4) },
		},
	},
	Tecton = {
		center = {
			{ limb = "UpperTorso", size = v3(14, 11, 10), position = v3(0, 0, -0.6) },
			{ limb = "UpperTorso", size = v3(22, 9, 12), position = v3(0, 4, 1.6) },
			{ limb = "UpperTorso", size = v3(14, 8, 12), position = v3(0, 11.4, 3.4) },
			{ limb = "LowerTorso", size = v3(12, 8, 9.6), position = v3(0, -0.2, 0.2) },
			{ limb = "HeadAimPivot", size = v3(9, 6.6, 10), position = v3(0, -1.7, -7.4) },
		},
		right = {
			{ limb = "UpperArm", size = v3(7.4, 9.4, 7.6), position = v3(2.6, -0.4, -0.4) },
			{ limb = "LowerArm", size = v3(9.4, 12, 9.4), position = v3(3.4, -2.6, -1) },
			{ limb = "Hand", size = v3(9.4, 6.4, 10), position = v3(3.2, -4.6, -1.8) },
			{ limb = "UpperLeg", size = v3(8, 9, 8.6), position = v3(1.2, 0.2, 0) },
			{ limb = "LowerLeg", size = v3(7.6, 8.2, 8), position = v3(1.2, 0.2, 0) },
			{ limb = "Foot", size = v3(8.6, 4, 10), position = v3(1.2, 0, -1) },
		},
	},
	-- The fins on its shoulders are for show: a shot goes through them.
	Maelgrim = {
		center = {
			{ limb = "UpperTorso", size = v3(13, 12, 9), position = v3(0, 0, -0.6) },
			{ limb = "UpperTorso", size = v3(17, 13, 7), position = v3(0, 3.6, 4.8) },
			{ limb = "LowerTorso", size = v3(10.6, 8, 8.6), position = v3(0, 0, 0.2) },
			{ limb = "LowerTorso", size = v3(4.6, 6, 11), position = v3(0, -3.4, 9.6) },
			{ limb = "HeadAimPivot", size = v3(12, 9.4, 9.6), position = v3(0, -0.6, -4) },
		},
		right = {
			{ limb = "UpperArm", size = v3(6.4, 8.6, 6.4), position = v3(1, 0.4, 0) },
			{ limb = "LowerArm", size = v3(7.2, 10, 7.6), position = v3(1, 0.4, 0.6) },
			{ limb = "Hand", size = v3(6.6, 6.4, 6.4), position = v3(0, -1.8, -1) },
			{ limb = "UpperLeg", size = v3(7, 9, 7.6), position = v3(1, 0.3, 0) },
			{ limb = "LowerLeg", size = v3(6, 8.4, 7), position = v3(0.6, 0, 0) },
			{ limb = "Foot", size = v3(7, 3.6, 9.4), position = v3(0.7, 0, -1.6) },
		},
	},
	-- All bone: the body is narrow, and what there is most of to hit is skull.
	Perigon = {
		center = {
			{ limb = "UpperTorso", size = v3(10, 12.6, 7), position = v3(0, 0.2, 0.8) },
			{ limb = "UpperTorso", size = v3(13, 5.4, 6.6), position = v3(0, 5.2, 2.2) },
			{ limb = "LowerTorso", size = v3(7, 7.6, 6), position = v3(0, 0.4, 0.5) },
			{ limb = "HeadAimPivot", size = v3(9, 10, 7.6), position = v3(0, 3.4, -2.4) },
			{ limb = "HeadAimPivot", size = v3(9.4, 9.4, 10), position = v3(0, 7.8, 5.6) },
		},
		right = {
			{ limb = "UpperArm", size = v3(3.4, 6.6, 3.8), position = v3(-0.6, 0.2, 0.4) },
			{ limb = "LowerArm", size = v3(3.8, 8.6, 3.6), position = v3(0, -2, 0.5) },
			{ limb = "Hand", size = v3(4.6, 7.6, 3.6), position = v3(-0.6, -4.8, -0.6) },
			{ limb = "UpperLeg", size = v3(4.2, 7.6, 4.2), position = v3(0, 0.2, -0.2) },
			{ limb = "LowerLeg", size = v3(4, 6.6, 4.4), position = v3(0, -0.3, -0.2) },
			{ limb = "Foot", size = v3(5, 3.8, 10), position = v3(0.4, 0.4, -1.4) },
		},
	},
}
-- Where the beam leaves the mouth; the client looks for this part by name.
local MUZZLES: { [string]: Volume } = {
	Brontide = { limb = "HeadAimPivot", size = v3(2, 1, 5), position = v3(0, -0.6, -6.6) },
	Tecton = { limb = "HeadAimPivot", size = v3(2, 1, 4), position = v3(0, -3.6, -10.6) },
	Maelgrim = { limb = "HeadAimPivot", size = v3(2, 1, 4), position = v3(0, -1.6, -8.4) },
	Perigon = { limb = "HeadAimPivot", size = v3(2, 1, 4), position = v3(0, 0.4, -5.6) },
}
-- Which half of the texture sheets a limb is painted on.
local UPPER = { UpperTorso = true, Head = true }

function KaijuBody.Volume(name: string, size: Vector3, canQuery: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.CastShadow = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = canQuery
	part.Massless = true
	return part
end

-- Calls `fit` with every piece of the body, sized for `scale`, and where it goes
-- on its limb.
function KaijuBody.Attach(kindName: string, scale: number, fit: Fit)
	local kit = ServerStorage:WaitForChild("KaijuKit")
	local meshes = kit:WaitForChild("Meshes"):WaitForChild(kindName)
	local sheets = kit:WaitForChild("Sheets")
	for _, limb in meshes:GetChildren() do
		local target = if limb.Name == "Head" then "HeadAimPivot" else limb.Name
		for _, source in limb:GetChildren() do
			if not source:IsA("MeshPart") then
				continue
			end
			local part = source:Clone()
			local center = -source.PivotOffset.Position
			part.PivotOffset = CFrame.identity
			part.Size = source.Size * scale
			if source.Name == "Body" then
				local sheet = sheets:WaitForChild(
					`{kindName}_{if UPPER[limb.Name] then "Upper" else "Lower"}`
				)
				local appearance = sheet:Clone() :: SurfaceAppearance
				appearance.Name = "Hide"
				appearance.Parent = part
			else
				part.CastShadow = false
				part:SetAttribute(KaijuBody.LightAttribute, true)
			end
			fit(target, part, CFrame.new(center * scale) * IMPORT_TURN)
		end
	end

	local function volume(
		name: string,
		limb: string,
		box: Volume,
		mirror: number,
		canQuery: boolean
	)
		fit(
			limb,
			KaijuBody.Volume(name, box.size * scale, canQuery),
			CFrame.new(box.position * v3(mirror, 1, 1) * scale)
		)
	end
	local hits = HITS[kindName]
	for _, box in hits.center do
		volume("Flesh", box.limb, box, 1, true)
	end
	for _, box in hits.right do
		volume("Flesh", `Right{box.limb}`, box, 1, true)
		volume("Flesh", `Left{box.limb}`, box, -1, true)
	end
	local muzzle = MUZZLES[kindName]
	volume("Muzzle", muzzle.limb, muzzle, 1, false)
end

return table.freeze(KaijuBody)
