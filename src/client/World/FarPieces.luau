--!strict

-- What tools/landform/far_glb.py says of its meshes, and the ids Roblox gave them: how much
-- smaller each was written than it is, and where its middle goes from the middle of its map.
-- Written by tools/landform/far_table.py.
export type Piece = { mesh: string, scale: number, middle: Vector3 }
export type Land = Piece & { kind: "island" | "moon" | "isles" }

local land: { Land } = {
	{
		kind = "island",
		mesh = "rbxassetid://82966348948157",
		scale = 8,
		middle = Vector3.new(0, 204.38, 0),
	},
	{
		kind = "island",
		mesh = "rbxassetid://89247320860873",
		scale = 8,
		middle = Vector3.new(0, 208.2, 0),
	},
	{
		kind = "moon",
		mesh = "rbxassetid://100758106399523",
		scale = 4,
		middle = Vector3.new(0, 69.11, 0),
	},
	{
		kind = "isles",
		mesh = "rbxassetid://74748899772911",
		scale = 16,
		middle = Vector3.new(-540.54, 320.51, 662.08),
	},
}
local cities: { [string]: Piece } = {
	ArcPowerPlant = {
		mesh = "rbxassetid://131788568471647",
		scale = 8,
		middle = Vector3.new(0, 55.28, 0),
	},
	AzureHarbour = {
		mesh = "rbxassetid://89129677240123",
		scale = 8,
		middle = Vector3.new(0, 51.28, 0),
	},
	CentralCity = {
		mesh = "rbxassetid://85670732787249",
		scale = 8,
		middle = Vector3.new(0, 81.56, 0),
	},
	DeepDig = {
		mesh = "rbxassetid://136070678173697",
		scale = 8,
		middle = Vector3.new(0, 227.57, 0),
	},
	EchoStation = {
		mesh = "rbxassetid://80425372999964",
		scale = 8,
		middle = Vector3.new(0, 227.57, 0),
	},
	MoonGardens = {
		mesh = "rbxassetid://83876568943778",
		scale = 8,
		middle = Vector3.new(0, 227.57, 0),
	},
	RocketPort = {
		mesh = "rbxassetid://129255744675035",
		scale = 8,
		middle = Vector3.new(0, 228.57, 0),
	},
	TitanFortress = {
		mesh = "rbxassetid://124933053866531",
		scale = 8,
		middle = Vector3.new(0, 67.28, 0),
	},
	Town1 = { mesh = "rbxassetid://104630889460061", scale = 8, middle = Vector3.new(0, -14.2, 0) },
	Town2 = { mesh = "rbxassetid://99029142511785", scale = 8, middle = Vector3.new(0, -14.18, 0) },
	Town3 = { mesh = "rbxassetid://112876351189656", scale = 8, middle = Vector3.new(0, -10.99, 0) },
	Town4 = { mesh = "rbxassetid://133296509546430", scale = 8, middle = Vector3.new(0, -11.99, 0) },
	Town5 = { mesh = "rbxassetid://74340591826026", scale = 8, middle = Vector3.new(0, -9.14, 0) },
	Town6 = { mesh = "rbxassetid://131095209841531", scale = 8, middle = Vector3.new(0, -13.7, 0) },
	Town7 = { mesh = "rbxassetid://127027673737853", scale = 8, middle = Vector3.new(0, -14.75, 0) },
	Town8 = { mesh = "rbxassetid://96566218322368", scale = 8, middle = Vector3.new(0, -13.18, 0) },
	Town9 = { mesh = "rbxassetid://111316295859007", scale = 8, middle = Vector3.new(0, -12.22, 0) },
	TownM1 = {
		mesh = "rbxassetid://72029100516054",
		scale = 8,
		middle = Vector3.new(0, 73.83, 0),
	},
	TownM2 = {
		mesh = "rbxassetid://106240017940824",
		scale = 8,
		middle = Vector3.new(0, 95.04, 0),
	},
	TownM3 = {
		mesh = "rbxassetid://115197651739200",
		scale = 8,
		middle = Vector3.new(0, 69.38, 0),
	},
	TownM4 = {
		mesh = "rbxassetid://98239642580597",
		scale = 8,
		middle = Vector3.new(0, 90.14, 0),
	},
}

return table.freeze({
	Pictures = table.freeze({
		island = "rbxassetid://107220341540830",
		moon = "rbxassetid://102355466651635",
		base = "rbxassetid://82931091798292",
		isles = "rbxassetid://79365307982396",
		night = "rbxassetid://134724110085000",
	}),
	Land = land,
	Cities = cities,
})
