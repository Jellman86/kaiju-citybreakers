--!strict

-- The words and pictures of "how to play": the boards on the command deck show the
-- first three pages of each side, and the tutorial screen shows them all, with the
-- buttons of whatever the player is holding.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)

export type Side = "Kaiju" | "Commander"
export type Page = {
	title: string,
	-- Said on the boards, which everybody reads whatever they play on.
	short: string,
	text: string,
	image: string,
}

local TutorialRules = {}

TutorialRules.Sides = table.freeze({ "Kaiju", "Commander" }) :: { Side }
TutorialRules.Title =
	table.freeze({ Kaiju = "BE THE KAIJU", Commander = "BE A COMMANDER" }) :: { [Side]: string }
TutorialRules.Accent = table.freeze({
	Kaiju = Color3.fromRGB(255, 92, 28),
	Commander = Color3.fromRGB(255, 200, 10),
}) :: { [Side]: Color3 }
TutorialRules.BoardPages = 3

-- Photographs of the game itself, uploaded with the project (assets/ASSET_REGISTER.md).
local IMAGE = table.freeze({
	smash = "rbxassetid://106941394410113",
	core = "rbxassetid://89525026338855",
	beam = "rbxassetid://97470266143156",
	pack = "rbxassetid://87130578638171",
	evolve = "rbxassetid://135293890315953",
	capture = "rbxassetid://99859871752161",
	shop = "rbxassetid://135169634378719",
	jet = "rbxassetid://126649713654482",
	shoot = "rbxassetid://118663989924054",
	hold = "rbxassetid://111263537086940",
	hide = "rbxassetid://111237169344462",
	moon = "rbxassetid://92057713212957",
})
TutorialRules.Images = IMAGE

function TutorialRules.Pages(side: Side, input: GuideRules.Input): { Page }
	local controls = GuideRules.Controls(input)
	if side == "Kaiju" then
		return {
			{
				title = "SMASH BUILDINGS",
				short = "Smashing gives you energy.",
				text = `{controls.smash} next to a building. Everything you break gives you energy. Start with a town!`,
				image = IMAGE.smash,
			},
			{
				title = "GROW STRONGER",
				short = "Evolve before you attack a city.",
				text = `Fill the energy bar to evolve. {controls.pick} to choose a new strength. Cities are too tough for you until you evolve once.`,
				image = IMAGE.evolve,
			},
			{
				title = "BREAK THE CORES",
				short = "Break every core to win!",
				text = "Break a city's power station and its shield goes down. Then break the tall glowing core. Break every core and you win.",
				image = IMAGE.core,
			},
			{
				title = "CALL YOUR PACK",
				short = "They go for the guns.",
				text = `{controls.brood} when you have {BroodContract.Cost} energy. Your little monsters attack guns, tanks and commanders. Any that fly go for gunships.`,
				image = IMAGE.pack,
			},
			{
				title = "BEAT A COMMANDER",
				short = "It makes you stronger.",
				text = "Knock one out and you heal, get energy, and both your big attacks are ready again. One who has only just come back gives you nothing.",
				image = IMAGE.beam,
			},
			{
				title = "USE YOUR POWERS",
				short = "They lock on to enemy vehicles.",
				text = `Aim at a target, then {if input == "Touch"
					then "tap BEAM, ROCKS or STARS"
					else GuideRules.LowerFirst(controls.special)} for your big attack. {controls.charge} to charge through a street.`,
				image = IMAGE.beam,
			},
			{
				title = "GO ON A RAMPAGE",
				short = "Do not stop smashing!",
				text = "Break things quickly, one after another, to build a chain. Keep it going and you get faster and stronger for a while! Roar after a building falls to add to it!",
				image = IMAGE.smash,
			},
			{
				title = "STAY HIDDEN",
				short = "They only shoot what they see.",
				text = "A ? over a gun or a tank means it is looking for you. A ! means it has seen you. Go slowly and keep buildings between you.",
				image = IMAGE.hide,
			},
			{
				title = "TOTAL DESTRUCTION",
				short = "Another way to play.",
				text = "Vote for it and there are no cores. Flatten most of a city and the rest falls too. Flatten every city to win.",
				image = IMAGE.smash,
			},
		}
	end
	return {
		{
			title = "GET A TANK",
			short = "Use the stands at the factory.",
			text = `Walk up to a stand at your factory. {controls.board} to buy units and weapons, or to jump in a tank, gunship or sub.`,
			image = IMAGE.shop,
		},
		{
			title = "TAKE THE GUNS",
			short = "Stand in the glowing rings.",
			text = "Stand in a gun's glowing ring until it fills up. Then it shoots for you, and earns you points.",
			image = IMAGE.capture,
		},
		{
			title = "HIT THE YELLOW SPOTS",
			short = "They hurt the kaiju most.",
			text = `{controls.aim}. {controls.shoot} to fire. Hits on the yellow spots hurt the kaiju far more.`,
			image = IMAGE.shoot,
		},
		{
			title = "RIDE THE KAIJU",
			short = "Stick a bomb on its back.",
			text = `{controls.jet} to fly up behind the kaiju, then {GuideRules.LowerFirst(
				controls.board
			)}. Hang on until your bomb is set, then jump clear!`,
			image = IMAGE.shoot,
		},
		{
			title = "PICK THE RIGHT GUN",
			short = "Every gun has its own job.",
			text = "Miniguns shoot the kaiju's pack first. Rockets and your gunships shoot anything that flies first. Cannons and machine guns go for the kaiju.",
			image = IMAGE.capture,
		},
		{
			title = "FLY",
			short = "Rooftops are safer.",
			text = `{controls.jet} to use your jetpack. Land on a roof for a clear shot.`,
			image = IMAGE.jet,
		},
		{
			title = "HOLD THE CITY",
			short = "Keep one core standing.",
			text = "Your power station holds up your shield, so guard it. Beat the kaiju, or keep a core standing until time runs out.",
			image = IMAGE.hold,
		},
		{
			title = "ON THE MOON",
			short = "Everything is light.",
			text = "You jump high and fall slowly. The kaiju can leap over a whole city. Hit it with a tether gunship's cable to pull it down!",
			image = IMAGE.moon,
		},
		{
			title = "TOTAL DESTRUCTION",
			short = "Another way to play.",
			text = "Vote for it and there are no cores or shields. Repair your city from anywhere in it. Keep one city standing to win.",
			image = IMAGE.smash,
		},
	}
end

return table.freeze(TutorialRules)
