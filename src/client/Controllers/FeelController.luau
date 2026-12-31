--!strict

-- What happens to this player, and to everybody at once, in the ears and in the hands: being
-- hit, a core going, and the end of it. Whatever somebody does themselves is played where it
-- is done. It only listens; nothing here is looked at every frame.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local ControlMode = require(script.Parent.Parent.ControlMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local RumbleRules = require(ReplicatedStorage.Shared.RumbleRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local player = Players.LocalPlayer

-- How far off a core going and a kaiju going down for good can be felt.
local CORE_FELT = 1600
local KAIJU_FELT = 1500
-- After the big noise, so that winning is a thing of its own.
local WON_AFTER = 1.2
-- The body of a vehicle can come a moment after the word that it is theirs.
local LOOK_AGAIN = { 0.3, 1, 2 }

local FeelController = {}

local wounds: RumbleRules.Wounds = { lost = 0, at = 0 }

-- Down by this share of all it has.
local function hurt(share: number)
	if share <= 0 or player:GetAttribute("RoundActive") ~= true then
		return
	end
	local isKaiju = PlayerRole.IsKaiju(player)
	local how = RumbleRules.Wound(wounds, share, isKaiju, os.clock())
	if not how then
		return
	end
	local loud = if how == "HurtBadly" then 1.2 else 0.7
	if isKaiju then
		local character = player.Character
		Sfx.Play("KaijuHurt", if character then character:GetPivot().Position else nil, loud)
	else
		Sfx.Play("Hurt", nil, loud)
	end
	Rumble.Play(how)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local before, most = humanoid.Health, humanoid.MaxHealth
	humanoid.HealthChanged:Connect(function(health)
		-- A new form has another measure, which is no blow.
		if humanoid.MaxHealth == most and humanoid.MaxHealth > 0 then
			hurt((before - health) / humanoid.MaxHealth)
		end
		before, most = health, humanoid.MaxHealth
	end)
end

-- Whatever they are sitting in: a gun or a vehicle, and what its health is called.
local function ridden(): (Instance?, string, string)
	local mode, id = ControlMode.Get()
	if mode == "Turret" then
		local attribute = TurretContract.Attribute
		for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
			if gun:GetAttribute(attribute.Id) == id then
				return gun, attribute.Health, attribute.MaxHealth
			end
		end
	elseif mode ~= "OnFoot" then
		local attribute = VehicleContract.Attribute
		for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
			if vehicle:GetAttribute(attribute.DriverUserId) == player.UserId then
				return vehicle, attribute.Health, attribute.MaxHealth
			end
		end
	end
	return nil, "", ""
end

local function watchRide()
	local connection: RBXScriptConnection? = nil
	local run = 0
	local function look(): boolean
		local model, health, most = ridden()
		if not model then
			return false
		end
		local before = tonumber(model:GetAttribute(health)) or 0
		connection = model:GetAttributeChangedSignal(health):Connect(function()
			local now = tonumber(model:GetAttribute(health)) or 0
			hurt((before - now) / math.max(1, tonumber(model:GetAttribute(most)) or 1))
			before = now
		end)
		return true
	end
	ControlMode.OnChanged(function()
		run += 1
		local mine = run
		if connection then
			connection:Disconnect()
			connection = nil
		end
		if ControlMode.Get() == "OnFoot" or look() then
			return
		end
		for _, seconds in LOOK_AGAIN do
			task.delay(seconds, function()
				if mine == run and not connection then
					look()
				end
			end)
		end
	end)
end

function FeelController.Start(roundController: any)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	player.CharacterAdded:Connect(watchCharacter)
	watchRide()

	local phase = ""
	local fallen: { [string]: boolean } = {}
	roundController:OnChanged(function(snapshot: any)
		local before, gone = phase, {} :: { [string]: boolean }
		phase = snapshot.phase
		for _, core in snapshot.coreSnapshots or {} do
			if core.state ~= "Destroyed" then
				continue
			end
			gone[core.cityId] = true
			-- Not what had gone already when they came in. Its sound is AudioController's.
			if before == "Active" and not fallen[core.cityId] then
				CameraShake.AddAt(core.position, 1, CORE_FELT)
				-- It is over for whoever lived there, and it is what the kaiju came for.
				if
					PlayerRole.IsKaiju(player)
					or core.cityId == player:GetAttribute("AssignedCityId")
				then
					Rumble.Play("CoreBreak")
				end
			end
		end
		fallen = gone
		if before ~= "Active" or phase ~= "Results" then
			return
		end
		local kaiju = KaijuLocator.Character()
		if snapshot.finish and snapshot.finish.side == "Kaiju" and kaiju then
			local at = kaiju:GetPivot().Position
			Sfx.Play("KaijuDown", at)
			CameraShake.AddAt(at, 1, KAIJU_FELT, "Floored")
		end
		local side = if snapshot.card then snapshot.card.side else nil
		local winner = snapshot.winnerTeam
		if side and winner and winner ~= "None" and (side == "Kaiju") == (winner == "Kaiju") then
			task.delay(WON_AFTER, Rumble.Play, "Won")
		end
	end)
end

return table.freeze(FeelController)
