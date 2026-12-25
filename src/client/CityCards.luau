--!strict

-- The picture and the colour of each city, for the card it is chosen from.
export type Card = { image: string, accent: Color3 }

local rgb = Color3.fromRGB

local CARDS: { [string]: Card } = table.freeze({
	ArcPowerPlant = { image = "", accent = rgb(255, 196, 72) },
	CentralCity = { image = "", accent = rgb(96, 190, 255) },
	AzureHarbour = { image = "", accent = rgb(64, 214, 200) },
	TitanFortress = { image = "", accent = rgb(186, 156, 255) },
	PearlHaven = { image = "", accent = rgb(255, 176, 214) },
	VentWorks = { image = "", accent = rgb(255, 146, 84) },
	LanternBay = { image = "", accent = rgb(255, 214, 104) },
	FortFathom = { image = "", accent = rgb(120, 168, 255) },
})
local BLANK: Card = table.freeze({ image = "", accent = rgb(82, 160, 255) })

local CityCards = {}

function CityCards.Get(cityId: string): Card
	return CARDS[cityId] or BLANK
end

return table.freeze(CityCards)
