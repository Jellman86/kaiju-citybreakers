# Game design: Kaiju Citybreakers

Major design claims and provisional playtest gates are traced in [RESEARCH.md](RESEARCH.md). This document defines the target game experience; [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) turns it into an ordered, milestone-gated build specification.

## One-sentence pitch

One player selected via a fair draw becomes a giant original kaiju marching across one of three four-city maps (Storm Island, The Deep or The Moon) to smash distinct cities and their unique cores, while up to four human commanders capture and place ground and rooftop guns, upgrade defences with personal points, and pilot allied guns, tanks, buggies, gunships, or submarines to stop the monster.

## Audience, rating, and primary hardware baseline

- **Primary audience:** Roblox players roughly 9–15 who enjoy giant monsters, city destruction, base/tower defence, vehicle piloting, and asymmetric multiplayer.
- **Secondary audience:** parents and older players who enjoy short, high-stakes tactical action rounds.
- **Content target:** Minimal or Mild. Stylized destruction, robot/automated vehicles, safe pilot ejection (with parachute/no fall damage from height), and kaiju knockdowns; zero gore and zero realistic civilian harm.
- **Primary hardware baseline:** **Reasonably modern consumer tablets (mainstream iPads) and mid-tier phones**, then keyboard/mouse and gamepad.
  - Target `45–60 FPS` on modern iPads with a hard provisional `>= 30 FPS` floor during multi-building collapse + combat.
  - Strict client memory headroom and pooled transient effects to avoid Roblox iPad out-of-memory crashes across consecutive rounds.

## Product pillars

### 1. Massive scale that makes vehicles essential

The world must feel genuinely colossal (`3,500–5,000+` studs across at full 4-city scale, with a `~80–100` stud kaiju at `>= 14:1` height over `~5.5` stud humans). Humans walk at `16 studs/s` for local block-level action, but crossing a city or reinforcing a neighbour **requires** driving a fast transport vehicle, tank, or helicopter. For the kaiju, marching between cities is a fighting **strife** across bridges, passes, and outward interception waves—not an instant hop.

### 2. Dynamic-feeling destruction as the main verb

Breaking buildings isn't decoration: it feeds the kaiju's visible **Bio-Energy** meter, opens routes, cuts defender city upkeep, and **collapses any player-placed rooftop turrets** mounted on that building. Hero skyscrapers use **modular structural-chunk destruction** (breaking where struck and toppling upper floors when base supports fail) while peripheral blocks stay lightweight staged structures so iPads stay smooth.

### 3. Two-stage match rhythm: mobilize, then hold the line

Every round eliminates early-game idle downtime through a clear two-stage rhythm:
- **Stage 1: Mobilisation and Frontier March (up to 150s):** Nothing is on a clock. **The kaiju is young:** until its first evolution it cannot hurt a city's buildings, station or core (`CityCoreService:IsKaijuYoung`), so it has to raid towns first. Each core is shielded for as long as its city's power station stands (`CoreShield`), and a tier-1 rocket launcher and a tier-1 machine gun beside the station are on from the first second. The stage ends with the first blow on a station, or after `150` seconds (`Config.Round.Stage1MobilizationSeconds`); it sets the music and how often crates fall. Defenders race across their city (on foot, by jetpack, or in a hub transport) to the free tank at their factory and to capture starter guns, buy early units and weapons, and place extra street or rooftop guns. Simultaneously, the kaiju leaves its lair, smashes outlying towns and patrols for energy (buildings in a town give twice as much, `WorldPlan.TownEnergy`), takes the first Evolution that opens the cities, and begins its march.
- **Stage 2 — City Siege & Escalation:** Each core stays shielded for as long as its city's **power station** stands (`CoreShield`, `WorldPlan` block `Power`). The kaiju breaks into a city, finds and breaks the station, and only then can touch the core. Defenders have two things to hold and time between them, while they pilot turrets, tanks, and helicopters, dispatch outward interception waves, reinforce neighbours, and rally to surviving cities when cores fall.

### 4. Own your city, then evacuate and rally—without griefing

Each defender owns a distinct city and their own **individual point bank**. When a city's unique core collapses, its commander is never eliminated to spectator mode: they receive a catch-up grant, open a quick map picker, choose a surviving city, and airlift/teleport there—**keeping their own personal points** rather than merging into a shared host pool.

### 5. Command or pilot anything

Allied turrets, tanks, fast transports, and helicopters run automatically under server AI or wait ready at city hubs, and any living defender can hop straight into an unoccupied allied unit using one consistent aim reticle—turning the tide through direct skill.

### 6. Fair, replayable rounds—zero pay-to-win

A fair **shuffle bag** picks the next kaiju from the players who asked to be one, and whoever has waited longest goes first. Nobody is made to be the kaiju, or to play at all. Paid Kaiju priority or gameplay stat advantages are permanently prohibited; any future optional Robux features are strictly kind, transparent cosmetics or private-server friend tools (see [MONETIZATION.md](MONETIZATION.md)).

---

## Lobby, waiting area, and menu flow

### Command deck (somewhere to stay)

Players arrive on a wide deck above the island, and come back to it between rounds. Nobody has to join a game: the deck has seats, a big screen with the live battle map, and scopes that open the watch camera.

- **PLAY pad:** stepping on it opens four short steps. Vote for a map and a game (Core Attack or Total Destruction), choose kaiju or commander, then choose either which of that map's kaiju to play or which city to defend (`CityDraft`). The choice is locked in, shown on a card, and can be changed until the draw.
- **The draw:** the map with the most votes wins. The kaiju is drawn from everybody who asked for one. If nobody did, the computer plays it. A round needs one player in line.
- **Kaiju belong to maps** (`MapRoster`), and each has its own lair: Tecton breaks out of a quarry, Brontide comes down from a storm-struck peak, Maelgrim wakes in a rift on the sea floor, and Perigon stands up in a crater on the moon.
- **Arriving during a round:** a player who asks for commander joins at once if a city is free. Anybody else is in line for the next round and can watch.
- **HOW TO PLAY button:** a picture tutorial.

### Core UI screens (iPad-first, icon-driven, minimal text)

1. **Reveal (7s):** who the kaiju is, which kaiju it is, and the city each commander defends (`Config.Round.RevealSeconds = 7`).
2. **In-Round HUD:**
   - *Shared top bar:* Round timer, surviving city core icons (intact / under attack / destroyed), Kaiju health bar, and an **always-on Kaiju horizon threat marker** (never gated behind a perk). Each side has its own look: [ART_DIRECTION.md](ART_DIRECTION.md).
   - *Kaiju HUD:* Bio-Energy meter, Smash / Jump / Charge / Special (Beam or Rocks) / Power (Thunder, Quake, or Whirlpool) / Pack controls, a small Roar button out of the way of the thumbs, the **evolve meter** in the middle of them, which opens three posters when it is full (`1`/`2`/`3`, D-pad, or tap), HIDDEN / NOTICED / SPOTTED by its health, a chain count, and one small goal at a time.
   - *Commander HUD:* Personal Points, **Turret Build Tray** (Machine Gun / Minigun / Cannon / Rocket with cost + ground/rooftop ghost preview), **Unit Order** toggle (`Defend` / `Strike`), **Tactical Map** toggle (`N` / D-pad up), jetpack fuel and weapon indicator, Taunt (on touch only while standing still with nothing else to press), and contextual unit pilot controls (`FIRE`, `MISSILES`, `UP`/`DOWN`, `GET OUT`).
   - *Aiming:* everybody aims with a crosshair in the middle of the view. Commanders are seen over the shoulder, and hold L2, LT or right mouse for careful aim.
   - *Controls:* only the buttons of the device in use are ever drawn.
   - *Both sides:* one goal at a time, as a small card and a marker in the world, naming the buttons of the device in use. It can be switched off in Settings.
3. **Evacuation Map Picker:** Opens automatically when a defender's city core collapses; shows surviving cities, core HP, and defender counts; tap a city for immediate emergency airlift with brief spawn protection.
4. **Round Results and Auto-Rematch (5s finale hold + 20s results):** The winner is in the picture behind it: the kaiju in the ruins, or the commanders in front of what they brought down or saved. Who won, a title for what this player did best, their four best numbers with NEW BEST on any record of this visit, the best kaiju and commander when there are several players, return to the command deck, and a PLAY AGAIN button that keeps the last choices.
5. **Settings Drawer:** Volume sliders, **Reduced Effects / Camera Shake**, iPad/mobile comfort hints, and a visual controls card.

---

## Server size, round rules, and edge cases

- **Server capacity:** Maximum **6 players** (`1` Kaiju + up to `4` active City Commanders; a 6th player or mid-round joiner stays on the command deck to watch or wait in line).
- **Round duration:** `11` minutes plus one for each city in play (`RoundLength`): 12 minutes with one city, 15 with four. It is a limit; most rounds should be decided before it.
- **A small kaiju is worth hunting:** until its first evolution every hit on it pays a commander double. Once a commander holds three guns the goal card sends them after it; building comes first. Until then guns take only `30%` of what it and its pack deal (`EconomyContract.YoungKaijuGunDamage`).
- **When a city falls** every commander who was defending it gets `300` points to start again with, and is asked where to go next. In Total Destruction the question waits `4.5` seconds so they can watch it come down.
- **Power stations:** one in every city, well away from its core. Destroying it takes the core's shield down for the rest of the round, pays `40` Bio-Energy once and heals the kaiju by `8%`. Its commander can repair it like a core while it stands.
- **Wild places:** three on each map, away from the cities (`WorldPlan.WildPlaces`, `WildRules`). One wakes `35` seconds into the round, never the one nearest the kaiju, and stays awake for `95`, or until a side takes it; the next follows `35` seconds later. A kaiju in the ring for `5` seconds heals `18%`, gains `60` energy and gets a free pack, one step further grown than its own. Commanders holding the ring for `11` seconds between them earn `500` points each for those in it and `200` for the rest. A kaiju within `110` studs stops them getting on. Nothing in a wild place can be broken: cities are for smashing, wild places are home.
- **Treasures:** two more places on each map hold one prize for each side, once a round, for whoever is first (`TreasureRules`, `TreasureWords`). Storm Island: the Crashed Plane (rail gun, or fire fists) and the Old Guardian (a robot friend, or a giant for the pack). The Deep: the Sunken Temple (storm trident, or stone skin) and the Giant Bones (robot friend, or giant). The Moon: the Alien Wreck (ray gun, or star heart) and the Alien Nest (robot friend, or giant). They last until the end of the round.
- **Getting away:** the kaiju sprints for up to `6` seconds (`KaijuSprint`), and out in the country, `110` studs from the last houses, it heals `3.5%` a second once nothing has hit it for `3` seconds (`KaijuRest`). Commanders are told when it does.
- **The computer's kaiju runs (`RetreatRules`, `KaijuRetreat`):** losing in a city at about `45%` health, it runs to its lair, a wild place or open country `800` to `2,700` studs off, heals to at most `75%`, sets out again `42` to `58` seconds after it ran and comes in from another side. At most twice a round, and never with a core nearly down, with under `150` seconds left or below `14%` health. It keeps `170` seconds for every other city that stands (`Config.AiKaiju.HurrySeconds`): with less than that for the one it is at, it wrecks one stop there and no more, and leaves it for no other. Hits pay double while it runs or rests, and every hit lowers how far it can heal, down to `55%`.
- **Floods:** in The Deep the kaiju has to walk through a city's glass to get in. The sea then fills that dome to the top in `7` seconds, throwing cars about and sweeping people and vehicles along, for at most `1%` of a commander's health (`FloodRules`). It stays full until the next round: cars float to the top, and commanders swim (`SwimRules`). On The Moon the air rushes out of the hole and takes the cars with it (`DomeDebris`).
- **Kaiju health and death:** **One large server-scaled health bar (`10,500` base plus `3,000` per extra city, scaled per kaiju) and no Kaiju respawn.** Destroying a City Core restores `17%` of Kaiju health (`35%` plus `800` max health with Core Feast). If Kaiju HP reaches `0`, **Defenders win immediately**.
- **Core toughness in small games:** With human commanders, each core feels `32%` of each blow of a fist when `1` core is in play, `55%` for `2`, `80%` for `3`, and `100%` for `4`. Everything else the kaiju does counts `1.75` times that, up to all of it (`CoreShield`).
- **LAST STAND (`LastStandRules`, `LastStandService`):** once every city but one has fallen, that city's wrecked guns are up again, free units come out to meet the kaiju in two or three waves and its airbase flies more often. In return what the kaiju breaks counts double for its chain and its big attacks need `60%` of the usual wait. Once a round. Where there is only one city it begins seven seconds after that city's shield is down (in Total Destruction once `35%` of the city is left), with three free units in two waves, no guns put up again and the airbase at its usual pace; the computer's kaiju gets `15%` of its health back and turns on the tanks that come to the rescue for `10` seconds. A red flare goes up where each wave sets out, and the first wave starts `150` to `300` studs from the kaiju if something hides it there.
- **Kaiju win condition:** Destroy **all active City Cores** before the timer expires. If the timer expires with at least one City Core intact, **Defenders win**.
- **Total Destruction (second game mode, `GameMode`):** voted for on the PLAY pad beside the map. A tie goes to whoever missed out last time (`VoteRules`), for the map as well. The core counts as one more big building; stations, shields and the core's stream of light are off. A city is lost once a set share of it is flat (`CityRuin.Share`: `90` buildings' worth, held between `60%` and `80%`, or `85%` if it is the only city), and what is left then falls over `11` seconds. Each building counts by its health, up to a limit, so one tower is not worth a street. A falling building takes `30%` off up to six neighbours. A blow counts for `0.6`, `1.6`, `2.6` or `3.4` times as much with one, two, three or four cities, less in a small one, and what holds up a core for one or two commanders (`CityHelp`) holds up towers but not houses. A commander's repair gives `50%` back to every damaged building still standing, from anywhere in the city. The round is a minute longer for each city. The kaiju still has to evolve once before it can hurt a city, and city perks still last as long as the city.
- **Defender respawn & spawn protection:** Defeated defenders respawn at their own city's fortified bunker (or their evacuated host city) after `15s`, plus `5s` for each further defeat up to `25s`, or always `15s` for the only commander there is (`RespawnRules`), with brief spawn invulnerability so the Kaiju cannot camp a spawn point. The owner asked for a wait of this length so that defeating a commander matters.
- **Sent flying:** a knock-out by the kaiju itself throws the commander 90 to 280 studs, with the camera following and the distance counted. Hits they survive throw them a short way. Nothing else in the game does this (`LaunchRules`, `Launch`).
- **Safe ejection:** When a piloted turret, tank, transport, or helicopter is destroyed, the human pilot is safely ejected with brief invulnerability and **parachute / zero fall damage** from rooftops or altitude.
- **Mid-round disconnects:**
  - If the **Kaiju disconnects**, the round concludes cleanly as a Defender Victory (rather than ripping a human commander out of their city) and starts a fresh countdown.
  - If a **Defender disconnects**, their city seamlessly switches to AI defence until destroyed or round end. Guns belong to a city, and only its own commander can capture them.
- **Solo and low-player-count scaling (hard product invariant):**
  - **1 player (Solo):** Plays as either **Kaiju** against three AI-defended cities, or as a **Commander** against a computer-run kaiju. The computer gets a step easier after a loss and a step harder after a win. A lone kaiju meets cities that take time to wake up, and heals when nothing is hitting it. From minute four on those cities get better guns one at a time (`CityGrowth`), sooner with every round it has won, and the fall of the first city makes four guns better at once in each of the others.
  - **2 players:** `1` Kaiju vs. `1` Human Defender in `1` active city (deterministic city #1).
  - **Commanders against a person's kaiju get help from their cities, the more the fewer they are (`CityHelp`, `CityHelpService`):** free units off the idle factory line, crews that see to guns, power station and core, and buildings that feel less of each blow. Every supply crate also holds parts that make one gun a tier better. The kaiju has `1.15`, `1.2`, `1.2` or `1.25` times the health for one, two, three or four commanders.
  - **Two or more commanders against the computer's kaiju (`TeamTuning`):** its health is `1.4`, `1.7` or `2` times the usual for two, three or four, and moves by `0.08` with every round they win or lose together, three steps at most either way. In Total Destruction it is `1.2` times that.
  - **Every commander starts with their city's factory open and a free tank ready at its stand**, from the very first round (`CityHelpService`, `FactoryService:Grant`). They arrive beside that stand (`FactoryService:StartPlace`), and a newcomer is put in the tank as it rolls out; whoever is knocked out comes back at the hub as before. The first card is JUMP IN YOUR TANK.
  - **3–5 players:** `1` Kaiju vs. `2–4` Human Defenders activating deterministic cities `1..N`. *(During Slice B single-city testing, 2 defenders share 1 city intentionally as the host/guest permissions test.)*

### A run of four rounds

Rounds come in runs of four (`RunRules`): a warm-up, a surprise round, the DOUBLE TWIST and THE BIG ONE. The run belongs to everybody on the server. A crowd of newcomers gets an ordinary round first, and the run waits for them. Nothing of it is saved.

Whoever won most of a run against other players is its **champion**, with a star at their name until the next run ends.

---

## Cities and unique destructible cores

At full scale (4 cities), each city occupies a distinct urban district separated by wide traversal terrain (bridges, highways, ridges, water channels). Commanders choose a preferred city in the lobby (`CityDraft`); ties are drawn and remaining slots rotate through the four cities. Each city houses **one unique destructible core** with a single unmistakable **global** perk while intact so the Kaiju makes real strategic routing choices:

| Activation Order | City / Zone | Unique Core | Global Perk While Intact | Payoff When Destroyed |
| --- | --- | --- | --- | --- |
| 1 | **Arc Power Plant** | **Grid Reactor Core** | All allied guns fire `20%` faster | Blackout pulse; gun cadence drops to baseline + Kaiju heal |
| 2 | **Central City** | **Command Spire** | All surviving cities earn `35%` more points | Skyline collapse spectacle; bonus income ends + Kaiju heal |
| 3 | **Azure Harbour** | **Aero-Naval Hangar** | All vehicles are `25%` tougher and free hub transports return `2x` faster | Halts vehicle durability and respawn bonus + Kaiju heal |
| 4 | **Titan Fortress** | **Aegis Shield Pylon** | All active city cores heal slightly when hit | Drops core shield healing + Kaiju heal |

The table is Storm Island. **The Deep** is the second map, with the same rules and the same four perks: **Vent Works** (Heat Engine, gun speed), **Pearl Haven** (Pearl Light, economy), **Lantern Bay** (Lantern Dock, tougher/faster vehicles), and **Fort Fathom** (Pressure Shield, core healing), each under a breakable glass dome. **The Moon** is the third: **Moon Gardens**, **Deep Dig**, **Rocket Port** and **Echo Station**, where nothing weighs much outside the glass ([MOON.md](MOON.md)). Breaking a dome lets the sea in or the air out.

*(Always-on Kaiju horizon tracking is baseline HUD for every defender—never gated behind Central City's core.)*

---

- **Lock-on (`LockRules`):** what a kaiju's sights are near, they take hold of by themselves, with a bracket on each. Tecton's rocks go after up to four things at once, the beam and a thrown car after one. Whatever flies comes first, and what has somebody in it before what has not. Rocks bend after what they were thrown at and the beam follows it more slowly than a hand could, so a pilot who turns hard gets away. They are told: `LOCKED ON! TURN HARD!`. The server checks every lock it is sent.

## Two-sided economies, manual rooftop placement, and anti-griefing

### Kaiju packs

Broken buildings feed two things: evolutions, and a store of pack energy. A full store calls a pack that is different for each kaiju. It hunts guns, units and commanders, and what it breaks gives energy back. Packs are meant to be easy to shoot: they keep commanders busy, and are not how a kaiju wins. Those that fly would sooner have a gunship than anything else, and bite it twice as hard. Costs and health are provisional (`BroodContract`, `tests/lune/brood_balance.luau`).

A call brings six, and up to twelve may be out at once. The kaiju tells them what to go for, and all three choices are on its screen: **guns** (what they do of their own accord), **people** (they go after commanders and the vehicles they are in) or **city** (straight at the buildings and the core). Whatever hurts one of them is still bitten back.

Each kind has two tiers. The young come first. The kaiju's first evolution brings its first kind up fully grown, and its second the other as well: a bigger body and one trick.

| Kaiju | Young | Grown | Trick |
| --- | --- | --- | --- |
| Brontide | Zapling | Arcfang | Its bite jumps to a second gun or vehicle |
| Brontide | Stormwing | Galewing | Blows a commander off their feet, at most once in 9 seconds each |
| Tecton | Cragling | Stampback | Every third bite is a stamp that hits everything around it |
| Tecton | Rumbler | Splitstone | Shot down, it breaks into three Pebblets that come on |
| Maelgrim | Snapling | Gripclaw | Every third bite holds a gun or vehicle still for 1.8 seconds |
| Maelgrim | Rayling | Inkray | Every second hit inks a gun and those near it for 2.4 seconds |

No gun or vehicle is stunned again within `2.5` seconds of the last time, however many are biting it.

### Factory console, weapons, and vehicle station

Units and weapons are bought at a console beside the factory and vehicles are boarded at a station next to it. A commander has to be there, so shopping costs time away from the fight and the factory is worth defending. What is bought is built on the line inside, in 2.5 to 11 seconds, one after another (`WorksRules`); a vehicle bought to drive has its buyer in it as it leaves. If the kaiju destroys a factory, `200` points rebuilds a depot in its ruins from Tier 1 (`UnitContract`).

Commanders start with the free **Blaster** and can buy three other hand weapons at the factory console (`WeaponContract`): the **Longshot rifle** (`80` pts, long-range shots for weak spots), the guided **Rocket launcher** (`120` pts, follows the crosshair), and the **Laser pointer** (`160` pts, held on the kaiju for `2.4s`, then for another `5s` while help arrives: three bombers with nine bombs on Storm Island, an attack submarine with three torpedoes in The Deep, which a kaiju can knock back, a warship in orbit with four heavy shots on The Moon; `AirstrikeRules`). Every commander also wears a **jetpack** (`2.8s` thrust, `1.5s` ground refill; `JetpackRules`).

### Defender personal economy

Each defender owns an **individual server-authoritative point balance**. Income is weighted so **active play always beats idle waiting**:

1. **Stage-1 Mobilization captures:** Immediate burst points for activating your city's dormant starter turret pads, and a factory in a city you move to.
2. **Active combat & piloting (highest rate):** Damaging/staggering the Kaiju, with bonuses for landing manual hits from a turret, tank, or helicopter, and for travelling to assist an attacked neighbour.
3. **Intact city upkeep (secondary):** Modest steady trickle from surviving city buildings and intact core.
4. **First-hit catch-up grant:** When a defender's city core falls, they receive a bounded catch-up grant upon evacuation so the first city attacked isn't doubly punished.

### Manual turret placement (ground + rooftops) & upgrades

- **Four kinds, three weapons each.** An upgrade is a new gun with a new body, name, sound and way of firing, not a tougher copy (`TurretDefinitions`, `GunShape`):

  | Kind | Tier 1 | Tier 2 | Tier 3 | Its job |
  | --- | --- | --- | --- | --- |
  | Machine gun | Machine gun | Twin guns | **Flak guns:** four barrels, shells that burst among packs and aircraft | Steady fire at a middling range |
  | Minigun | Minigun | Twin miniguns | **Storm guns:** two big rotary guns | Most damage of all, close up, after a spin-up. Goes for the pack before the kaiju, and hits so small a thing with only part of a burst |
  | Cannon | Cannon, a field gun | Long cannon | **Auto cannon:** a revolving magazine, a shell every 0.9 s, 620 studs of reach | Artillery: slow, wide bursts from far away |
  | Rocket | Rockets, in pods | Rocket rack | **Missile silo:** hatches open, gas pops six missiles out, their motors light, they come down from above, up to 780 studs away | Missiles that chase. Goes for whatever flies first: enough of a salvo for each flier, the rest at the kaiju |

  These are favourites and not rules. With nothing of its favourite in reach, or enough shots already on their way to it, a gun takes the next best thing (`Profile.First`, `UnitTactics`). A gunship's crew has the same favourite as a rocket launcher.
- **Surface-snapping placement (streets & rooftops):** Defenders open the Build Tray and place turrets on flat horizontal street/plaza zones **or intact destructible building rooftops** (green/red ghost preview with range ring). The server validates flat surface normal, clearance, inside owned city bounds, sufficient points, and turret cap.
- **Rooftop collapse synergy:** Every rooftop turret binds to its supporting building's `StructureId`. Putting a turret high on a skyscraper grants commanding sightlines above ground Smash—but if the Kaiju collapses that building, **the rooftop turret crashes down and is destroyed with it** (safely ejecting any human pilot).
- **Rooftop access:** Defenders reach rooftops with their **jetpack** (`JetpackRules`) or by landing a helicopter or submarine nearby.
- **Upgrades** are priced by gun, tier 2 then tier 3 (`EconomyContract.GetUpgradeCost`): machine gun 60 and 100, minigun 90 and 150, cannon 110 and 190, rockets 130 and 210. An upgrade has to be a better buy than a second gun. The kaiju can tell a tier 3 gun by its shape from across the street, and so pick what to break first. Damaged guns can be repaired for points, and wrecks put up again at tier 1 for 60% of a new gun once the kaiju is 170 studs away.
- **Cars are ammunition:** a kaiju can pick up any car in the street and throw it, about three smashes' worth against a building. It costs no energy, only the walk to a car and five seconds between them. Cars crumple where they hit.
- **So is everything else (`GrabRules`):** the same button takes the best thing in reach, in this order when they are about as near: a commander, a vehicle, a car, a lump of the building in front. A kaiju that has not evolved cannot lift a tank. It holds one thing for up to `3` seconds, cannot smash meanwhile, and throws it where it aims. A thrown vehicle is wrecked and its driver thrown clear; a thrown commander is knocked out by the flight, as by any blow; a lump costs its building one ordinary smash. After a tank, a helicopter or a commander the hand rests for `8` seconds.
- **Getting out of the fist:** `8` presses of jump, a hit by somebody else on the fist or a weak spot, or `120` damage to the kaiju during the hold. Nobody is grabbed twice within `20` seconds, nor in their first `5`, nor in a gun, on a hub's free transport or under a roof. The computer's kaiju tries it on somebody who has stayed within `54` studs for `2` seconds, at most once in `25`, and roars `1.5` seconds before.
- **Turret limits:** Each commander can have up to `5` guns of their own in a city (`Config.Turrets.MaximumPlacedPerPlayer`) and all of them together `10` (`MaximumPlacedPerCity`). Guns left behind in another city do not count against this one, and one that is in the wrong place can be taken down for part of its price. A gun that fires by itself earns its owner `12%` of what a hit by hand does (`EconomyContract.GunPointShare`). There are `128` max active server-wide (`Config.Turrets.MaximumActive`): the `84` that come with the three maps, and room for what four commanders build. Physical-iPad rig profiling remains open.

### Mines

The fifth thing in the tray costs `40` points and lies in the street: a striped disc with a red light, or in The Deep a ball on a chain. It is seen by both sides, goes live after `3` seconds and may not be laid within `60` studs of the kaiju. A kaiju on the ground sets it off by standing on it, loses `2.5%` of its health and stumbles. Within `95` studs the player who is the kaiju sees the ring that sets it off, and everybody sees that while the fuse burns. Jumping over it, throwing something at it, dropping a tower on it, shaking the ground or sending the pack ahead all deal with it. A commander's mines go when they leave the round, and none is left once it is decided. Three in `8` seconds is the most there is, and a whole round of them costs it no more than `20%` (`MineRules`). After that the kaiju is used to them: a mine trips it for `0.5` seconds instead of `1.3`, does no harm and pays nothing.

### Evacuation rules (no shared bank, no griefing, no infinite snowball)

- **No shared bank:** Evacuees keep their own personal points and can never spend the host commander's bank.
- **No hijacking host build choices:** Guests cannot override a host's turret archetype/tier selection; instead, guests spend their own points on **personal vehicles, personal deployable repair/support kits, or chipping in toward a host's queued upgrade**.
- **Seat etiquette & anti-camping:** Units include an **AFK auto-handback** to AI plus a **host-priority seat claim / request** on the host's own city units so a guest cannot camp a Tier-3 turret all round.
- **Capped late-game spending sink:** Once turret tiers cap out, surplus defender points flow into bounded, cooldown-gated sinks (emergency core repair pulse, replacement interception vehicles) rather than stacking unbounded firepower in the final city.

### Kaiju Bio-Energy economy & Evolution branches

- **How the Kaiju earns Bio-Energy:**
  - Smashing **towns, frontier depots, city buildings (`EnergyValue`) and bridges**, and taking a wild place. This always counts towards the next evolution.
  - Destroying **outward-bound interception mobs** (convoys, patrol tanks, helicopters, scout drones) sent out by cities, and turrets. This counts once it has evolved for the first time.
  - Hitting a **power station** pays nothing and breaking it pays once. A **core** fills the pack store only. So nobody evolves by standing at one.
  - Everything fills the pack store at all times.
  - After each evolution the kaiju rests for `40` seconds (`EconomyContract.EvolutionRestSeconds`), in which nothing counts towards the next.
- **After the third evolution the ring keeps paying** (`EconomyContract.FrenzyEnergy`): every `240` Bio-Energy is a free rampage with the heal of a full chain, again and again until the round ends. It never fills completely while the body rests.
- **Three mid-round Evolution branches** (`140`, `240`, and `320` Bio-Energy, each counted from zero; 3-card quick picker in `EconomyContract`, with visible body growths in `KaijuGrowth` and a form of its own for each level in `KaijuForm`):
  - **Siege:** *Seismic Smash* (shockwave +35% building damage), *Focused Power* (longer/stronger Beam or +4 boulders).
  - **Juggernaut:** *Mineral Hide* (rock armour, 25% less damage taken), *Core Feast* (core kills heal 35% and add 800 max health).
  - **Mobility:** *Titanic Stride* (22% faster walk), *Skybreaker Pulse* (periodic lightning hits nearest vehicle; 2x damage to vehicles).

---

## Vehicle ecosystem & unified direct control

Allied defences share one server-validated `PlayerControlled` possession pattern (walk-up `ProximityPrompt`, shared reticle from [AimController.luau](../src/client/Controllers/AimController.luau), automatic AI handback on exit/AFK/disconnect, safe parachute ejection on destruction):

Commanders buy their own tanks, gunships, siege tank and scouts at their city's factory, over three tiers, and give them all one order: Defend or Strike. Shooting a kaiju's yellow weak spots in person does 2.5 times the damage, which is the main reason to fight alongside your units. A commander who flies up behind it can also **hold on to its back** for up to `6.8` seconds, where every shot counts one and a half times. After `4` of them a bomb is set, which takes `5%` of the kaiju's health `2.4` seconds later unless it throws the climber off first (`ClimbRules`).

Every city has an **airbase** as well (`WorldPlan.AirbaseOf`, `AirWing`): two fighters, attack subs or small spaceships that nobody buys or flies. They go up when a grown kaiju comes near and make passes at it, and stop for good when their hangar is smashed.

Going in person is a risk as well. A commander the kaiju or its pack brings down is worth `6%` of its health, `30` energy, three on its chain and both of its big attacks at once (`Config.Rampage.Trophy`), if a player is the kaiju. One who has been back for less than `25` seconds is worth nothing.

Everything that moves has weight (`VehicleDrive`): it takes time to reach its speed and to lose it, and aircraft and submarines sway with the wind or current.

| Unit Class | Speed (Provisional) | Primary Role | Mobile / Touch Control Model |
| --- | --- | --- | --- |
| **Gun (Turret)** | Stationary | Street or rooftop defence (`Machine gun`, `Minigun`, `Cannon`, `Rockets`) | Aim reticle + `FIRE` + `GET OFF` (`1.35x` manual point bonus) |
| **Hub Buggy** | `78 studs/s` | Fast road travel, Stage-1 captures, and moving between cities | Left thumbstick steer/throttle + `GET OUT` |
| **Tank / Siege Tank** | `34` / `26 studs/s` | Armoured frontline firepower (`90` / `210` pts at factory). Fast shells on a shallow arc to the point under the sights, with a small burst | Ground steer/throttle + reticle-aimed cannon + `GET OUT` |
| **Gunship / Attack Sub** | `56 studs/s` AI, `84 studs/s` piloted | Slows the kaiju, fires piloted missiles, `115`-stud ceiling (`130` pts at Tier 2; Attack sub in The Deep) | Camera-relative flight + `FIRE` + `MISSILES` + `UP`/`DOWN` + `GET OUT` |
| **Hub Rescue Helicopter / Transport Sub** | `96 studs/s` | Free city-hub fast air or sea transport (`150`-stud ceiling) | Camera-relative flight + `UP`/`DOWN` + `GET OUT` |
| **Scout Drone / Sea Drone** | `78 studs/s` (AI only) | Finds and tracks the kaiju from safe distance (`40` pts at Tier 1) | Follows factory `Defend` / `Strike` order |

*Engineering gate:* Measure anchored server-movement latency on the Combat Tank (Slice A / M0) before finalizing the helicopter movement architecture (Slice C2 / M5).

---

### Ramming the kaiju

Whatever is fast enough can be driven into the kaiju, on purpose and after a run-up. The vehicle is lost, the kaiju staggers and loses `2%` or `3%` of its health, and the driver is thrown clear across the city, alive. It works once in `10` seconds, and the kaiju sees and hears it coming (`RamRules`).

## Dynamic building destruction (iPad-safe hybrid architecture)

To deliver genuinely dynamic building destruction while keeping modern iPads smooth (`45–60 FPS` target, `>= 30 FPS` collapse floor, safe client memory):

- **Hero skyscrapers & core district blocks — Modular Structural-Chunk Destruction:** Built from `6–16` **anchored** modular sections (ground columns, facade bays, upper floors, rooftop slab). Attacks break the exact sections struck, leaving real traversable/sightline gaps. Knocking out load-bearing base sections triggers a dramatic collapse of unsupported upper floors—taking any rooftop turrets down with them. Server replicates a compact section bitmask; falling slabs, glass, and dust run client-locally from a fixed-cap pool.
- **Peripheral & smaller buildings — Fast Staged Destruction:** Retain the proven `Intact -> Damaged -> Collapsed` contract with impact-local rupture marks and pooled debris so a 4-city skyline stays well inside iPad streaming and memory budgets.

---

## Diverse original Kaiju roster (zero IP risk)

Four original Blender-sculpted kaiju are implemented in `KaijuRoster.luau`, with two further concepts kept as post-slice ideas:

1. **Brontide (Storm bull, Storm Island, in the game):** Balanced, fast brawler waking at Storm Peak; Smash, Charge, 4-second lightning Beam, Thunder clap stun, and Storm Pack (`4` Zaplings + `2` Stormwings).
2. **Tecton (Rock giant, Storm Island, in the game):** Slower, tougher (`1.18x` HP, `1.12x` Smash), waking at The Old Quarry; Rock barrage (`9` boulders), three-ring Quake (avoidable in the air), and Rock Pack (`3` Craglings + `3` exploding Rumblers).
3. **Maelgrim (Beast of the deep, The Deep, in the game):** The sole kaiju of The Deep, waking at The Rift; 4-second freezing Beam, Whirlpool pull-and-burst, and Reef Pack (`3` Snaplings + `3` Raylings).
4. **Perigon (Thing from the dark side, The Moon, in the game):** The moon's own, waking in the Great Crater; a Leap of up to `780` studs on its jump button, Stars that hunt whatever flies, a Lift that throws up everything within `104` studs, and Grey Pack (`4` Greylings + `2` Gloamlings).
5. **Tempest (Agile Rooftop Leaper / Glider, post-slice concept):** Faster traversal, leaps onto skyscrapers or glides across gaps.
6. **Voltscale (Ranged Bio-Sieger, post-slice concept):** Long-range arc/plasma barrages that out-range static turrets.

---

## Current scope status and non-goals

The three-map four-city loop, four kaiju, lobby deck chooser, core shields, factory console, vehicles, weapons, jetpack, packs, and evolutions are implemented in code and in early family playtesting (see [PLAYTESTS.md](PLAYTESTS.md)). Physical-device frame-rate profiling on consumer iPads and phones, sound mix review, and multi-commander balance remain open gates before public rollout.

Non-goals during the vertical slice:
- Monetization UI or Robux purchases (deferred post-slice per [MONETIZATION.md](MONETIZATION.md)).
- Persistent player saves, trading, quests, or paid Kaiju selection.
- Unconstrained per-brick physics fracture or runtime CSG carving.
- Protected franchise IP or unverified third-party scripts.

## Provisional vertical-slice success criteria

These are provisional project thresholds, not external benchmarks:
- A new kaiju smashes its first target within `60` seconds without verbal coaching.
- A new defender captures/activates a starter emplacement, earns points, places or upgrades a turret, and pilots a turret or vehicle without coaching on an iPad and desktop.
- Both sides understand the unique City Core objective, complete a full win/loss round, and rotate smoothly into a rematch.
- Solo play completes cleanly as the Kaiju vs. an AI-defended city; multi-defender evacuation triggers cleanly without point griefing or spectator boredom.
- Server authority holds over points, placement, upgrades, possession, damage, and round outcomes.
- A modern consumer iPad maintains `>= 30 FPS` during heavy destruction + combat with stable memory across consecutive rounds.
