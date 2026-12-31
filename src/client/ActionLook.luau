--!strict

-- The picture and the paint of everything there is to do, by the id of its action.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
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
	roar = { icon = "Roar", color = rgb(214, 62, 62) },
	brood = { icon = "Pack", color = rgb(108, 152, 40) },
	evolve = { icon = "Evolve", color = C.Purple },
	fire = { icon = "Fire", color = rgb(240, 84, 40) },
	taunt = { icon = "Person", color = rgb(222, 164, 0) },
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
	boost = { icon = "Charge", color = C.Blue },
	brake = { icon = "Upgrade", color = C.Slate, turn = 180 },
	leap = { icon = "Jump", color = rgb(40, 130, 220) },
	wriggle = { icon = "Jump", color = rgb(240, 84, 40) },
	climbLetGo = { icon = "Exit", color = C.Slate },
}) :: any

-- The commander's weapons, wherever one of them has a picture.
local WEAPONS: { [string]: string } = table.freeze({
	Blaster = "Fire",
	Longshot = "Look",
	Launcher = "Rocket",
	Railgun = "Beam",
	Trident = "Pulse",
	RayGun = "Star",
	Designator = "Strike",
})

local SPECIALS = table.freeze({ Beam = "Beam", Barrage = "Rocks", Stars = "Leap" }) :: any
local POWERS =
	table.freeze({ Clap = "Clap", Quake = "Quake", Whirlpool = "Whirlpool", Lift = "Lift" }) :: any

-- What the kaiju's hand would close on, on the button that does it. A car is still called
-- what the guide calls it.
export type Catch = { label: string, icon: string }
local CATCHES: { [string]: Catch } = table.freeze({
	[GrabRules.Kind.Commander] = { label = "COMMANDER", icon = "Person" },
	[GrabRules.Kind.Helicopter] = { label = "HELICOPTER", icon = "Gunship" },
	[GrabRules.Kind.Tank] = { label = "TANK", icon = "Tank" },
	[GrabRules.Kind.Buggy] = { label = "BUGGY", icon = "Buggy" },
	[GrabRules.Kind.Car] = { label = "GRAB CAR", icon = "Car" },
	[GrabRules.Kind.Building] = { label = "BUILDING", icon = "City" },
	[GrabRules.Kind.Heart] = { label = "RIP IT OUT!", icon = "Core" },
}) :: any
-- What flies on the other two maps.
local FLYING: { [string]: Catch } = table.freeze({
	deep = { label = "SUBMARINE", icon = "Submarine" },
	moon = { label = "HOPPER", icon = "Gunship" },
}) :: any

function ActionLook.Catch(kind: string?, region: string): Catch
	return (if kind == GrabRules.Kind.Helicopter then FLYING[region] else nil)
		or CATCHES[kind or GrabRules.Kind.Car]
end

function ActionLook.Weapon(id: string): string
	return WEAPONS[id] or "Fire"
end

function ActionLook.Get(id: string, kind: KaijuRoster.Kind?): Style?
	if id == "special" and kind then
		return { icon = SPECIALS[kind.special], color = rgb(150, 80, 240) }
	elseif id == "power" and kind then
		return { icon = POWERS[kind.power], color = rgb(0, 160, 150) }
	end
	return STYLES[id]
end

return table.freeze(ActionLook)
