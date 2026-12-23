--!strict

-- Reusable particle bursts for impacts, footfalls and collapsing buildings.
local DustPool = {}

local POOL_SIZE = 40
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

type Emitter = { part: Part, dust: ParticleEmitter, freeAt: number }

local pool = {} :: { Emitter }
local folder: Folder? = nil

local function ensure()
	if folder then
		return
	end
	local created = Instance.new("Folder")
	created.Name = "LocalDust"
	created.Parent = workspace
	folder = created
	for _ = 1, POOL_SIZE do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Position = Vector3.new(0, -400, 0)
		local dust = Instance.new("ParticleEmitter")
		dust.Texture = SMOKE
		dust.Enabled = false
		dust.EmissionDirection = Enum.NormalId.Top
		dust.Rotation = NumberRange.new(0, 360)
		dust.RotSpeed = NumberRange.new(-24, 24)
		dust.LightInfluence = 0.85
		dust.Drag = 1.6
		dust.Parent = part
		part.Parent = created
		table.insert(pool, { part = part, dust = dust, freeAt = 0 })
	end
end

export type Burst = {
	count: number,
	size: number,
	speed: number,
	lifetime: number,
	color: Color3,
	area: Vector3?,
	spread: number?,
	opacity: number?,
	glow: number?,
	acceleration: Vector3?,
}

function DustPool.Burst(frame: CFrame, burst: Burst)
	ensure()
	local now = os.clock()
	local chosen = pool[1]
	for _, candidate in pool do
		if candidate.freeAt <= now then
			chosen = candidate
			break
		elseif candidate.freeAt < chosen.freeAt then
			chosen = candidate
		end
	end
	chosen.freeAt = now + burst.lifetime * 1.2
	chosen.part.Size = burst.area or Vector3.one
	chosen.part.CFrame = frame
	local dust = chosen.dust
	local opaque = 1 - (burst.opacity or 0.7)
	dust.Color = ColorSequence.new(burst.color)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, burst.size * 0.35),
		NumberSequenceKeypoint.new(0.3, burst.size),
		NumberSequenceKeypoint.new(1, burst.size * 1.7),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, opaque),
		NumberSequenceKeypoint.new(0.45, opaque + (1 - opaque) * 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Speed = NumberRange.new(burst.speed * 0.5, burst.speed)
	dust.Lifetime = NumberRange.new(burst.lifetime * 0.6, burst.lifetime)
	dust.SpreadAngle = Vector2.new(burst.spread or 80, burst.spread or 80)
	dust.LightEmission = burst.glow or 0
	dust.Acceleration = burst.acceleration or Vector3.new(0, -2, 0)
	dust:Emit(burst.count)
end

return table.freeze(DustPool)
