# Airbases, jets and nests (version 38)

Status: being built on `feat/airbases`. Every number here is provisional until people have played it.

## What the owner asked for

- Players can buy planes and fly them. It takes some skill, a little like the advanced controls of Ace Combat, and must not be overcomplicated.
- The computer's pilots are good at it.
- The airbase is a place on the map that is captured, with turrets that are captured too.
- The kaiju has its own equivalent: a nest that it captures and that sends out flying creatures. The kaiju does not control them. Commanders do fly the planes.
- From before, and still true: the kaiju must not get weaker, playing it must be as rewarding as playing a commander, aircraft must be reasonably easy for a kaiju to catch, and one player alone must have a whole game.

## How it plays

**The airbase.** Each city already has one just outside: a hangar, a runway or a dock, and parked aircraft. In a city with commanders it now starts closed. A commander who stands at it for a few seconds takes it. Then its lights come on, its two guns are theirs, the computer's pilots start flying, and jets are for sale there. It takes six seconds, on foot, and pays 250 points. In a city that nobody commands it is open from the start, so a kaiju that plays alone meets aircraft as it does today. The kaiju ends it for the rest of the round by smashing the hangar, as before.

**A jet.** It is bought at the parked aircraft for 120 points and takes off by itself. A city has two out at most, whoever flies them. In the air the pilot banks, pulls to turn, boosts and brakes, fires a nose gun and locks on with missiles. Boost runs out, hard turns cost speed, and a jet that is pulled about too slowly stalls. Somebody who lets go comes level, and is helped up from the ground unless they push at it. Whoever jumps out leaves it to a computer pilot, who flies it home. Whoever flies into something is thrown clear and loses the jet.

**The nest.** Two stand in the wild on each map, away from the cities. A kaiju that stands on one for three and a half seconds wakes it. That feeds it (45 of its evolution ring), and razorwings hatch: one at once, then one every 19 seconds, two from each nest and three in all at most. They stay with the kaiju, follow what flies at it, spit five bolts a pass and break away, and turn on people and guns when nothing flies. A nest has three eggs. Commanders shoot them, each pays, and the last one pays 120 more. After 75 seconds it has grown new ones and can be woken again.

**Why it is good for both sides.** Until now both sides had one place worth going to, the city. The airbase and the nest give each a second one, away from it, that changes what the sky does. Hypothesis: rounds in which both are taken are played again more often. Measure: how often each is taken, by whom, and whether PLAY AGAIN follows.

## Controls

| | Controller | Touch | Keyboard and mouse |
| --- | --- | --- | --- |
| Bank, and nose up and down | Left stick (back is up) | Left thumb | A and D, S and W |
| Turn the nose | L1 and R1 | by itself | Z and X |
| Boost, brake | R2, L2 | Buttons | Shift, Ctrl |
| Gun | Cross | Button | Left click |
| Missiles, once locked | Square | Button | Right click |
| Jump out | Circle | Button | E |

L2 and R2 are what they are in the buggy. The gun is not on R2 as it is in a gunship, because both the throttle and the stick are needed all the time; the first flight says so on the screen.

## How it is built

- `JetFlight` (shared, no Roblox services): the flight model. Tests: `tests/lune/jet_flight.luau`.
- The pilot's own device flies the jet and tells the server where it is, as with every other vehicle. The server checks speed, walls and the edge of the map, and decides hits, crashes, points and who sits where.
- `JetService` owns a jet for as long as a player is in it, and `AirbaseService` owns the ones the computer flies. Both count towards the same two for each city, so buying one leaves one fewer for the computer, and one that is left in the air is handed over and flown home by `AirWing`.
- `NestService` owns the nests, their eggs and what hatches. How a razorwing flies is in `RazorFlight` (shared, no Roblox services; tests: `tests/lune/nest_contract.luau`), on the same steering as the computer's jets (`AirWing.Steer`). The numbers are in `NestContract` and `BroodContract`.
- The server sends nothing a client could not draw by itself: it moves one plain part for each razorwing, and clients hang the body on it.
- `ActiveVehicleId` and its kind are used as for tanks and gunships, so everything that asks whether a player is in a vehicle keeps working.

## Order of work

1. The airbase can be taken, with its guns.
2. A jet from purchase to jumping out, on all three maps and all three kinds of controls.
3. The nest and what comes out of it, with the computer's kaiju using it.
4. The computer's pilots: from two sides at once, and after the creatures from the nest. *Built:* the second of a city's two takes on whatever flies for the kaiju, the first only what is right beside it, and both come round to the side the other one, or a commander's jet, is not on. *Left out on purpose:* breaking off when the kaiju winds up. The owner wants planes to be reasonably easy to catch.
5. Cards, markers, sounds and ten languages.
6. Balance in the lab, a fresh game critic, a bug review, and tests with several players.

## Not in this version

Landing by hand, several kinds of jet, choosing weapons, and dogfights between players.
