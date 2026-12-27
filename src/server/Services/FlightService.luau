--!strict

-- What a player's device asks for while the kaiju has them flying across the city: a way to
-- lean, and to grab hold of its back (FlightRules). Nothing here is believed. A direction is
-- cut down to size, and whether there is anything to grab is for ClimbService to say.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FlightRules = require(ReplicatedStorage.Shared.FlightRules)
local Flights = require(script.Parent.Parent.World.Flights)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Launch = require(script.Parent.Parent.World.Launch)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)

-- For trying it in Studio. On a player, set by the server: one of LaunchRules.Kinds, as if
-- the kaiju had knocked them out with it, or only hurt them.
local STUDIO_KNOCK_OUT, STUDIO_HURT = "StudioKnockOut", "StudioHurt"

local FlightService = {}
FlightService.__index = FlightService

function FlightService.new(remote: RemoteEvent, climbService: any)
	return setmetatable({
		_remote = remote,
		_climbService = climbService,
		_limiter = RateLimiter.new(),
		_connections = {} :: { RBXScriptConnection },
	}, FlightService)
end

function FlightService:_hear(player: Player, message: any)
	local character = player.Character
	if not character then
		return
	end
	if message == FlightRules.Grab then
		if self._limiter:Allow(player, "grab", FlightRules.SendSeconds) then
			self._climbService:GrabFlying(player)
		end
	elseif
		MathValidation.IsFiniteVector3(message)
		and self._limiter:Allow(player, "steer", FlightRules.LeastSeconds)
	then
		Flights.Steer(character, FlightRules.Clean(message))
	end
end

local function try(player: Player, attribute: string, damage: number)
	local kind = player:GetAttribute(attribute)
	if kind == nil then
		return
	end
	player:SetAttribute(attribute, nil)
	local character, kaiju = player.Character, KaijuLocator.Character()
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and kaiju and LaunchRules.Kinds[kind] then
		local from = kaiju:GetPivot()
		Launch.Strike(character, humanoid, damage, from.Position, kind, from.LookVector)
	end
end

function FlightService:_watchTests(player: Player)
	player:GetAttributeChangedSignal(STUDIO_KNOCK_OUT):Connect(function()
		try(player, STUDIO_KNOCK_OUT, 10000)
	end)
	player:GetAttributeChangedSignal(STUDIO_HURT):Connect(function()
		try(player, STUDIO_HURT, 1)
	end)
end

function FlightService:Start()
	table.insert(
		self._connections,
		self._remote.OnServerEvent:Connect(function(player, message)
			self:_hear(player, message)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._limiter:ClearPlayer(player)
		end)
	)
	if RunService:IsStudio() then
		table.insert(
			self._connections,
			Players.PlayerAdded:Connect(function(player)
				self:_watchTests(player)
			end)
		)
		for _, player in Players:GetPlayers() do
			self:_watchTests(player)
		end
	end
end

function FlightService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self._limiter:ClearAll()
end

return FlightService
