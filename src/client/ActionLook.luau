--!strict

-- The picture and the paint of everything there is to do, by the id of its action.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Look)

local C = Look.Color
local rgb = Color3.fromRGB

local ActionLook = {}

type Style = { icon: string, color: Color3, turn: number? }

local STYLES: { [string]: Style } = table.freeze({
	smash = { icon = "Smash", color = rgb(240, 84, 40) },
	charge = { icon = "Charge", color = C.Blue },
	jump = { icon = "Jump", color = rgb(60, 176, 200) },
	car = { icon = "Car", color = rgb(222, 164, 0) },
	brood = { icon = "Pack", color = rgb(108, 152, 40) },
	evolve = { icon = "Evolve", color = C.Purple },
	fire = { icon = "Fire", color = rgb(240, 84, 40) },
	weapon = { icon = "Rocket", color = C.Blue },
	place = { icon = "Fist", color = C.Green },
	sprint = { icon = "Run", color = C.Blue },
	exit = { icon = "Exit", color = C.Slate },
	rockets = { icon = "Rocket", color = rgb(222, 164, 0) },
	strike = { icon = "Strike", color = rgb(222, 164, 0) },
	missile = { icon = "Rocket", color = rgb(222, 164, 0) },
	up = { icon = "Upgrade", color = C.Blue },
	down = { icon = "Upgrade", color = C.Blue, turn = 180 },
	cancel = { icon = "Exit", color = C.Slate },
	aim = { icon = "Look", color = C.Slate },
	kick = { icon = "Jump", color = C.Purple },
}) :: any

local SPECIALS = table.freeze({ Beam = "Beam", Barrage = "Rocks", Leap = "Meteor" }) :: any
local POWERS =
	table.freeze({ Clap = "Clap", Quake = "Quake", Whirlpool = "Whirlpool", Lift = "Lift" }) :: any

function ActionLook.Get(id: string, kind: KaijuRoster.Kind?): Style?
	if id == "special" and kind then
		return { icon = SPECIALS[kind.special], color = rgb(150, 80, 240) }
	elseif id == "power" and kind then
		return { icon = POWERS[kind.power], color = rgb(0, 160, 150) }
	end
	return STYLES[id]
end

return table.freeze(ActionLook)
