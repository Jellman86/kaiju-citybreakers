--!strict

-- Every place a battle can happen, and which kaiju belong to it. The chooser shows
-- all of them; only an open one can be voted for.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)

export type Map = {
	id: string,
	name: string,
	detail: string,
	-- Which kaiju live here, in the order they are shown.
	kaiju: { string },
	open: boolean,
	image: string,
	accent: Color3,
	-- How hard the ground pulls, for the whole server while a round is on.
	gravity: number,
}

local MapRoster = {}

-- What a player has voted for.
MapRoster.VoteAttribute = "MapVote"
local IN_PLAY = "MapInPlay"
local READY = "MapReady_"

local ISLAND: Map = table.freeze({
	id = "island",
	name = "Storm Island",
	detail = "Four cities, a stormy peak and an old quarry.",
	kaiju = table.freeze({ "brontide", "tecton" }) :: { string },
	open = true,
	image = "rbxassetid://128249776985899",
	accent = Color3.fromRGB(96, 214, 140),
	gravity = 196.2,
})

local DEEP: Map = table.freeze({
	id = "deep",
	name = "The Deep",
	detail = "Cities under glass at the bottom of the sea.",
	kaiju = table.freeze({ "maelgrim" }) :: { string },
	open = true,
	image = "rbxassetid://120528606324500",
	accent = Color3.fromRGB(64, 156, 255),
	gravity = 196.2,
})

local MOON: Map = table.freeze({
	id = "moon",
	name = "The Moon",
	detail = "Low gravity, huge leaps and a ship that is not ours.",
	kaiju = table.freeze({ "perigon" }) :: { string },
	open = true,
	image = "rbxassetid://112764789648618",
	accent = Color3.fromRGB(196, 206, 232),
	gravity = 65,
})

MapRoster.Order = table.freeze({ ISLAND, DEEP, MOON }) :: { Map }
MapRoster.Default = ISLAND

-- Only a map that can be played.
function MapRoster.FindOpen(id: any): Map?
	for _, map in MapRoster.Order do
		if map.id == id and map.open then
			return map
		end
	end
	return nil
end

-- Falls back to the first map, so an unknown id can never break a round.
function MapRoster.Get(id: any): Map
	return MapRoster.FindOpen(id) or ISLAND
end

function MapRoster.KaijuOf(map: Map): { KaijuRoster.Kind }
	local kinds = {}
	for _, id in map.kaiju do
		table.insert(kinds, KaijuRoster.Get(id))
	end
	return kinds
end

-- The kaiju asked for, if it lives there, and otherwise that map's first.
function MapRoster.KaijuOn(map: Map, kaijuId: any): KaijuRoster.Kind
	return KaijuRoster.Get(if table.find(map.kaiju, kaijuId) then kaijuId else map.kaiju[1])
end

-- The map this round is on, or the last one was. Both stand in the same world, so
-- anything that works through every city has to leave the other map's out.
function MapRoster.InPlay(): Map
	return MapRoster.Get(ReplicatedStorage:GetAttribute(IN_PLAY))
end

-- Only the server says so.
function MapRoster.SetInPlay(map: Map)
	ReplicatedStorage:SetAttribute(IN_PLAY, map.id)
end

function MapRoster.InPlayChanged(): RBXScriptSignal
	return ReplicatedStorage:GetAttributeChangedSignal(IN_PLAY)
end

-- A new server builds its maps while players are already in the lobby. Only the
-- server says when one is finished.
function MapRoster.SetReady(id: string)
	ReplicatedStorage:SetAttribute(READY .. id, true)
end

function MapRoster.IsReady(map: Map): boolean
	return ReplicatedStorage:GetAttribute(READY .. map.id) == true
end

-- Which of the maps still to be built should be next: the one most people have voted for.
-- With nobody asking, or a level vote, the first of them.
function MapRoster.BuildNext(waiting: { string }, votes: { any }): number
	local best, most = 1, 0
	for index, id in waiting do
		local count = 0
		for _, vote in votes do
			count += if vote == id then 1 else 0
		end
		if count > most then
			best, most = index, count
		end
	end
	return best
end

-- The finished map with the most votes. `pick` breaks a tie: given how many are level, it
-- says which one.
function MapRoster.Winner(votes: { any }, pick: (count: number) -> number): Map
	local counts = {} :: { [string]: number }
	local most = 0
	for _, id in votes do
		local map = MapRoster.FindOpen(id)
		if map and MapRoster.IsReady(map) then
			counts[map.id] = (counts[map.id] or 0) + 1
			most = math.max(most, counts[map.id])
		end
	end
	local level = {} :: { Map }
	for _, map in MapRoster.Order do
		if map.open and MapRoster.IsReady(map) and (counts[map.id] or 0) == most then
			table.insert(level, map)
		end
	end
	return level[math.clamp(pick(#level), 1, #level)] or ISLAND
end

return table.freeze(MapRoster)
