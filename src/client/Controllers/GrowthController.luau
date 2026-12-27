--!strict

-- Marks the moment a kaiju evolves, whoever plays it, so that nobody misses that
-- it has just become stronger. What it grew stays on its body; see GrowthRig.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local EvolvePosters = require(script.Parent.Parent.EvolvePosters)
local EvolveScene = require(script.Parent.Parent.Effects.EvolveScene)
local KaijuAura = require(script.Parent.Parent.Effects.KaijuAura)
local RageAura = require(script.Parent.Parent.Effects.RageAura)
local RestGlow = require(script.Parent.Parent.Effects.RestGlow)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TreasureAura = require(script.Parent.Parent.Effects.TreasureAura)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)

local LOOK_SECONDS = 0.2
-- One further away than this has no music to it.
local HEARD_STUDS = 1200

local GrowthController = {}

function GrowthController.Start()
	local body: Model? = nil
	local seen = 0
	local lookedAt = 0
	TreasureAura.Start()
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
			local isOwn = character == Players.LocalPlayer.Character
			local camera = workspace.CurrentCamera
			if
				isOwn
				or camera
					and (character:GetPivot().Position - camera.CFrame.Position).Magnitude < HEARD_STUDS
			then
				Sfx.Moment("Evolve")
			end
			if evolution and character == Players.LocalPlayer.Character then
				EvolveScene.Play(
					character,
					evolution.title,
					evolution.stat,
					EvolvePosters.Icon(evolution.id),
					EvolvePosters.Color(evolution.id)
				)
			end
		end
		body = character
		seen = #growths
		KaijuAura.Update(character)
		RageAura.Update(character)
		RestGlow.Update(character)
		TreasureAura.Update(character)
	end)
end

return GrowthController
