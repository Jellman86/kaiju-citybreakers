--!strict

-- Where each kaiju can be hurt. Every spot is an invisible target a little larger
-- than the glow it covers, so it can be hit with a thumb on a tablet, and it sits
-- proud of the body so the shot meets it before the hide.
-- Units are the 4x reference avatar, like the bodies themselves.
local BodyKit = require(script.Parent.BodyKit)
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
			size = Vector3.new(4.6, 10, 3.4),
			position = Vector3.new(0, -1.2, -6.6),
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
}

function WeakSpotRig.For(kindId: string): { Spot }
	return SPOTS[kindId] or {}
end

function WeakSpotRig.Attach(kindId: string, shell: Model, attach: BodyKit.Attach)
	for _, spot in WeakSpotRig.For(kindId) do
		attach(
			spot.target,
			`{WeakSpotContract.PartName}_{spot.id}`,
			spot.size,
			CFrame.new(spot.position),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic,
			"Block"
		)
		local part = shell:FindFirstChild(`{WeakSpotContract.PartName}_{spot.id}`)
		if part and part:IsA("BasePart") then
			part.Transparency = 1
			part.CastShadow = false
			part.CanQuery = true
			-- The aiming ring hangs here, on the side that faces out of the body.
			local face = Instance.new("Attachment")
			face.Name = WeakSpotContract.FaceName
			face.Position = Vector3.new(0, 0, math.sign(spot.position.Z) * part.Size.Z * 0.5)
			face.Parent = part
			part:SetAttribute(WeakSpotContract.Attribute.Id, spot.id)
			part:SetAttribute(WeakSpotContract.Attribute.Label, spot.label)
			part:SetAttribute(WeakSpotContract.Attribute.Broken, false)
		end
	end
end

return table.freeze(WeakSpotRig)
