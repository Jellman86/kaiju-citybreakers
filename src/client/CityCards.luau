--!strict

-- The picture and the colour of each city, for the card it is chosen from.
export type Card = { image: string, accent: Color3 }

local rgb = Color3.fromRGB

local CARDS: { [string]: Card } = table.freeze({
	ArcPowerPlant = { image = "rbxassetid://109565466025849", accent = rgb(255, 196, 72) },
	CentralCity = { image = "rbxassetid://99649253685025", accent = rgb(96, 190, 255) },
	AzureHarbour = { image = "rbxassetid://92371693172317", accent = rgb(64, 214, 200) },
	TitanFortress = { image = "rbxassetid://78653921513057", accent = rgb(186, 156, 255) },
	PearlHaven = { image = "rbxassetid://115252854244987", accent = rgb(255, 176, 214) },
	VentWorks = { image = "rbxassetid://129563150051180", accent = rgb(255, 146, 84) },
	LanternBay = { image = "rbxassetid://130419467248405", accent = rgb(255, 214, 104) },
	FortFathom = { image = "rbxassetid://86121944212361", accent = rgb(120, 168, 255) },
	MoonGardens = { image = "rbxassetid://94054096441107", accent = rgb(128, 214, 112) },
	DeepDig = { image = "rbxassetid://80183485499103", accent = rgb(255, 188, 84) },
	RocketPort = { image = "rbxassetid://74461564677857", accent = rgb(255, 138, 70) },
	EchoStation = { image = "rbxassetid://108758978003264", accent = rgb(92, 224, 232) },
})
local BLANK: Card = table.freeze({ image = "", accent = rgb(82, 160, 255) })

local CityCards = {}

function CityCards.Get(cityId: string): Card
	return CARDS[cityId] or BLANK
end

return table.freeze(CityCards)
