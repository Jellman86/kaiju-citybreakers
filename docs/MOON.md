# The Moon

Status: **a full third level.** It began as a trial patch on 2026-12-26; the owner tried it, liked it and asked for a whole level with nothing borrowed from the other two maps. No player outside the project has played it yet.

It answers one question the other maps do not: what does a kaiju do where nothing weighs much?

## What is there

| Part | What it does |
| --- | --- |
| The ground | 5120 studs across and curved: it falls away from the middle, so a dome comes up over the horizon. Craters, dark plains, black sky, stars, a blue planet. |
| Gravity | A third of normal. The real one is a sixth, which leaves people hanging in the air. |
| Four cities under domes | Moon Gardens, Deep Dig, Rocket Port and Echo Station. Each has its own buildings and core. Inside, commanders and vehicles have normal weight. A kaiju is as light in there as outside. |
| Four camps | Food for a kaiju that has not evolved, as the towns are on the island. |
| Broken glass | The air rushes out: cars tumble to the hole and commanders on foot are thrown that way. 1% of their health at most, like the flood in The Deep. |
| Power station | It also makes the city's gravity. When it falls, the city is as light as the rest, which helps the commanders' jetpacks as well as the kaiju. |
| Wild places | Crystal Garden, Fallen Star, Lost Landers. |
| Lair | The Great Crater, in the middle. |
| Streets | Their own cars, haulers, buses, lamps, cargo and vehicle works. |

## The ground inside the domes

| City | Between the streets and the glass | Landmark in the middle |
| --- | --- | --- |
| Moon Gardens | Beds in rings under warm lamps, orchards, rows of crops, ponds, on grass | Sky Garden: planted plates round a stem |
| Deep Dig | Two open-cast workings: stepped banks round a pit with a haul road up them and a digger inside, open towards the street, with a spoil bank behind; ore heaps between walls, a conveyor, silos, rails, amber work lights, on rust-red earth | Head Frame: the winding wheel over a shaft |
| Rocket Port | Landing pads with ringed lights and blast walls, fuel tanks, pipes, a crawler on its track, cargo, on concrete | Starship beside its tower |
| Echo Station | Dishes of several sizes that all look at the blue planet, mirrors, cables, cabins, on frost | Great Dish |

Every city also has a walk along the wall, with lamps, benches and planters.

- **What stands where** is worked out in `src/shared/World/MoonGrounds.luau` from the city's own seed. Each city's recipe (what, how many, how big, which colours) is one entry in the `RECIPES` table there. A plot goes only where there is room beside the streets, blocks, guns, factory, power station, airbase, spawns and roads out; `tests/lune/moon_grounds.luau` checks it.
- **It is drawn on each player's device** (`src/client/World/MoonGroundsScene.luau`), near the camera only: at most 350 parts and 12 lights to a city, none with shadows, and nothing that runs every frame. Both limits are provisional. The kaiju treads it flat.
- **What is solid is on the server too** (`src/server/Services/MoonCoverService.luau`): the banks, silos, tanks, walls, cargo, and the foot and mast of the big dishes, as plain parts nobody sees, at most 100 to a city. They are in the same group as the walls of small houses, so people, vehicles, shots, beams, rocks and sight stop at them and a kaiju does not. When it treads on one the server takes it away for everybody, until the next round. No gun or mine can stand on one. The face of a dish is not solid, because a helicopter would get caught under it. Computer-driven tanks keep to the roads and do not feel for it. `tests/lune/moon_cover.luau` drives every kind of vehicle at every one of them.
- **The landmark is a real building** in the place of the tallest round one near the middle, so it can be smashed.

## Perigon

A thin grey thing with a big head, long fingers and black eyes. Its name is a working one: the owner's children choose the final name, after a check that nobody else uses it. Two web searches on 2026-12-27 found no monster, game or Roblox place called Perigon.

- **Stars** (R, X or Square): twelve small stars that fall out of the sky after whatever flies, and after tanks and guns if nothing does. The owner asked for something it can shoot.
- **Leap** (jump): up to 780 studs, which is right over a city. A mark on the ground shows where it will land and it crushes what is there. 9 seconds between leaps. It goes through the glass of a dome.
- **Lift** (F, RB or R1): everything within 104 studs flies up, hangs, then slams back down: cars, tanks, guns, people. 12 seconds between uses.
- **Grey pack:** Greylings, which would rather have a commander than a gun, and Gloamlings, eyes that drift over the roofs. Grown ones are the Longfinger, which blinks from place to place, and the Nightgaze, whose stare stops a gun or a crew.
- **Four forms** in moonlight, ice, violet and rose, with floating stones, then more arms, then a broken halo.

## Two places the aliens left

- **The Alien Wreck:** a ship broken in two across a crater, violet light in the cracks. First there gets the ray gun, or a star heart.
- **The Alien Nest:** tall glowing pods with an alien asleep in each, in green mist. First there gets BLIP, a robot friend, or a giant for the pack.

They are asleep and not dead, on purpose: see [DECISIONS.md](DECISIONS.md).

## What commanders have

| Vehicle | What it does |
| --- | --- |
| Moon rover | Has gas thrusters. KICK throws it about 30 studs up, higher off a ramp or the rim of a crater. |
| Hopper | The helicopter's place: four clusters of small thrusters and no blades. |
| Tether gunship | A hit puts a cable on the kaiju for 5 seconds: no leaping, and one already in the air is pulled down. A charge tears it. 7 seconds before the next can catch it. |

Everybody wears a helmet. When a dome breaks, its air rushes out of the hole and takes the cars with it.

Units, guns and the kaiju's marks follow the same rules of sight as on the other maps.

## Numbers

All provisional. They are together in `src/shared/MoonRules.luau`, and the Lift's are in `Config.Combat`.

## Approaches considered

1. **A tiny flat arena.** Quickest, but says nothing about the curve or about travelling by leaps, which is most of the idea.
2. **A third map in the real game** (chosen). Uses the rounds, cities, vehicles and computer players there are, so a round on it is a real round.
3. **A round planet to walk on.** Every system here takes down to be down. It would be another game.

## What we hope is true, and how to tell

| Hypothesis | What to look for | Provisional pass |
| --- | --- | --- |
| Leaping is the fun part | How often the kaiju leaps when it does not have to | More than 4 leaps a minute, and somebody laughs |
| The leap can be answered | Commanders use the mark to get away, and the cable | At least 1 leap in 4 misses or is pulled down |
| Low gravity is not sluggish | "It takes ages to come down" | Nobody says it unasked twice |
| The rover is worth taking | Rover or hopper used rather than walking | Both players take one without being told |
| Losing gravity is noticed | They say or show that the city changed | One player out of two |
| The four cities can be told apart | Ask which city they are in, without the sign | 3 right out of 4 |
| It is a place of its own | "This is just the underwater one again" | Nobody says it |

Ask afterwards: best bit, worst bit, would you vote for it again?

## Left for later

- The Slinger (a launch rail that works), The Long Crack (a canyon), an eclipse in the last minute.
- A test on a real iPad and PlayStation. Both have only been simulated.
