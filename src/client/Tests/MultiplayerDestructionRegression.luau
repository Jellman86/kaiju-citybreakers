--!strict

-- Client half of the three-player Studio regression. It performs requested inputs
-- and reports observations; the server alone decides whether the run passed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StudioTestService: any = nil
if RunService:IsStudio() then
	StudioTestService = game:GetService("StudioTestService")
end

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local ActionPad = require(script.Parent.Parent.ActionPad)
local PanelState = require(script.Parent.Parent.PanelState)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local StudioTestProtocol = require(ReplicatedStorage.Shared.StudioTestProtocol)

local MultiplayerDestructionRegression = {}

-- How many pictures this window has drawn. A window that is covered up, or on a computer
-- that is locked, draws none, and what is only written when one is drawn is then not there.
local framesDrawn = 0

-- The map the requested test plays on, or nil when there is no test.
local function requestedMap(): MapRoster.Map?
	if StudioTestService == nil then
		return nil
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	local requested, mapId = StudioTestProtocol.Read(if ok then args else nil)
	return if requested then MapRoster.Get(mapId) else nil
end

local function collapsedList(): string
	local ids = {} :: { string }
	for id in CityState.GetFolder():GetAttributes() do
		table.insert(ids, id)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

-- What a check of the screen turns on, for whoever has to find out why it failed.
local function screenState(): string
	local player = Players.LocalPlayer
	local open = {} :: { string }
	for _, attribute in PanelState.Attribute do
		if player:GetAttribute(attribute) == true then
			table.insert(open, attribute)
		end
	end
	local strikes = {} :: { string }
	for _, other in Players:GetPlayers() do
		local phase = other:GetAttribute(AirstrikeRules.PlayerAttribute.Phase)
		if phase ~= nil then
			table.insert(strikes, tostring(phase))
		end
	end
	return `{framesDrawn} frames drawn, round {player:GetAttribute("RoundActive")}, `
		.. `open "{table.concat(open, ",")}", strikes "{table.concat(strikes, ",")}"`
end

local function observe(stage: string): { [string]: any }
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local visuals = workspace:FindFirstChild("LocalCityVisuals")
	local evacuation = player.PlayerGui:FindFirstChild("EvacuationMapGui")
	local panel = if evacuation then evacuation:FindFirstChild("EvacuationPanel") else nil
	local repair = if evacuation then evacuation:FindFirstChild("RepairCoreButton") else nil
	local airstrike = player.PlayerGui:FindFirstChild("AirstrikeHud")
	local message = if airstrike then airstrike:FindFirstChild("Message", true) else nil
	local choices = 0
	if panel and panel:IsA("GuiObject") and panel.Visible then
		for _, descendant in panel:GetDescendants() do
			choices += if descendant:IsA("TextButton") then 1 else 0
		end
	end
	return {
		kind = "report",
		stage = stage,
		role = tostring(player:GetAttribute("CharacterRole")),
		collapsed = collapsedList(),
		buildingsDrawn = if visuals then #visuals:GetChildren() else 0,
		cameraMax = player.CameraMaxZoomDistance,
		hasSmash = ActionPad.KeyFor("smash", false) ~= nil,
		hasFire = ActionPad.KeyFor("fire", false) ~= nil,
		evacuationChoices = choices,
		repairLabel = if repair
				and repair:IsA("TextButton")
				and repair.Visible
			then repair.Text
			else "",
		airstrike = if airstrike
				and airstrike:IsA("ScreenGui")
				and airstrike.Enabled
				and message
				and message:IsA("TextLabel")
			then message.Text
			else "",
		health = if humanoid then humanoid.Health else -1,
		framesDrawn = framesDrawn,
		screen = screenState(),
	}
end

function MultiplayerDestructionRegression.TryStart(
	abilityRequestRemote: RemoteEvent,
	remotes: Folder
)
	local map = requestedMap()
	if not map then
		return
	end
	RunService.RenderStepped:Connect(function()
		framesDrawn += 1
	end)
	task.spawn(function()
		local remoteInstance = remotes:WaitForChild(StudioTestProtocol.RemoteName, 30)
		if not remoteInstance or not remoteInstance:IsA("RemoteEvent") then
			return
		end
		local testRemote = remoteInstance :: RemoteEvent
		local sequence = 9000

		-- What this client would press in the chooser, again before every game.
		-- Nobody is at the controls of a test, and that is not to end it.
		Players.LocalPlayer:SetAttribute("StayInBattle", true)
		local wish: LobbyContract.Choice? = {
			map = map.id,
			side = "Kaiju",
			-- Only the cities that somebody commands.
			fill = "nobody",
			kaiju = map.kaiju[1],
		}
		local settings = remotes:WaitForChild("PlayerSettings") :: RemoteEvent
		task.spawn(function()
			local player = Players.LocalPlayer
			while testRemote.Parent do
				if
					wish
					and PlayerRole.IsSpectator(player)
					and not LobbyContract.IsQueued(player)
				then
					settings:FireServer({ play = wish })
				end
				task.wait(0.5)
			end
		end)

		testRemote.OnClientEvent:Connect(function(payload)
			if type(payload) ~= "table" then
				return
			end
			if payload.command == "attack" then
				for _ = 1, payload.hits do
					sequence += 1
					abilityRequestRemote:FireServer({ abilityId = "basic", sequence = sequence })
					task.wait(0.72)
				end
			elseif payload.command == "ability" then
				sequence += 1
				abilityRequestRemote:FireServer({
					abilityId = payload.abilityId,
					sequence = sequence,
					aimDirection = payload.aimDirection,
					aimPoint = payload.aimPoint,
				})
			elseif payload.command == "turret" then
				local turretAction = remotes:FindFirstChild("TurretAction")
				if turretAction and turretAction:IsA("RemoteEvent") then
					turretAction:FireServer(payload.request)
				end
			elseif payload.command == "unit" then
				local unitAction = remotes:FindFirstChild("UnitAction")
				if unitAction and unitAction:IsA("RemoteEvent") then
					unitAction:FireServer(payload.request)
				end
			elseif payload.command == "human_fire" then
				-- On a busy computer this window can be seconds behind. Nobody shoots at
				-- something that is still coming to rest in front of them.
				if payload.part then
					local last = payload.part.Position
					for _ = 1, 20 do
						task.wait(0.5)
						local now = payload.part.Position
						if (now - last).Magnitude < 1.5 then
							break
						end
						last = now
					end
				end
				for _ = 1, payload.shots do
					local character = Players.LocalPlayer.Character
					local head = character and character:FindFirstChild("Head")
					if head and head:IsA("BasePart") then
						local target = if payload.part
							then payload.part.Position
							else payload.target
						sequence += 1
						abilityRequestRemote:FireServer({
							abilityId = "humanFire",
							sequence = sequence,
							aimDirection = (target - head.Position).Unit,
						})
					end
					task.wait(0.42)
				end
			elseif payload.command == "evolve" then
				local pending =
					tostring(Players.LocalPlayer:GetAttribute("EvolutionChoicesPending"))
				local remote = remotes:FindFirstChild("EvolutionSelect")
				if remote and remote:IsA("RemoteEvent") then
					remote:FireServer({
						-- What is on offer is chance. This branch leaves its blows as they are.
						evolutionId = string.match(pending, "mob_[%w_]+")
							or string.split(pending, ",")[1],
					})
				end
			elseif payload.command == "city" then
				local cityAction = remotes:FindFirstChild("CityAction")
				if cityAction and cityAction:IsA("RemoteEvent") then
					cityAction:FireServer(payload.request)
				end
			elseif payload.command == "wish" then
				-- Without one they stay in the lobby.
				wish = payload.wish
				settings:FireServer(if wish then { play = wish } else { sitOut = true })
			elseif payload.command == "watch" then
				local watch = remotes:WaitForChild(LobbyContract.WatchRemote) :: RemoteEvent
				watch:FireServer(payload.step)
			elseif payload.command == "giveUp" then
				-- What the button in the settings does.
				wish = nil
				settings:FireServer({ leave = true })
			elseif payload.command == "leave" then
				if StudioTestService:CanLeaveTest() then
					StudioTestService:LeaveTest()
				end
			elseif payload.command == "report" then
				testRemote:FireServer(observe(payload.stage))
			end
		end)
		testRemote:FireServer({ kind = "ready" })
	end)
end

return table.freeze(MultiplayerDestructionRegression)
