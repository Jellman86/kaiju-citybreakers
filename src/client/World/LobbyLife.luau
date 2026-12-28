--!strict

-- What moves on the lobby deck: the radar turns, the siren lamp flashes, the flag flies
-- and the vents steam. The server only says which parts and how fast (LobbyContract.Life,
-- server/World/LobbyDressing). Each client moves its own copies, and only while its
-- player is standing in the lobby: nobody in a battle pays for it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)

local player = Players.LocalPlayer
local LIFE = LobbyContract.Life
-- How often it looks whether the player is in the lobby, and what has streamed in.
local LOOK_SECONDS = 0.5

type Mover = { part: BasePart, rest: CFrame, rate: number, phase: number, swing: number }

local LobbyLife = {}

-- Where each part was when it arrived, which is where the server left it.
local rests = setmetatable({} :: { [BasePart]: CFrame }, { __mode = "k" })
local turning, waving = {} :: { Mover }, {} :: { Mover }

local function number(part: BasePart, name: string): number
	local value = part:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function gather(tag: string): { Mover }
	local found = {}
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
			local rest = rests[part] or part:GetPivot()
			rests[part] = rest
			table.insert(found, {
				part = part,
				rest = rest,
				rate = number(part, LIFE.Rate),
				phase = number(part, LIFE.Phase),
				swing = number(part, LIFE.Swing),
			})
		end
	end
	return found
end

local function steam(on: boolean)
	for _, wisp in CollectionService:GetTagged(LIFE.Steam) do
		if wisp:IsA("ParticleEmitter") then
			wisp.Enabled = on
		end
	end
end

local function step()
	local now = os.clock()
	for _, mover in turning do
		mover.part:PivotTo(mover.rest * CFrame.Angles(0, now * mover.rate, 0))
	end
	-- Each strip of the flag goes from side to side a little after the one before it.
	for _, mover in waving do
		local wave = now * mover.rate - mover.phase
		mover.part:PivotTo(
			mover.rest
				* CFrame.new(0, 0, math.sin(wave) * mover.swing)
				* CFrame.Angles(0, math.cos(wave) * mover.swing * 0.6, 0)
		)
	end
end

function LobbyLife.Start()
	task.spawn(function()
		local running: RBXScriptConnection? = nil
		while true do
			local here = LobbyContract.IsInLobby(player)
			if here then
				turning, waving = gather(LIFE.Turns), gather(LIFE.Waves)
				running = running or RunService.Heartbeat:Connect(step)
			elseif running then
				running:Disconnect()
				running = nil
				turning, waving = {}, {}
			end
			steam(here)
			task.wait(LOOK_SECONDS)
		end
	end)
end

return table.freeze(LobbyLife)
