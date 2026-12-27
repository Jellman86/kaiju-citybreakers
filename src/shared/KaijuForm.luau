--!strict

-- What a kaiju looks like after each evolution, whatever it chose to evolve: how big
-- it stands, the colour of its hide, and the colour everything it does burns with.
-- The body and all its attacks read their colours from here, so they always match.
-- None of them is yellow: that belongs to the weak spots.
local KaijuGrowth = require(script.Parent.KaijuGrowth)
local KaijuRoster = require(script.Parent.KaijuRoster)

export type Form = {
	-- Its neon, its beam, its shockwaves.
	accent: Color3,
	-- The hottest part of them.
	core: Color3,
	-- Washed over the painted hide, and over the light painted on it.
	hide: Color3,
	veins: Color3,
	veinStrength: number,
	-- Washed over whatever has grown on it.
	stone: Color3,
	-- How big it stands, against the size that every reach in Config was measured for.
	scale: number,
}

local KaijuForm = {}

-- The most any kaiju can evolve in a round.
KaijuForm.Last = 3
-- The pieces that come with each evolution are props called <Kaiju>Form<letter>.
KaijuForm.Pieces = table.freeze({ "A", "B", "C" })
-- What the first players asked for, twice: everybody who played it said the kaiju was too
-- small. A quarter bigger, then a quarter again and a little taller. The table below says how
-- much each one grows from how it woke, and this is put on top.
KaijuForm.Stature = 1.65

local rgb = Color3.fromRGB
local FORMS: { [string]: { Form } } = {
	-- Moonlight, ice, violet, rose. The hide only ever goes darker: it is a grey alien.
	perigon = {
		{
			accent = rgb(150, 214, 255),
			core = rgb(236, 248, 255),
			hide = rgb(228, 229, 232),
			veins = rgb(150, 214, 255),
			veinStrength = 4,
			stone = rgb(222, 228, 240),
			scale = 1,
		},
		{
			accent = rgb(70, 236, 255),
			core = rgb(224, 252, 255),
			hide = rgb(200, 206, 212),
			veins = rgb(70, 236, 255),
			veinStrength = 7,
			stone = rgb(204, 216, 224),
			scale = 1.06,
		},
		{
			accent = rgb(150, 96, 255),
			core = rgb(236, 224, 255),
			hide = rgb(168, 164, 178),
			veins = rgb(166, 110, 255),
			veinStrength = 10,
			stone = rgb(188, 182, 202),
			scale = 1.12,
		},
		{
			accent = rgb(255, 70, 150),
			core = rgb(255, 222, 238),
			hide = rgb(146, 142, 154),
			veins = rgb(255, 80, 160),
			veinStrength = 14,
			stone = rgb(166, 160, 176),
			scale = 1.2,
		},
	},
	-- Violet storm, blue storm, green storm, red storm.
	brontide = {
		{
			accent = rgb(196, 124, 255),
			core = rgb(250, 230, 255),
			hide = rgb(205, 200, 222),
			veins = rgb(255, 255, 255),
			veinStrength = 2,
			stone = rgb(214, 206, 232),
			scale = 1,
		},
		{
			accent = rgb(30, 144, 255),
			core = rgb(206, 238, 255),
			hide = rgb(118, 148, 216),
			veins = rgb(90, 210, 255),
			veinStrength = 5,
			stone = rgb(176, 200, 244),
			scale = 1.06,
		},
		{
			accent = rgb(34, 255, 56),
			core = rgb(222, 255, 236),
			hide = rgb(84, 176, 112),
			veins = rgb(70, 255, 110),
			veinStrength = 9,
			stone = rgb(150, 206, 170),
			scale = 1.12,
		},
		{
			accent = rgb(255, 30, 78),
			core = rgb(255, 214, 222),
			hide = rgb(74, 48, 60),
			veins = rgb(255, 60, 70),
			veinStrength = 14,
			stone = rgb(104, 72, 84),
			scale = 1.2,
		},
	},
	-- Embers, open lava, blue fire, violet fire.
	tecton = {
		{
			accent = rgb(255, 118, 22),
			core = rgb(255, 226, 176),
			hide = rgb(255, 255, 255),
			veins = rgb(255, 255, 255),
			veinStrength = 2,
			stone = rgb(150, 144, 150),
			scale = 1,
		},
		{
			accent = rgb(255, 44, 18),
			core = rgb(255, 196, 160),
			hide = rgb(186, 112, 92),
			veins = rgb(255, 110, 100),
			veinStrength = 6,
			stone = rgb(176, 112, 100),
			scale = 1.06,
		},
		{
			accent = rgb(36, 128, 255),
			core = rgb(200, 232, 255),
			hide = rgb(76, 90, 126),
			-- Orange paint cannot be lit blue; the cracks go out instead.
			veins = rgb(0, 0, 0),
			veinStrength = 0,
			stone = rgb(112, 134, 176),
			scale = 1.12,
		},
		{
			accent = rgb(214, 48, 255),
			core = rgb(250, 214, 255),
			hide = rgb(80, 60, 104),
			veins = rgb(255, 80, 255),
			veinStrength = 9,
			stone = rgb(122, 90, 156),
			scale = 1.2,
		},
	},
	-- Sea light, poison green, orchid, blood coral.
	maelgrim = {
		{
			accent = rgb(70, 255, 226),
			core = rgb(226, 255, 250),
			hide = rgb(255, 255, 255),
			veins = rgb(255, 255, 255),
			veinStrength = 2,
			stone = rgb(150, 178, 176),
			scale = 1,
		},
		{
			accent = rgb(96, 255, 40),
			core = rgb(232, 255, 214),
			hide = rgb(174, 228, 122),
			veins = rgb(160, 255, 70),
			veinStrength = 5,
			stone = rgb(180, 220, 130),
			scale = 1.06,
		},
		{
			accent = rgb(255, 56, 224),
			core = rgb(255, 222, 250),
			hide = rgb(190, 112, 216),
			veins = rgb(255, 90, 255),
			veinStrength = 7,
			stone = rgb(206, 142, 230),
			scale = 1.12,
		},
		{
			accent = rgb(255, 58, 30),
			core = rgb(255, 220, 206),
			hide = rgb(96, 58, 64),
			veins = rgb(255, 90, 60),
			veinStrength = 14,
			stone = rgb(164, 78, 76),
			scale = 1.2,
		},
	},
}
for _, forms in FORMS do
	for _, form in forms do
		form.scale *= KaijuForm.Stature
		table.freeze(form)
	end
	table.freeze(forms)
end

function KaijuForm.Get(kindId: string, level: number): Form
	local forms = FORMS[kindId] or FORMS[KaijuRoster.Get(kindId).id]
	return forms[math.clamp(level, 0, KaijuForm.Last) + 1]
end

-- How far it has come: 0 as it woke, 3 at its last.
function KaijuForm.Level(character: Model?): number
	return math.min(KaijuGrowth.Level(character), KaijuForm.Last)
end

function KaijuForm.Of(character: Model?): Form
	return KaijuForm.Get(KaijuRoster.Of(character).id, KaijuForm.Level(character))
end

return table.freeze(KaijuForm)
