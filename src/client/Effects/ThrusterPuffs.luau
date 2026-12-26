--!strict

-- Reaction thrusters: short puffs of cold gas from the corners of a moon vehicle, each
-- blown the opposite way to the way that corner is being pushed. The server marks the
-- corners (ThrusterMarks); how hard it is being pushed is worked out from what is drawn.
local ThrusterPuffs = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local GAS = Color3.fromRGB(236, 244, 255)
-- Studs a second each second below which a corner stays shut.
local STIR = 16
local FULL = 120
local GAP_SECONDS = 0.085
-- Something hanging still over the moon is pulled down, so it hops on small puffs.
local HOVER_GAP = 0.3
local SEEN = 420

export type Jet = {
	mark: Attachment,
	-- Where it is on the vehicle, from the root.
	at: CFrame,
	gas: ParticleEmitter?,
	readyAt: number,
}

function ThrusterPuffs.Find(root: BasePart): { Jet }
	local jets = {}
	for _, mark in root:GetChildren() do
		if mark:IsA("Attachment") and mark.Name == "Thruster" then
			table.insert(jets, { mark = mark, at = mark.CFrame, gas = nil, readyAt = 0 } :: Jet)
		end
	end
	return jets
end

local function gasFor(jet: Jet): ParticleEmitter
	local made = jet.gas
	if made then
		return made
	end
	local gas = Instance.new("ParticleEmitter")
	gas.Name = "Gas"
	gas.Texture = SMOKE
	gas.Color = ColorSequence.new(GAS)
	gas.LightEmission = 0.55
	gas.LightInfluence = 0.4
	gas.Enabled = false
	gas.EmissionDirection = Enum.NormalId.Top
	gas.Lifetime = NumberRange.new(0.16, 0.34)
	gas.Rotation = NumberRange.new(0, 360)
	-- Nothing up there slows it, so it goes out in a straight, widening cone.
	gas.Drag = 0
	gas.SpreadAngle = Vector2.new(11, 11)
	gas.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.4, 2.1),
		NumberSequenceKeypoint.new(1, 4.2),
	})
	gas.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.35, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	gas.Parent = jet.mark
	jet.gas = gas
	return gas
end

local function puff(jet: Jet, away: Vector3, strength: number)
	local gas = gasFor(jet)
	-- The nozzle points along the attachment's own up axis.
	local side = if math.abs(away.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = away:Cross(side).Unit
	jet.mark.CFrame = CFrame.fromMatrix(jet.at.Position, right, away)
	gas.Speed = NumberRange.new(18 + 26 * strength, 26 + 40 * strength)
	gas:Emit(if strength > 0.5 then 3 else 2)
end

-- `push` is how it is being sped up and `turn` how its turning is, both in its own
-- directions. `hovers` is whether it hangs over the ground by its own effort.
function ThrusterPuffs.Step(
	jets: { Jet },
	push: Vector3,
	turn: number,
	hovers: boolean,
	distance: number,
	now: number
)
	if distance > SEEN then
		return
	end
	for index, jet in jets do
		if now < jet.readyAt then
			continue
		end
		local force = push + Vector3.new(0, turn, 0):Cross(jet.at.Position)
		local size = force.Magnitude
		if size > STIR then
			jet.readyAt = now + GAP_SECONDS
			puff(jet, -force.Unit, math.min(1, size / FULL))
		elseif hovers then
			jet.readyAt = now + HOVER_GAP * (1 + (index * 0.37) % 1)
			puff(jet, -Vector3.yAxis, 0.12)
		end
	end
end

return table.freeze(ThrusterPuffs)
