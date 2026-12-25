--!strict

-- The shield over each core while PREPARE lasts: a dome that lights up when it turns
-- a blow away, flickers in its last seconds and bursts when it gives out. The server
-- decides what gets through; this only shows it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local BLUE = Color3.fromRGB(64, 198, 255)
-- Wide enough for a kaiju to see it is standing at the edge of something, and tall
-- enough to close over the core.
local WIDTH = 236
local SUNK = 62
local RESTING = 0.35
local STRUCK = -1.2
local STRUCK_SECONDS = 0.45
local LAST_SECONDS = 6
local BURST_SECONDS = 0.7
-- A kaiju this near when the shield is hit is the one hitting it. Its longest beam
-- reaches a little less than this.
local OWN_BLOW = 660
-- Between two looks for a core that has not been streamed in.
local LOOK_SECONDS = 1

type Dome = {
	part: Part,
	structure: Model?,
	lookedAt: number,
	hits: number,
	struckAt: number,
}

local player = Players.LocalPlayer

local CoreShieldController = {}
CoreShieldController.__index = CoreShieldController

function CoreShieldController.new(roundController: any, intelController: any)
	return setmetatable({
		_roundController = roundController,
		_intelController = intelController,
		_domes = {} :: { [string]: Dome },
		_connection = nil :: RBXScriptConnection?,
	}, CoreShieldController)
end

local function buildDome(cityId: string): Part?
	local definition = CityCoreContract.GetDefinition(cityId)
	local plan = if definition
		then WorldPlan.Get().buildingById[definition.fallbackStructureId]
		else nil
	if not plan then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = "CoreShield"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * WIDTH
	part.Position = plan.cframe.Position + Vector3.new(0, WIDTH / 2 - SUNK, 0)
	part.Material = Enum.Material.ForceField
	part.Color = BLUE
	part.Transparency = RESTING
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = Workspace
	return part
end

local function structureOf(cityId: string): Model?
	local definition = CityCoreContract.GetDefinition(cityId)
	if not definition then
		return nil
	end
	for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
		if
			tagged:IsA("Model")
			and tagged:GetAttribute(DestructibleContract.Attribute.StructureId)
				== definition.fallbackStructureId
		then
			return tagged
		end
	end
	return nil
end

local function hitsOn(structure: Model?): number
	local hits = if structure then structure:GetAttribute(CoreShield.HitsAttribute) else nil
	return if type(hits) == "number" then hits else 0
end

local function burst(part: Part)
	if player:GetAttribute("ReducedEffects") == true then
		part:Destroy()
		return
	end
	local info = TweenInfo.new(BURST_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(part, info, { Size = part.Size * 1.35, Transparency = 1 }):Play()
	task.delay(BURST_SECONDS, part.Destroy, part)
end

function CoreShieldController:_update()
	local snapshot = self._roundController:GetSnapshot()
	local now = Workspace:GetServerTimeNow()
	local left = if snapshot and snapshot.phase == "Active"
		then CoreShield.SecondsLeft(snapshot.shieldsUntil, now)
		else 0
	if left <= 0 then
		if next(self._domes) then
			local gaveOut = snapshot ~= nil and snapshot.phase == "Active"
			for _, dome in self._domes do
				if gaveOut then
					burst(dome.part)
				else
					dome.part:Destroy()
				end
			end
			table.clear(self._domes)
			if gaveOut and not PlayerRole.IsSpectator(player) then
				Sfx.Play("ShieldDown")
			end
		end
		return
	end
	for _, core in (snapshot :: any).coreSnapshots or {} do
		local dome = self._domes[core.cityId]
		if not dome then
			local part = buildDome(core.cityId)
			if not part then
				continue
			end
			local structure = structureOf(core.cityId)
			dome = {
				part = part,
				structure = structure,
				lookedAt = os.clock(),
				hits = hitsOn(structure),
				struckAt = -math.huge,
			}
			self._domes[core.cityId] = dome
		end
		local structure = dome.structure
		if
			(not structure or not structure.Parent)
			and os.clock() - dome.lookedAt > LOOK_SECONDS
		then
			-- It may not have been streamed in when the round began.
			dome.lookedAt = os.clock()
			dome.structure = structureOf(core.cityId)
			dome.hits = hitsOn(dome.structure)
		end
		local hits = hitsOn(dome.structure)
		if hits > dome.hits then
			dome.struckAt = os.clock()
			Sfx.Play("ShieldHit", dome.part.Position)
			local character = player.Character
			if
				character
				and PlayerRole.IsKaiju(player)
				and (character:GetPivot().Position - dome.part.Position).Magnitude < OWN_BLOW
			then
				self._intelController:ShieldHeld(left)
			end
		end
		dome.hits = hits
		local struck = 1 - math.clamp((os.clock() - dome.struckAt) / STRUCK_SECONDS, 0, 1)
		local flicker = if left < LAST_SECONDS then 0.3 * (0.5 + 0.5 * math.sin(now * 14)) else 0
		dome.part.Transparency = RESTING + (STRUCK - RESTING) * struck + flicker
	end
end

function CoreShieldController:Start()
	self._connection = RunService.Heartbeat:Connect(function()
		self:_update()
	end)
end

function CoreShieldController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for _, dome in self._domes do
		dome.part:Destroy()
	end
	table.clear(self._domes)
end

return CoreShieldController
