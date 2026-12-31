--!strict

-- The rest of a METEOR SHOWER (RoundTwist): shooting stars high over the horizon, all
-- going the same way as the rocks that land. They are only a picture. What falls on the
-- ground is SupplyDropController's.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MeteorStreaks = {}

local rgb = Color3.fromRGB
local AWAY = 950
-- Up from the horizon, and round from where the player is looking.
local UP_LOW, UP_HIGH = math.rad(20), math.rad(46)
local ROUND = math.rad(62)
-- Down and across, like the rocks.
local WAY = Vector3.new(-330, -420, -190).Unit
local SPEED = 620
local WIDE = 9
local LIFE_LOW, LIFE_HIGH = 0.8, 1.5
local TAIL_SECONDS = 0.7
local WAIT_LOW, WAIT_HIGH = 0.35, 1.8
-- With reduced effects there are this many times fewer.
local CALM = 4

type Streak = { part: BasePart, trail: Trail, untilTime: number }

local folder: Folder? = nil
local frames: RBXScriptConnection? = nil
local random = Random.new()

local function launch(parent: Instance): Streak?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local look = camera.CFrame.LookVector
	local round = math.atan2(look.X, -look.Z) + random:NextNumber(-ROUND, ROUND)
	local up = random:NextNumber(UP_LOW, UP_HIGH)
	local flat = math.cos(up)
	local from = camera.CFrame.Position
		+ Vector3.new(math.sin(round) * flat, math.sin(up), -math.cos(round) * flat) * AWAY
	local wide = WIDE * random:NextNumber(0.5, 1.2)

	local part = Instance.new("Part")
	part.Name = "Streak"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = rgb(255, 226, 150)
	part.Size = Vector3.one * wide
	part.Position = from
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, wide / 2, 0)
	bottom.Position = Vector3.new(0, -wide / 2, 0)
	top.Parent, bottom.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.FaceCamera = true
	trail.Lifetime = TAIL_SECONDS
	trail.LightEmission = 0.6
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(rgb(255, 214, 120), rgb(255, 96, 40))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = part
	part.Parent = parent
	return {
		part = part,
		trail = trail,
		untilTime = os.clock() + random:NextNumber(LIFE_LOW, LIFE_HIGH),
	}
end

function MeteorStreaks.Show(isFalling: boolean)
	if isFalling == (folder ~= nil) then
		return
	elseif folder then
		folder:Destroy()
		folder = nil
		if frames then
			frames:Disconnect()
			frames = nil
		end
		return
	end
	local made = Instance.new("Folder")
	made.Name = "LocalMeteors"
	made.Parent = workspace
	folder = made
	local streaks = {} :: { Streak }
	local nextAt = 0
	frames = RunService.PreRender:Connect(function(dt)
		local now = os.clock()
		if now >= nextAt then
			local calm = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
			nextAt = now + random:NextNumber(WAIT_LOW, WAIT_HIGH) * (if calm then CALM else 1)
			local streak = launch(made)
			if streak then
				table.insert(streaks, streak)
			end
		end
		for index = #streaks, 1, -1 do
			local streak = streaks[index]
			if now < streak.untilTime then
				streak.part.Position += WAY * SPEED * dt
			elseif streak.trail.Enabled then
				-- It has burnt up. The tail goes out by itself.
				streak.trail.Enabled = false
				streak.part.Transparency = 1
			elseif now > streak.untilTime + TAIL_SECONDS then
				streak.part:Destroy()
				table.remove(streaks, index)
			end
		end
	end)
end

return table.freeze(MeteorStreaks)
