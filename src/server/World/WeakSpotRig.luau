--!strict

-- Where each kaiju can be hurt. Every spot is an invisible target a little larger
-- than the glow it covers, so it can be hit with a thumb on a tablet, and it sits
-- proud of the body so the shot meets it before the hide.
-- Units are the 4x reference avatar, like the bodies themselves.
local KaijuBody = require(script.Parent.KaijuBody)
local WeakSpotContract = require(game:GetService("ReplicatedStorage").Shared.WeakSpotContract)

export type Spot = {
	id: string,
	label: string,
	target: string,
	size: Vector3,
	position: Vector3,
	-- Body pieces that go dark while the spot is broken.
	glow: { string },
}

local WeakSpotRig = {}

local SPOTS: { [string]: { Spot } } = {
	brontide = {
		{
			id = "chest",
			label = "STORM HEART",
			target = "UpperTorso",
			size = Vector3.new(4.8, 4.8, 3),
			position = Vector3.new(0, 1.1, -5.6),
			glow = { "StormHeart" },
		},
		{
			id = "back",
			label = "STORM KNOT",
			target = "UpperTorso",
			size = Vector3.new(5.8, 6.2, 3),
			position = Vector3.new(0, 4.6, 9.4),
			glow = { "StormKnot" },
		},
	},
	tecton = {
		{
			id = "chest",
			label = "FURNACE CRACK",
			target = "UpperTorso",
			-- Centred on the crack that shows below the jaw, not on the whole seam:
			-- a shot at the middle of the seam meets the head when it walks.
			size = Vector3.new(6, 8, 4),
			position = Vector3.new(0, -3.4, -7),
			glow = { "ChestHeat" },
		},
		{
			id = "back",
			label = "BACK VENT",
			target = "UpperTorso",
			size = Vector3.new(9, 6.4, 4.4),
			position = Vector3.new(0, 5.6, 9.8),
			glow = { "VentHeat" },
		},
	},
	maelgrim = {
		{
			id = "chest",
			label = "PEARL",
			target = "UpperTorso",
			size = Vector3.new(5.4, 5.4, 3.6),
			position = Vector3.new(0, -3, -6.2),
			glow = { "Pearl" },
		},
		{
			id = "back",
			label = "REEF LIGHT",
			target = "UpperTorso",
			size = Vector3.new(6.6, 6, 3.4),
			position = Vector3.new(0, 4.5, 9.4),
			glow = { "ReefLight" },
		},
	},
	perigon = {
		{
			id = "chest",
			label = "VOID HEART",
			target = "UpperTorso",
			size = Vector3.new(5.2, 5.4, 3),
			position = Vector3.new(0, 1.1, -4.2),
			glow = { "VoidHeart" },
		},
		{
			id = "back",
			label = "MOON MARK",
			target = "UpperTorso",
			size = Vector3.new(6, 6.2, 3),
			position = Vector3.new(0, 2.8, 7),
			glow = { "MoonMark" },
		},
	},
}

function WeakSpotRig.For(kindId: string): { Spot }
	return SPOTS[kindId] or {}
end

-- Whether a piece of the body is part of a weak spot.
function WeakSpotRig.IsGlow(kindId: string, name: string): boolean
	for _, spot in WeakSpotRig.For(kindId) do
		if table.find(spot.glow, name) then
			return true
		end
	end
	return false
end

-- The same bright gold on every kaiju, however far it has evolved, and on nothing else
-- of theirs: whoever has learnt it once knows where to shoot.
function WeakSpotRig.Light(shell: Instance, kindId: string)
	for _, piece in shell:GetChildren() do
		if piece:IsA("BasePart") and WeakSpotRig.IsGlow(kindId, piece.Name) then
			piece.Color = WeakSpotContract.Color
			piece.Material = Enum.Material.Neon
		end
	end
end

function WeakSpotRig.Attach(kindId: string, scale: number, fit: KaijuBody.Fit)
	for _, spot in WeakSpotRig.For(kindId) do
		local part =
			KaijuBody.Volume(`{WeakSpotContract.PartName}_{spot.id}`, spot.size * scale, true)
		-- The aiming ring hangs here, on the side that faces out of the body.
		local face = Instance.new("Attachment")
		face.Name = WeakSpotContract.FaceName
		face.Position = Vector3.new(0, 0, math.sign(spot.position.Z) * part.Size.Z * 0.5)
		face.Parent = part
		part:SetAttribute(WeakSpotContract.Attribute.Id, spot.id)
		part:SetAttribute(WeakSpotContract.Attribute.Label, spot.label)
		part:SetAttribute(WeakSpotContract.Attribute.Broken, false)
		fit(spot.target, part, CFrame.new(spot.position * scale))
	end
end

return table.freeze(WeakSpotRig)
