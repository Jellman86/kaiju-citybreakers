--!strict

-- What tools/landform/far_glb.py says of its meshes, and the ids Roblox gave them: how much
-- smaller each was written than it is, and where its middle goes from the middle of its map.
-- Written by tools/landform/far_table.py.
export type Piece = { mesh: string, scale: number, middle: Vector3 }
export type Land = Piece & { kind: "island" | "moon" | "isles" }

local land: { Land } = {
	{
		kind = "island",
		mesh = "rbxassetid://88646231984013",
		scale = 8,
		middle = Vector3.new(0, 204.38, 0),
	},
	{
		kind = "island",
		mesh = "rbxassetid://98194835962679",
		scale = 8,
		middle = Vector3.new(0, 208.2, 0),
	},
	{
		kind = "moon",
		mesh = "rbxassetid://98464149983104",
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
		mesh = "rbxassetid://109554219409397",
		scale = 8,
		middle = Vector3.new(0, 55.28, 0),
	},
	AzureHarbour = {
		mesh = "rbxassetid://73374890290276",
		scale = 8,
		middle = Vector3.new(0, 51.28, 0),
	},
	CentralCity = {
		mesh = "rbxassetid://109352578720795",
		scale = 8,
		middle = Vector3.new(0, 82.38, 0),
	},
	DeepDig = { mesh = "rbxassetid://78055031199799", scale = 8, middle = Vector3.new(0, 216.6, 0) },
	EchoStation = {
		mesh = "rbxassetid://100150351311249",
		scale = 8,
		middle = Vector3.new(0, 216.6, 0),
	},
	MoonGardens = {
		mesh = "rbxassetid://115653107591834",
		scale = 8,
		middle = Vector3.new(0, 216.6, 0),
	},
	RocketPort = {
		mesh = "rbxassetid://127777512222799",
		scale = 8,
		middle = Vector3.new(0, 217.6, 0),
	},
	TitanFortress = {
		mesh = "rbxassetid://135785401298820",
		scale = 8,
		middle = Vector3.new(0, 67.28, 0),
	},
	Town1 = { mesh = "rbxassetid://88299293004460", scale = 8, middle = Vector3.new(0, -14.2, 0) },
	Town2 = { mesh = "rbxassetid://109414196981604", scale = 8, middle = Vector3.new(0, -14.18, 0) },
	Town3 = { mesh = "rbxassetid://112876351189656", scale = 8, middle = Vector3.new(0, -10.99, 0) },
	Town4 = { mesh = "rbxassetid://133296509546430", scale = 8, middle = Vector3.new(0, -11.99, 0) },
	Town5 = { mesh = "rbxassetid://88058129676702", scale = 8, middle = Vector3.new(0, -9.14, 0) },
	Town6 = { mesh = "rbxassetid://140511687031788", scale = 8, middle = Vector3.new(0, -13.7, 0) },
	Town7 = { mesh = "rbxassetid://107884439344597", scale = 8, middle = Vector3.new(0, -14.75, 0) },
	Town8 = { mesh = "rbxassetid://83238430073770", scale = 8, middle = Vector3.new(0, -13.18, 0) },
	Town9 = { mesh = "rbxassetid://111316295859007", scale = 8, middle = Vector3.new(0, -12.22, 0) },
	TownM1 = { mesh = "rbxassetid://110987771893709", scale = 8, middle = Vector3.new(0, 73.83, 0) },
	TownM2 = { mesh = "rbxassetid://102703464708816", scale = 8, middle = Vector3.new(0, 95.04, 0) },
	TownM3 = { mesh = "rbxassetid://123903402912548", scale = 8, middle = Vector3.new(0, 69.38, 0) },
	TownM4 = { mesh = "rbxassetid://87674912302330", scale = 8, middle = Vector3.new(0, 90.14, 0) },
}

return table.freeze({
	Pictures = table.freeze({
		island = "rbxassetid://72015237530769",
		moon = "rbxassetid://83825345061980",
		isles = "rbxassetid://79365307982396",
		night = "rbxassetid://133045583732057",
	}),
	Land = land,
	Cities = cities,
})
