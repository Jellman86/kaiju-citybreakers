--!strict

-- The pads on the command deck that a player walks onto to pick a side: one for
-- each kaiju and one for the commanders. LobbyService builds and watches them;
-- LobbyController lights them up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

export type Pad = {
	id: string,
	-- Nil for the commanders.
	kaijuId: string?,
	name: string,
	detail: string,
	accent: Color3,
}

local RolePads = {}

RolePads.Tag = "RolePad"
RolePads.IdAttribute = "PadId"
RolePads.CommanderId = "commander"
RolePads.ButtonTag = "TutorialButton"
RolePads.PromptName = "TutorialPrompt"
-- The model is made at 8 studs; the deck has room for a little less.
RolePads.Scale = 0.8
RolePads.Radius = 6.4
RolePads.Reach = 14

local list = {} :: { Pad }
for _, kind in KaijuRoster.Order do
	table.insert(
		list,
		table.freeze({
			id = kind.id,
			kaijuId = kind.id :: string?,
			name = string.upper(kind.name),
			detail = kind.summary,
			accent = kind.accent,
		})
	)
end
table.insert(
	list,
	table.freeze({
		id = RolePads.CommanderId,
		kaijuId = nil :: string?,
		name = "COMMANDER",
		detail = "Defend a city with guns, tanks and a jetpack.",
		accent = Color3.fromRGB(82, 160, 255),
	})
)
RolePads.List = table.freeze(list)

function RolePads.Get(id: any): Pad?
	for _, pad in list do
		if pad.id == id then
			return pad
		end
	end
	return nil
end

-- Which pad a player's present choice belongs to.
function RolePads.ChosenBy(player: Player): string
	if player:GetAttribute("KaijuOptOut") == true then
		return RolePads.CommanderId
	end
	return KaijuRoster.Get(player:GetAttribute(KaijuRoster.ChoiceAttribute)).id
end

-- Whether a player who is only watching can still walk onto the commanders' pad and
-- take part in the round being played.
function RolePads.CanJoinNow(player: Player, secondsLeft: number): boolean
	if
		player:GetAttribute("RoundActive") ~= true
		or not PlayerRole.IsSpectator(player)
		or secondsLeft < Config.Round.LateJoinSeconds
	then
		return false
	end
	local commanders = 0
	for _, other in Players:GetPlayers() do
		if PlayerRole.IsHuman(other) then
			commanders += 1
		end
	end
	return commanders < Config.Round.MaxDefenders
end

-- Whether somebody standing here is on a pad with its middle there.
function RolePads.IsOn(position: Vector3, middle: Vector3): boolean
	local offset = position - middle
	return Vector2.new(offset.X, offset.Z).Magnitude < RolePads.Radius
		and offset.Y > -1
		and offset.Y < 12
end

return table.freeze(RolePads)
