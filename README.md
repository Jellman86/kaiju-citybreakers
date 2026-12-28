# Kaiju Citybreakers

An asymmetric Roblox action-defence game where one giant original kaiju marches against up to four City Commanders across three four-city maps: an island, the sea floor and the moon.

![Brontide, evolved, burning through Central City at night, on the PlayStation layout](docs/images/brontide-night-playstation.jpg)

## What the game is

Kaiju Citybreakers pits one kaiju player against up to four human City Commanders in rounds of up to fifteen minutes on servers of up to six players. Players wait on a lobby ship above the world, where they can sit, watch an active round through viewing scopes or on the battle screen, or step onto the play pad to join the next round.

Stepping onto the pad opens a three-step chooser: vote for a map, choose Kaiju or Commander, then pick a kaiju (for that map) or a city to defend. If more than one player asks to be the kaiju, a fair shuffle bag picks one, giving priority to whoever has waited longest. Nobody is forced to play or forced to be the kaiju.

Solo play works on either side. A lone kaiju faces three computer-run cities, while a lone commander faces a computer-run kaiju. In solo rounds the computer adjusts one step harder after a win and one step easier after a loss. Late joiners in the lobby can drop into an active round as a commander while fewer than four commanders are playing and at least 20 seconds remain.

Every active city core is behind a shield that its power station holds up. Two guns guard the station from the first second, which buys commanders time to get into their free tank, capture starter guns, and set up defences. The kaiju starts too weak to hurt any of it: it has to eat its way to its first evolution in the towns before a city can be harmed. Once the station falls, the core can be broken. In smaller games, each core takes less damage per hit (40% with one core, 60% with two, 80% with three, and 100% with four).

## Playing each side

### Being the kaiju

The kaiju has one large health bar for the round and wins by destroying every active city core before time runs out. Smashing towns, buildings, guns, and vehicles builds energy for two things:

- **Evolutions:** for 140, then 240, then 380 energy, pick one of three upgrades across Siege, Juggernaut, and Mobility branches. The first one makes it strong enough to attack a city. After each it rests for 60 seconds, and hitting cores does not count towards the next. Every evolution gives the kaiju a new form: other colours, new growths, a bigger body and bigger-looking attacks.
- **Packs:** spending 90 pack energy calls four smaller creatures (up to eight active at once, or twelve with a free one from a wild place) that hunt guns, units, and commanders and return more energy when they break things.

Breaking a city core heals the kaiju (22% base, or 35% plus 400 max health with Core Feast). Every kaiju also carries two bright yellow spots, marked for commanders, that take 2.5x damage from a commander's own aim and knock the kaiju off its feet when broken.

### Being a City Commander

Commanders win by bringing the kaiju's health to zero or keeping at least one city core standing until the timer ends. Each commander starts with 150 personal points, earns more from captures, combat, supply crates, and city upkeep, and spends them in two places:

- **Defences:** capture starter guns, build up to eight guns of your own (Machine gun, Minigun, Cannon, or Rockets) on streets or intact rooftops, upgrade them through three tiers (a tier-3 rocket launcher fires straight up and hits from above), or man any unoccupied allied gun directly. Destroyed guns leave wrecks for the rest of the round. Emergency core repair costs 180 points on a 30-second cooldown.
- **Factory console and vehicle station:** your city's factory is open from the start. You arrive beside its vehicle stand and it builds you a free tank. It builds three tiers of units (capacity 3, 5, and 7) and sells hand weapons. Units include Scout drones (Sea drones in The Deep), Tanks, Gunships (Attack subs in The Deep), and a Siege tank, all guided by a shared Defend or Strike order. Commanders can board any free tank, gunship, submarine, or hub transport (buggies and rescue helicopters or transport subs) directly. If the kaiju destroys a factory, rebuilding a depot in the ruins costs 200 points.

Commanders carry a jetpack (2.8 seconds of thrust, refilling on solid ground in 1.5 seconds) to reach rooftops and escape ground attacks. Four hand weapons are available: the free Blaster, Longshot rifle (80 points), guided Rocket launcher (120 points), and Laser pointer (160 points), which calls help after 2.4 seconds of steady lock: bombers on Storm Island, an attack submarine in The Deep, a warship in orbit on The Moon. A hit throws the kaiju. A downed commander waits 15 seconds (rising by 5 seconds per knockdown to 30 seconds). If a city's core falls, its commander evacuates to a surviving city and keeps their personal points.

### What makes one round unlike the last

- **An outpost outside every lair**, so that a kaiju has something to smash in its first ten seconds.
- **Two treasures on every map**, once a round, for whoever is there first: a rail gun, a storm trident, an alien ray gun or a robot friend for a commander, and a new power or a giant that fights beside it for a kaiju.
- **Getting close:** commanders can climb on the kaiju's back, ram it with anything they drive and lay mines in its way. A kaiju can sprint, roar, topple towers on to guns, pick up cars, commanders and lumps of building, and tear out a core that is nearly broken and throw it. Away from the cities it heals fast.
- **LAST STAND!** when one city is left, and **LAST MINUTE!** when the clock is nearly out.
- **A run of four rounds** in which the later ones bring surprises (NIGHT RAID, METEOR SHOWER, LOW GRAVITY and others), and the last one is THE BIG ONE. The next round starts by itself, and its surprise is named beforehand.
- **Two games:** Core Attack, or Total Destruction, where the whole city has to go.

## Maps, kaiju, and cities

All three maps are generated from a seed in `src/shared/World/WorldPlan.luau` and live in the same server so switching between rounds needs no teleport.

| Map | Kaiju (lair) | Special and power | Pack | Cities (core perk while intact) |
| --- | --- | --- | --- | --- |
| **Storm Island** (four cities, nine towns, harbour, mountains) | **Brontide** (Storm Peak) | Lightning beam (4s sweep), Thunder clap stun | 3 Zaplings, 1 Stormwing | **Arc Power Plant** (guns fire 20% faster), **Central City** (cities earn 35% more points), **Azure Harbour** (vehicles 25% tougher, free transports return 2x faster), **Titan Fortress** (cores heal slightly when hit) |
| **Storm Island** | **Tecton** (The Old Quarry) | Rock barrage (9 boulders), Quake (3 ground rings) | 2 Craglings, 2 Rumblers | Same four Storm Island cities |
| **The Deep** (sea floor, four domed cities, four outposts) | **Maelgrim** (The Rift) | Freezing beam (4s sweep), Whirlpool pull and burst | 2 Snaplings, 2 Raylings | **Vent Works** (guns fire 20% faster), **Pearl Haven** (cities earn 35% more points), **Lantern Bay** (vehicles 25% tougher, free transports return 2x faster), **Fort Fathom** (cores heal slightly when hit) |
| **The Moon** (low gravity, four domed cities, four camps, craters) | **Perigon** (Great Crater) | Leap (up to 780 studs, over a whole city), Lift (throws up everything near it) | 3 Greylings, 1 Gloamling | **Moon Gardens** (cities earn 35% more points), **Deep Dig** (guns fire 20% faster), **Rocket Port** (vehicles 25% tougher, free transports return 2x faster), **Echo Station** (cores heal slightly when hit) |

## Pictures

| | |
| --- | --- |
| ![Maelgrim outside the dome of Pearl Haven in The Deep](docs/images/maelgrim-the-deep.jpg) | ![Perigon breaking into the dome of Moon Gardens](docs/images/perigon-breaks-a-dome.jpg) |
| ![The three posters of an evolution, on the PlayStation layout](docs/images/evolve-playstation.jpg) | ![Flying a hopper in Moon Gardens, on the PlayStation layout](docs/images/moon-hopper-playstation.jpg) |
| ![Start of a round as a commander in Azure Harbour](docs/images/commander-start.jpg) | ![Flying the free helicopter over Azure Harbour](docs/images/helicopter-azure-harbour.jpg) |
| ![The lobby, with all four kaiju round the PLAY pad](docs/images/lobby.jpg) | ![Choosing a city to defend on the moon](docs/images/pick-a-city.jpg) |
| ![The last minute of a round, with Tecton in its last form](docs/images/last-minute.jpg) | ![The outpost outside Maelgrim's rift in The Deep](docs/images/deep-outpost.jpg) |
| ![Tecton, evolved, breaking the core of Azure Harbour](docs/images/tecton-at-the-core.jpg) | |

## Controls

On-screen prompts adapt automatically to keyboard and mouse, Xbox controllers, PlayStation controllers, and touchscreens. The words follow the player's Roblox language: English, Spanish, Portuguese, French, German, Italian, Polish, Turkish, Indonesian, Japanese and Korean ([how it works](docs/LOCALISATION.md)). No native speaker has checked the translations yet.

| Action | Keyboard and mouse | Controller (Xbox / PlayStation) | Touchscreen |
| --- | --- | --- | --- |
| Move and look | `WASD`, mouse look, scroll wheel zoom | Left stick move, right stick look | Left thumbstick, drag view |
| Interact (boards, shops, vehicles, guns) | `E` (`U` to upgrade a gun) | `X` / `Square` (`Y` / `Triangle` to upgrade) | Tap prompt button |
| Kaiju Smash | Left click or `E` | `RT` / `R2` | `SMASH` |
| Kaiju Jump | `Space` | `A` / `Cross` | `JUMP` |
| Kaiju Sprint | Hold `Shift` | `L3` | `SPRINT` |
| Kaiju Charge | `Q` | `LT` / `L2` or `B` / `Circle` | `CHARGE` |
| Kaiju Special (Beam / Rocks / Leap) | `R` or right click | `X` / `Square` | `BEAM` / `ROCKS` / `LEAP` |
| Kaiju Power (Thunder / Quake / Whirlpool / Lift) | `F` | `RB` / `R1` | `THUNDER` / `QUAKE` / `WHIRLPOOL` / `LIFT` |
| Kaiju Roar | `C` | D-pad left | `ROAR` |
| Kaiju Call pack | `G` | `LB` / `L1` | `PACK` |
| Kaiju Grab and throw a car, a vehicle, a commander or a lump of building | `T` (left click also throws) | `Y` / `Triangle` (`RT` / `R2` also throws) | What it will take, such as `GRAB CAR` or `TANK` / `THROW` |
| Commander Wriggle out of the kaiju's fist | `Space`, again and again | `A` / `Cross` | `JUMP` |
| Kaiju Pick evolution | `1`, `2`, `3` | D-pad left, down, right | Tap card |
| Commander Fire (on foot, vehicle, or gun) | Left click or `F` | `RT` / `R2` | `FIRE` |
| Commander Careful aim (on foot) | Hold right click | Hold `LT` / `L2` | Drag view |
| Commander Swap weapon | `Q` | `RB` / `R1` | `SWAP` |
| Commander Taunt (on foot, standing still) | `T` | D-pad left | `TAUNT`, while standing still |
| Commander Jetpack | Hold `Space` | Hold `A` / `Cross` | Hold jump button |
| Commander Build a gun or lay a mine | `1` to `5` pick, click or `Enter` place, `X` or right click cancel | D-pad right cycle, `RT` / `R2` place, `B` / `Circle` cancel | Build tray, `PLACE` / `CANCEL` |
| Commander Unit order (Attack / Guard) | `G` | D-pad down | On-screen order button |
| Commander Repair core (near core) | `H` | D-pad left | `REPAIR CORE` |
| Vehicles, gunships, and subs | `WASD`, `Space` up, `C` or `Ctrl` down, right click or `R` missiles, `E` get out | Left stick, `A` / `Cross` up, `LB` / `L1` down, `LT` / `L2` or `X` / `Square` missiles, `B` / `Circle` get out | Thumbstick, `FIRE`, `MISSILES`, `UP`, `DOWN`, `GET OUT` |
| Manned gun | Left click or `F` fire, `E` get off | Right stick aim, `RT` / `R2` fire, `B` / `Circle` get off | `FIRE`, `GET OFF` |
| Tactical map / Settings | `N` map, `M` settings | D-pad up map, `Select` / Touchpad settings (`B` / `Circle` closes) | Minimap / gear button |

Transport helicopters in hubs also accept `RT` / `R2` to climb and `LT` / `L2` to descend on controllers.

## Current status

The game is in early family playtesting and pre-release development.

- **Human tests so far:** six small family playtests, on versions 25, 27, 30, 32, 35 and 36, on PlayStation and a tablet. They are recorded in [docs/PLAYTESTS.md](docs/PLAYTESTS.md).
- **Studio-only so far:** everything newer than version 36, and most of The Deep and its submarines, have been checked with scripted Studio runs and the Roblox Device Simulator (PlayStation 5, iPad 9th generation, and Galaxy A06 layouts), not by people on real devices.
- **Still open:** physical iPad and phone frame-rate and memory measurements, real-ear sound mix review, multi-commander balance with human players, and Roblox's age-rating evaluation (see [docs/RELEASE.md](docs/RELEASE.md)).

## How to run it

Install [Git LFS](https://git-lfs.com/), [Rokit](https://github.com/rojo-rbx/rokit), and [Roblox Studio](https://create.roblox.com/). From the repository root:

```bash
git lfs install
git lfs pull
rokit install
rojo plugin install
./scripts/check.sh
```

Then open the generated `build/KaijuCitybreakers.rbxlx` directly in Roblox Studio and press Play. For live script sync, run `rojo serve` and connect the Rojo plugin in Roblox Studio (note that `default.project.json` restricts `rojo serve` to the configured place via `servePlaceIds`).

## How it is tested

- **Static checks and build (`./scripts/check.sh`):** runs repository standards checks (`scripts/check-standards.sh`), StyLua formatting, Selene linting, `luau-lsp` missing-key checks (`scripts/check-keys.sh`), the unit tests below, and a full `rojo build` into `build/KaijuCitybreakers.rbxlx`. GitHub Actions runs this script on every push and pull request.
- **Standalone Luau unit tests (`tests/lune/`):** 89 Lune suites. Most test pure modules (rules, balance and the computer's decisions), `localization` checks the translations, and `compiles` compiles every script as Roblox would. Run each with `lune run tests/lune/<name>.luau`.
- **Multi-client Studio regressions:** `src/server/Tests/MultiplayerDestructionRegression.luau` runs two-to-four-client scripted rounds through `StudioTestService` on all three maps (`KaijuLivingIslandV10Rounds`, `KaijuLivingIslandV10Siege`, and their `Deep` and `Moon` variants). See [docs/MULTIPLAYER_TESTING.md](docs/MULTIPLAYER_TESTING.md).

## Repository layout

- `src/shared/` - `--!strict` Luau contracts, configuration, rules, and `World/WorldPlan.luau`.
- `src/server/` - authoritative services, world builders, AI (`KaijuMind`, `UnitTactics`), and Studio test harness.
- `src/client/` - input (`ActionPad`), HUD, cameras, effects, and per-feature controllers.
- `src/world/` - Git LFS Roblox model files for city kit meshes, kaiju meshes, props, and legacy feel-lab sources.
- `assets/` - Blender source files (`assets/blender/`), store art, and `ASSET_REGISTER.md`.
- `tests/lune/` - standalone Lune tests for pure gameplay rules.
- `tools/balance/` - prints what every weapon is worth and plays whole rounds on paper, from the game's own numbers. `compare.luau` tries other numbers without touching the game.
- `scripts/` - check, key-check, map-capture, and release-preparation scripts.
- `docs/` - standards, design docs, playtest log, decision log, and historical records.

## Documentation

See [docs/README.md](docs/README.md) for the complete index, including which documents describe the game as it is now and which are historical records. Key starting points:

- [Project standards](docs/PROJECT_STANDARDS.md) - normative policy on budget, IP, security, and evidence.
- [Game design](docs/GAME_DESIGN.md) and [Technical design](docs/TECHNICAL_DESIGN.md) - rules and architecture.
- [Playtest log](docs/PLAYTESTS.md), [Decision log](docs/DECISIONS.md), and [Changelog](CHANGELOG.md) - recorded evidence and history.
- [Contributing](CONTRIBUTING.md), [Security policy](SECURITY.md), and [Release process](docs/RELEASE.md).

## Licence and free-only policy

The icons in the game's menus come from [game-icons.net](https://game-icons.net) by Lorc, Delapouite, Sbed, Skoll and Quoting, under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). They were turned white and put on one sheet.

No open-source licence has been granted for this repository yet. Public visibility does not grant reuse rights; see [docs/PROJECT_STANDARDS.md](docs/PROJECT_STANDARDS.md).

The project has a hard £0 implementation budget. Every tool, dependency, and asset used to build it is free, original, or commercially usable at £0 with no protected entertainment IP.
