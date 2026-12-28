--!strict

-- The recordings that go on for a while: music, the short pieces that mark a moment, and
-- what each kind of place sounds like. `measured` is how loud a recording is by itself
-- (integrated LUFS) and `wanted` how loud it should be here, so they can be compared line by
-- line. Every one is in assets/ASSET_REGISTER.md. SoundRules says when each of them plays.
export type Piece = {
	asset: string,
	measured: number,
	wanted: number,
	speed: number?,
	-- It starts at its beginning every time, and does not go on from where it was.
	restarts: boolean?,
	-- Things heard now and then round about, by their name in Sfx: one of them after so many
	-- seconds.
	calls: { string }?,
	every: NumberRange?,
}

local function piece(id: string, measured: number, wanted: number): Piece
	return { asset = `rbxassetid://{id}`, measured = measured, wanted = wanted }
end

local function change(from: Piece, with: { [string]: any }): Piece
	local made = table.clone(from) :: any
	for key, value in with do
		made[key] = value
	end
	return made
end

local SoundBeds = {}

SoundBeds.Music = table.freeze({
	Lobby = piece("1835248722", -15.9, -25.5),
	Calm = piece("9040419520", -14.2, -27.5),
	Tense = piece("9045942549", -10.7, -24),
	Final = change(piece("9046497002", -17.3, -23.5), { restarts = true }),
}) :: { [string]: Piece }

SoundBeds.Cues = table.freeze({
	Start = piece("1837951360", -9.3, -20),
	Evolve = piece("1837950656", -11.8, -20),
	City = piece("1837950427", -9.1, -20),
	Won = piece("94590027038118", -8.8, -18.5),
	Lost = piece("1835142334", -14.8, -20),
}) :: { [string]: Piece }

local HUM = piece("9125446564", -18.5, -40)

SoundBeds.Places = table.freeze({
	City = piece("9112772101", -40.2, -32),
	Country = piece("9112835056", -46.3, -34.5),
	Night = piece("9112762614", -26.6, -37),
	Forest = piece("9112832311", -28, -34),
	Wind = piece("9114057128", -45.2, -32.5),
	Surf = piece("9126201834", -24.2, -33),
	Fire = piece("9112780462", -41, -32.5),
	Deep = change(
		piece("9112889917", -43.7, -31),
		{ calls = { "WhaleSong" }, every = NumberRange.new(38, 75) }
	),
	Reef = change(
		piece("9112889907", -45.2, -31.5),
		{ speed = 1.15, calls = { "WhaleSong", "ReefBubbles" }, every = NumberRange.new(9, 20) }
	),
	Wreck = change(
		piece("9126147254", -23.9, -33),
		{ calls = { "WreckGroan" }, every = NumberRange.new(11, 22) }
	),
	Temple = change(piece("9112775414", -26.1, -30.5), { speed = 0.88 }),
	-- The machines that keep the air in. The hum in the helmet is too low for this: on a tablet
	-- there was nothing at all in a city on the moon.
	Dome = change(piece("9125767429", -24.2, -38), { speed = 0.86 }),
	-- Next to nothing: what is left of it inside a helmet.
	Space = change(HUM, { wanted = -48, speed = 0.7 }),
	Alien = piece("9125360862", -31, -33.5),
}) :: { [string]: Piece }

return table.freeze(SoundBeds)
