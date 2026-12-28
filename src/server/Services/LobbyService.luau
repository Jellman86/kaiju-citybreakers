--!strict

-- The lobby deck: puts it in the sky, stands the kaiju on their plinths, and lifts
-- back anybody who gets over the rail. What a player chooses there is sent by the
-- chooser on their own screen and checked in init.server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local LobbyDeck = require(script.Parent.Parent.World.LobbyDeck)
local LobbyDressing = require(script.Parent.Parent.World.LobbyDressing)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

-- How far below the deck somebody has to be before they are lifted back up.
local FALLEN_STUDS = 16
local FALL_CHECK_SECONDS = 1

local LobbyService = {}
LobbyService.__index = LobbyService

function LobbyService.new()
	local self = setmetatable({}, LobbyService)
	self._deck = nil :: LobbyDeck.Deck?
	self._dressing = nil :: Model?
	self._running = false
	return self
end

function LobbyService:GetSpawnPart(): BasePart?
	return if self._deck then self._deck.spawn else nil
end

function LobbyService:Start()
	local existing = workspace:FindFirstChild(LobbyContract.FolderName)
	if existing then
		existing:Destroy()
	end
	local stale = workspace:FindFirstChild(LobbyContract.DressingName)
	if stale then
		stale:Destroy()
	end
	local frame = CFrame.new(Config.Lobby.OverlookPosition)
		* CFrame.Angles(0, math.rad(Config.Lobby.OverlookYawDegrees), 0)
	local deck = LobbyDeck.Build(frame)
	self._deck = deck
	-- After the deck, so that the pad is there before the scenery.
	self._dressing = LobbyDressing.Build(frame, deck.spawn.Position, deck.pad, deck.plinths)
	self._running = true
	task.spawn(function()
		while self._running do
			self:_returnTheFallen()
			task.wait(FALL_CHECK_SECONDS)
		end
	end)
end

function LobbyService:_returnTheFallen()
	local spawnPart = self:GetSpawnPart()
	if not spawnPart then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			character
			and root
			and root:IsA("BasePart")
			and character:GetAttribute(PlayerRole.Attribute) == PlayerRole.Spectator
			and PlayerRole.IsSpectator(player)
			and root.Position.Y < spawnPart.Position.Y - FALLEN_STUDS
		then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = spawnPart.CFrame * CFrame.new(0, 5, 0)
		end
	end
end

-- Stands a finished model of a kaiju on its plinth.
function LobbyService:SetStatue(index: number, statue: Model?)
	if not statue then
		return
	end
	local deck = self._deck
	local plinth = if deck then deck.plinths[index] else nil
	if not deck or not plinth then
		statue:Destroy()
		return
	end
	statue:PivotTo(plinth)
	local lowest = math.huge
	for _, piece in statue:GetDescendants() do
		if piece:IsA("BasePart") and piece.Transparency < 0.95 then
			lowest = math.min(lowest, piece.Position.Y - piece.Size.Y / 2)
		end
	end
	if lowest < math.huge then
		statue:PivotTo(plinth + Vector3.new(0, plinth.Position.Y - lowest, 0))
	end
	statue.Parent = deck.model
end

function LobbyService:Stop()
	self._running = false
	if self._deck then
		self._deck.model:Destroy()
		self._deck = nil
	end
	if self._dressing then
		self._dressing:Destroy()
		self._dressing = nil
	end
end

return LobbyService
