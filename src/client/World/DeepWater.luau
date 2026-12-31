--!strict

-- Which parts of The Deep are still dry: the bubble of air under each dome, for as long
-- as its glass holds, and what is left of it while the sea pours in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Bubble = { cityId: string, dome: FloodRules.Dome }

local DeepWater = {}

local bubbles: { Bubble }? = nil

local function getBubbles(): { Bubble }
	local known = bubbles
	if known then
		return known
	end
	local made = {}
	for _, city in WorldPlan.CitiesOf(WorldPlan.Deep.id) do
		table.insert(made, { cityId = city.cityId, dome = WorldPlan.DomeOf(city) })
	end
	bubbles = made
	return made
end

-- How long ago the sea broke into a city, or nil if it is dry.
function DeepWater.FloodedFor(cityId: string): number?
	local folder = ReplicatedStorage:FindFirstChild(FloodRules.FolderName)
	local at = if folder then folder:GetAttribute(cityId) else nil
	return if type(at) == "number" then math.max(0, workspace:GetServerTimeNow() - at) else nil
end

-- Which pieces of a city's glass are gone.
function DeepWater.BrokenGlass(cityId: string): { number }
	local folder = ReplicatedStorage:FindFirstChild(FloodRules.FolderName)
	local gone = if folder then folder:GetAttribute(cityId .. FloodRules.GlassSuffix) else nil
	local sectors = {}
	if type(gone) == "string" then
		for _, piece in string.split(gone, ",") do
			local sector = tonumber(piece)
			if sector then
				table.insert(sectors, sector)
			end
		end
	end
	return sectors
end

-- Whether there is air here.
function DeepWater.IsDry(position: Vector3): boolean
	for _, bubble in getBubbles() do
		if FloodRules.IsInside(bubble.dome, position) then
			local seconds = DeepWater.FloodedFor(bubble.cityId)
			return seconds == nil
				or position.Y - bubble.dome.center.Y > FloodRules.Level(bubble.dome, seconds)
		end
	end
	return false
end

-- The dome over a place, as far as `margin` outside its glass, and whether it is full.
function DeepWater.DomeAt(position: Vector3, margin: number): (string?, boolean, Vector3?)
	for _, bubble in getBubbles() do
		local offset = (position - bubble.dome.center) * Vector3.new(1, 0, 1)
		if offset.Magnitude < bubble.dome.radius + margin then
			local seconds = DeepWater.FloodedFor(bubble.cityId)
			return bubble.cityId,
				seconds ~= nil and seconds > FloodRules.FillSeconds,
				bubble.dome.center
		end
	end
	return nil, false, nil
end

return table.freeze(DeepWater)
