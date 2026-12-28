--!strict

-- What happens when somebody does the strongest things one on top of the other, as fast as
-- the rules let them and without ever missing. Nobody plays like this: it is the ceiling, and
-- says where to look when a round is over too soon.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/chains.luau
local Figures = require("./figures")
local Round = require("./round")
local load = require("./shared")

local ClimbRules = load("ClimbRules")
local Config = load("Config")
local CoreShield = load("CoreShield")
local EconomyContract = load("EconomyContract")
local JackpotRules = load("JackpotRules")
local KaijuGrowth = load("KaijuGrowth")
local KaijuRoster = load("KaijuRoster")
local MineRules = load("MineRules")
local RamRules = load("RamRules")
local TreasureRules = load("TreasureRules")
local WeakSpotContract = load("WeakSpotContract")

local function say(pattern: string, ...: any)
	print(string.format(pattern, ...))
end
local kind = KaijuRoster.Get("tecton")
local one, four = Figures.KaijuHealth(kind, 1, 1), Figures.KaijuHealth(kind, 4, 1)

print("== 1. ON ITS BACK WITH A TREASURE (one commander, every shot on the yellow spot)")
local cycle = ClimbRules.HoldSeconds + ClimbRules.RestSeconds
for _, weapon in { "Blaster", "Longshot", "Trident", "Railgun" } do
	local each = Figures.Weapon(weapon) * ClimbRules.DamageTimes * WeakSpotContract.DamageMultiplier
	local minute = each * ClimbRules.HoldSeconds / cycle * 60
	local points = minute * EconomyContract.DamagePointMultiplier
	say(
		"%-9s %3.0f a second up there: %5.0f a minute, %2.0f%% of a kaiju against one, %2.0f%% against four; %4.0f points, %4.0f in BOOM TOWN with GOLD RUSH",
		weapon,
		each,
		minute,
		minute / one * 100,
		minute / four * 100,
		points,
		points * 3
	)
end
print("A yellow spot and the jackpot do not multiply: a shot gets one or the other.")

print("\n== 2. RAM, MINES AND THE FALL IN ONE MINUTE (four commanders)")
local rams = 60 / RamRules.RestSeconds
local fresh = math.min(rams, 4 * RamRules.FreshRams)
local ramShare = fresh * RamRules.FreeShare
local falls = 60 / WeakSpotContract.FallRestSeconds
local purse = JackpotRules.PurseShare * (1 + 60 / JackpotRules.RefillSeconds)
local laid = 4 * MineRules.MostEach
local steps = math.min(laid, MineRules.MostInARow * (1 + 60 // MineRules.RowSeconds))
say(
	"rams %.0f%%, mines %.0f%% (their limit for a whole round), jackpot %.0f%%: %.0f%% of its health",
	ramShare * 100,
	MineRules.RoundShare * 100,
	purse * 100,
	(ramShare + MineRules.RoundShare + purse) * 100
)
say(
	"points: rams %.0f, mines %.0f for %.0f spent",
	fresh * RamRules.Points,
	4 * MineRules.PaidEach * MineRules.Points,
	steps * MineRules.Cost
)
say(
	"held up: falls %.0f s, rams %.0f s, mines %.0f s of 60, if they never overlap",
	falls * WeakSpotContract.FallSeconds,
	rams * RamRules.StaggerSeconds,
	steps * MineRules.StaggerSeconds
)

print("\n== 3. THE KAIJU'S BIG ATTACKS, READY AGAIN AND AGAIN (goals and beaten commanders)")
for commanders = 1, 4 do
	local help = load("CityHelp").For(commanders, true)
	local share = CoreShield.OtherShare(
		CoreShield.DamageShare(commanders, commanders) * (if help then help.Armour else 1)
	)
	local cells = {} :: { string }
	for _, each in KaijuRoster.Order do
		local might = Figures.Might(each, { KaijuGrowth.Hide }, false)
		local star = Figures.Might(each, { KaijuGrowth.Power }, false, "StarHeart")
		table.insert(
			cells,
			string.format(
				"%s %.0f%%, at most %.0f%%",
				each.id,
				might.burst * share / Round.Core * 100,
				star.burst * share / Round.Core * 100
			)
		)
	end
	say("%d commanders, of a core each time: %s", commanders, table.concat(cells, "; "))
end
say(
	"a goal every %d s at the soonest and a commander who has been back for %d s: up to %.1f times a minute with four of them",
	Config.Rampage.Challenge.PauseSeconds,
	Config.Rampage.Trophy.FreshSeconds,
	60 / (Config.Rampage.Challenge.PauseSeconds + 15)
		+ 4 * 60 / (Config.Rampage.Trophy.FreshSeconds + 15 + 30)
)
say(
	"skin on skin: mineral hide and stone skin let %.0f%% through",
	0.75 * TreasureRules.StoneSkinShare * 100
)
