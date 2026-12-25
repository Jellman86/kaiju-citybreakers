--!strict

-- Marks the moment a kaiju evolves, whoever plays it, so that nobody misses that
-- it has just become stronger. What it grew stays on its body; see GrowthRig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local KaijuAura = require(script.Parent.Parent.Effects.KaijuAura)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)

local LOOK_SECONDS = 0.2

local GrowthController = {}

function GrowthController.Start()
	local body: Model? = nil
	local seen = 0
	local lookedAt = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lookedAt < LOOK_SECONDS then
			return
		end
		lookedAt = now
		local character = KaijuLocator.Character()
		local growths = KaijuGrowth.List(character)
		-- A body seen for the first time may have grown long ago.
		if character and character == body and #growths > seen then
			local evolution = EconomyContract.GetEvolutionDef(growths[#growths])
			CombatVisuals.Evolve(character, if evolution then evolution.title else "Evolved")
		end
		body = character
		seen = #growths
		KaijuAura.Update(character)
	end)
end

return GrowthController
