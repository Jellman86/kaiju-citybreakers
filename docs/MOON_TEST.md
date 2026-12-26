# Moon test patch

Status: **a trial, switched off in the game.** Branch `feat/moon-test`. It answers one question before any more is made: is jumping about in low gravity fun, for the kaiju and for the commanders?

## How to try it

```sh
./scripts/check.sh            # or the same checks on another machine
./scripts/build-moon.sh       # writes build/KaijuCitybreakers-moon.rbxlx
```

Open that file in Studio and press Play. The Moon is the third map on the PLAY pad and Perigon the fourth kaiju.

The normal build has no moon: not planned, not built, not offered, no fourth kaiju. `local MOON_OPEN = false` stands in `WorldPlan`, `MapRoster` and `KaijuRoster`, and `tests/lune/moon_test.luau` fails if any of them is turned on. `build-moon.sh` turns them on in a copy. Never publish that copy over the live game.

## What is in it

| Part | What it does |
| --- | --- |
| The moon | 5120 studs across and curved: the ground falls away from the middle, so a dome comes up over the horizon. Craters, dark plains, black sky, a blue planet. |
| Gravity | A third of normal. The real one is a sixth, which leaves people hanging in the air. |
| Domes | Normal gravity inside, for commanders and vehicles. A kaiju is as light in there as outside. |
| Broken glass | The air rushes out: cars tumble to the hole and commanders on foot are thrown that way. 1% of their health at most, like the flood in The Deep. |
| Power station | It also makes the city's gravity. When it falls, the city is as light as the rest, which helps the commanders' jetpacks as well as the kaiju. |
| Perigon | Brontide's body for now, with **Meteor Leap** in place of the beam: up to 430 studs in about three seconds, a mark on the ground where it will land, and a blast there. |
| Moon rover | The buggy, with thrusters. KICK throws it about 30 studs up, higher off a ramp or the rim of a crater. |
| Hopper | The helicopter, with four thrusters instead of blades. |
| Tether gunship | The gunship. Its hit puts a cable on the kaiju for 5 seconds: no leaping, and one already in the air is pulled down. A charge tears it. |
| The computer's kaiju | Leaps over long distances and onto what it is after, keeps out of domes while it is young, and tears the cable after a moment. |

Two cities (Moon Gardens, Rocket Port), three camps, two wild places, one lair.

## Approaches considered

1. **A tiny flat arena.** Quickest, but says nothing about the curve or about travelling by leaps, which is most of the idea.
2. **A smaller third map in the real game** (chosen). Uses the rounds, cities, vehicles and computer players there are, so a round on it is a real round. It cost more places in the code that had to learn there is a third map.
3. **A round planet to walk on.** Every system here takes down to be down. It would be another game.

## Numbers

All provisional; none has been played by a person yet. They are together in `src/shared/MoonRules.luau`.

## What we hope is true, and how to tell

| Hypothesis | What to look for | Provisional pass |
| --- | --- | --- |
| Leaping is the fun part | How often the kaiju leaps when it does not have to | More than 4 leaps a minute, and somebody laughs |
| The leap can be answered | Commanders use the mark to get away, and the cable | At least 1 leap in 4 misses or is pulled down |
| Low gravity is not sluggish | "It takes ages to come down" | Nobody says it unasked twice |
| The rover is worth taking | Rover or hopper used rather than walking | Both players take one without being told |
| Losing gravity is noticed | They say or show that the city changed | One player out of two |

Ask afterwards: best bit, worst bit, would you vote for it again? If leaping is not the best bit, stop here.

## Not done on purpose

- Its own kaiju body, voice and pack; a name chosen by the boys and checked for being taken.
- The Slinger (a launch rail), The Long Crack (a canyon), hover tank and crawler, eclipse in the last minute.
- Its own wild places: both use the standing stones of the island for now.
- Translations: the moon's words are in English only and not in `strings.csv`. They must be before it can open.
- Its own picture on the map card.
- A device test: no iPad or PlayStation has run it.
