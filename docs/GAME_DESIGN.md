# Game design: Kaiju Citybreakers

Major design claims and provisional playtest gates are traced in [RESEARCH.md](RESEARCH.md). This document defines the target game experience; [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) turns it into an ordered, milestone-gated build specification.

## One-sentence pitch

One player selected via a fair draw becomes a colossal original kaiju marching across a massive, vehicle-scale map to smash distinct cities and their unique cores, while three to four human commanders race to activate and place ground and rooftop turrets, upgrade defences with personal points, and directly pilot any allied turret, tank, fast transport, or helicopter to stop the monster.

## Audience, rating, and primary hardware baseline

- **Primary audience:** Roblox players roughly 9–15 who enjoy giant monsters, city destruction, base/tower defence, vehicle piloting, and asymmetric multiplayer.
- **Secondary audience:** parents and older players who enjoy short, high-stakes tactical action rounds.
- **Content target:** Minimal or Mild. Stylized destruction, robot/automated vehicles, safe pilot ejection (with parachute/no fall damage from height), and kaiju knockdowns; zero gore and zero realistic civilian harm.
- **Primary hardware baseline:** **Reasonably modern consumer tablets (mainstream iPads) and mid-tier phones**, then keyboard/mouse and gamepad.
  - Target `45–60 FPS` on modern iPads with a hard provisional `>= 30 FPS` floor during multi-building collapse + combat.
  - Strict client memory headroom and pooled transient effects to avoid Roblox iPad out-of-memory crashes across consecutive rounds.

## Product pillars

### 1. Massive scale that makes vehicles essential

The world must feel genuinely colossal (`3,500–5,000+` studs across at full 4-city scale, with a `~65–80` stud kaiju at `>= 10:1` height over `~5.5` stud humans). Humans walk at `16 studs/s` for local block-level action, but crossing a city or reinforcing a neighbour **requires** driving a fast transport vehicle, tank, or helicopter. For the kaiju, marching between cities is a fighting **strife** across bridges, passes, and outward interception waves—not an instant hop.

### 2. Dynamic-feeling destruction as the main verb

Breaking buildings isn't decoration: it feeds the kaiju's visible **Bio-Energy** meter, opens routes, cuts defender city upkeep, and **collapses any player-placed rooftop turrets** mounted on that building. Hero skyscrapers use **modular structural-chunk destruction** (breaking where struck and toppling upper floors when base supports fail) while peripheral blocks stay lightweight staged structures so iPads stay smooth.

### 3. Two-stage match rhythm: mobilize, then hold the line

Every round eliminates early-game idle downtime through a clear two-stage rhythm:
- **Stage 1 — Mobilization & Frontier March (~60–90s):** Defenders race across their city (on foot or in a starter fast transport) to **capture/activate** dormant starter turret emplacements and their city vehicle factory—earning immediate startup points and bringing AI defences online—then place extra street/rooftop turrets and buy early upgrades. Simultaneously, the kaiju spawns at the outer frontier, smashes frontier depots/bridges and automated scout patrols to build opening Bio-Energy, grabs an early Evolution upgrade, and begins its march.
- **Stage 2 — City Siege & Escalation:** The kaiju assaults cities in its chosen order while defenders pilot turrets, tanks, and helicopters, dispatch outward interception waves, reinforce neighbours, and rally to surviving cities when cores fall.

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

- **PLAY pad:** stepping on it opens three short steps. Vote for a map, choose kaiju or commander, then choose which of that map's kaiju. The choice is locked in, shown on a card, and can be changed until the draw.
- **The draw:** the map with the most votes wins. The kaiju is drawn from everybody who asked for one. If nobody did, the computer plays it. A round needs one player in line.
- **Kaiju belong to maps** (`MapRoster`), and each has its own lair: Tecton breaks out of a quarry, Brontide comes down from a storm-struck peak, and Maelgrim wakes in a rift on the sea floor.
- **Arriving during a round:** a player who asks for commander joins at once if a city is free. Anybody else is in line for the next round and can watch.
- **HOW TO PLAY button:** a picture tutorial.

### Core UI screens (iPad-first, icon-driven, minimal text)

1. **Reveal (5–8s):** who the kaiju is, which kaiju it is, and the city each commander defends.
2. **In-Round HUD:**
   - *Shared top bar:* Round timer, surviving city core icons (intact / under attack / destroyed), Kaiju health bar, and an **always-on Kaiju horizon threat marker** (never gated behind a perk).
   - *Kaiju HUD:* Bio-Energy meter, Smash / Charge / Beam cooldown controls, and a flashing **Evolution Upgrade** 3-card quick picker (opens cleanly during core-collapse invulnerability or on button tap, with a short timeout auto-pick so a popup never gets the kaiju killed mid-fight).
   - *Commander HUD:* Personal Points, **Turret Build Tray** (Machine Gun / Minigun / Cannon / Rocket with cost + ground/rooftop ghost preview), **Call/Spawn Vehicle** indicator, **Tactical Map** toggle, and contextual unit pilot controls (`FIRE`, `UP`/`DOWN` for helicopter, `EXIT`).
   - *Aiming:* everybody aims with a crosshair in the middle of the view. Commanders are seen over the shoulder, and hold L2, LT or right mouse for careful aim.
   - *Controls:* only the buttons of the device in use are ever drawn.
   - *Both sides:* one goal at a time, as a small card and a marker in the world, naming the buttons of the device in use. It can be switched off in Settings.
3. **Evacuation Map Picker:** Opens automatically when a defender's city core collapses; shows surviving cities, core HP, and defender counts; tap a city for immediate emergency airlift with brief spawn protection.
4. **Round Results & Auto-Rematch (10–12s):** Victory banner (Kaiju Victory / Defenders Victory), highlight MVPs (*Top Wrecker*, *Top Pilot*, *Master Builder*, *Top Defender Damage*), return to the command deck, and a PLAY AGAIN button that keeps the last choices.
5. **Settings Drawer:** Volume sliders, **Reduced Effects / Camera Shake**, iPad/mobile comfort hints, and a visual controls card.

---

## Server size, round rules, and edge cases

- **Server capacity:** Maximum **6 players** (`1` Kaiju + up to `4` active City Commanders; a 6th player or mid-round joiner stays on the command deck to watch or wait in line).
- **Round duration:** Provisional **6–8 minutes** (scales with active city count so 1v1 and 1v4 both finish crisply).
- **Kaiju health & death:** **One large server-scaled health bar—no Kaiju respawn.** Destroying a City Core restores a meaningful chunk of Kaiju health (provisional `20–25%`) and grants an Evolution Upgrade so 1v4 final stands stay winnable. If Kaiju HP reaches `0`, **Defenders win immediately**.
- **Kaiju win condition:** Destroy **all active City Cores** before the timer expires. If the timer expires with at least one City Core intact, **Defenders win**.
- **Defender respawn & spawn protection:** Defeated defenders respawn at their own city's fortified bunker (or their evacuated host city) after `15s`, plus `5s` for each further defeat up to `30s` (`RespawnRules`), with brief spawn invulnerability so the Kaiju cannot camp a spawn point. The owner asked for a wait of this length so that defeating a commander matters.
- **Safe ejection:** When a piloted turret, tank, transport, or helicopter is destroyed, the human pilot is safely ejected with brief invulnerability and **parachute / zero fall damage** from rooftops or altitude.
- **Mid-round disconnects:**
  - If the **Kaiju disconnects**, the round concludes cleanly as a Defender Victory (rather than ripping a human commander out of their city) and starts a fresh countdown.
  - If a **Defender disconnects**, their city seamlessly switches to AI defence until destroyed or round end. Guns belong to a city, and only its own commander can capture them.
- **Solo and low-player-count scaling (hard product invariant):**
  - **1 player (Solo):** Plays as either **Kaiju** against three AI-defended cities, or as a **Commander** against a computer-run kaiju. The computer gets a step easier after a loss and a step harder after a win. A lone kaiju meets cities that take time to wake up, and heals when nothing is hitting it.
  - **2 players:** `1` Kaiju vs. `1` Human Defender in `1` active city (deterministic city #1).
  - **3–5 players:** `1` Kaiju vs. `2–4` Human Defenders activating deterministic cities `1..N`. *(During Slice B single-city testing, 2 defenders share 1 city intentionally as the host/guest permissions test.)*

---

## Cities and unique destructible cores

At full scale (4 cities), each city occupies a distinct urban district separated by wide traversal terrain (bridges, highways, ridges, water channels). Cities activate in a deterministic order (`1 -> 4`) based on defender count. Each city houses **one unique destructible core** with a single unmistakable **global** perk while intact so the Kaiju makes real strategic routing choices:

| Activation Order | City / Zone | Unique Core | Global Perk While Intact | Payoff When Destroyed |
| --- | --- | --- | --- | --- |
| 1 | **Arc Power Plant** | **Grid Reactor Core** | Overcharges all allied turrets (faster cadence) | Blackout pulse; turret cadence drops to baseline + Kaiju heal/evolution |
| 2 | **Central City** | **Command Spire** | Boosts city upkeep economy across surviving cities | Skyline collapse spectacle; bonus income ends + Kaiju heal/evolution |
| 3 | **Azure Harbour** | **Aero-Naval Hangar** | Faster helicopter/vehicle respawn & extra air sortie cap *(every city still has a baseline vehicle/helipad so air play never vanishes)* | Halts bonus air wave rate + Kaiju heal/evolution |
| 4 | **Titan Fortress** | **Aegis Shield Pylon** | Projects a rechargeable defensive shield onto active city cores & nearby turrets *(replaces any Kaiju slow so the solo Kaiju never loses movement feel)* | Drops global shield + Kaiju heal/evolution |

The table is Storm Island. **The Deep** is the second map, with the same rules and the same four perks: Pearl Haven, Lantern Bay, Vent Works and Fort Fathom, each under a glass dome. A dome's panes break where they are hit, which looks dramatic and changes no rule.

*(Always-on Kaiju horizon tracking is baseline HUD for every defender—never gated behind Central City's core.)*

---

## Two-sided economies, manual rooftop placement, and anti-griefing

### Kaiju packs

Broken buildings feed two things: evolutions, and a store of pack energy. A full store calls a pack that is different for each kaiju. It hunts guns, units and commanders, and what it breaks gives energy back. Packs are meant to be easy to shoot: they keep commanders busy, and are not how a kaiju wins. Costs and health are provisional (`BroodContract`, `tests/lune/brood_balance.luau`).

### Factory console and vehicle station

Units and weapons are bought at a console beside the factory and vehicles are taken at a station next to it. A commander has to be there, so shopping costs time away from the fight and the factory is worth defending.

### Defender personal economy

Each defender owns an **individual server-authoritative point balance**. Income is weighted so **active play always beats idle waiting**:

1. **Stage-1 Mobilization captures:** Immediate burst points for activating your city's dormant starter turret pads and factory.
2. **Active combat & piloting (highest rate):** Damaging/staggering the Kaiju, with bonuses for landing manual hits from a turret, tank, or helicopter, and for travelling to assist an attacked neighbour.
3. **Intact city upkeep (secondary):** Modest steady trickle from surviving city buildings and intact core.
4. **First-hit catch-up grant:** When a defender's city core falls, they receive a bounded catch-up grant upon evacuation so the first city attacked isn't doubly punished.

### Manual turret placement (ground + rooftops) & upgrades

- **Placeable archetypes:** Reuse the **four sanitized turret shells** as distinct tactical choices:
  - **Machine Gun:** Reliable medium-range suppression.
  - **Minigun:** High-rate shredder (strong vs. agile/ranged kaiju, requires spin-up).
  - **Cannon:** Heavy armour-piercing shells with stagger impact.
  - **Rocket:** Long-range burst missiles.
- **Surface-snapping placement (streets & rooftops):** Defenders open the Build Tray and place turrets on flat horizontal street/plaza zones **or intact destructible building rooftops** (green/red ghost preview with range ring). The server validates flat surface normal, clearance, inside owned city bounds, sufficient points, and turret cap.
- **Rooftop collapse synergy:** Every rooftop turret binds to its supporting building's `StructureId`. Putting a turret high on a skyscraper grants commanding sightlines above ground Smash—but if the Kaiju collapses that building, **the rooftop turret crashes down and is destroyed with it** (safely ejecting any human pilot).
- **Rooftop access:** Defenders reach tall rooftops either by **landing a helicopter on the roof** or using fast **street-to-roof elevators / jump-pads** on key skyscrapers.
- **Three crisp upgrade tiers:** `Tier 1 (Base)` -> `Tier 2 (Reinforced armour/HP/cadence)` -> `Tier 3 (Overcharged silhouette + distinct visual glow)` so the Kaiju can prioritize high-threat turrets from across the street.
- **Mobile/iPad rig budget:** Active articulated turret rigs must be profiled incrementally (`4 -> 8 -> 12` rigs total across 4 cities, i.e., provisional `3` active turret slots per city plus capped projectile ceilings) before expanding city count.

### Evacuation rules (no shared bank, no griefing, no infinite snowball)

- **No shared bank:** Evacuees keep their own personal points and can never spend the host commander's bank.
- **No hijacking host build choices:** Guests cannot override a host's turret archetype/tier selection; instead, guests spend their own points on **personal vehicles, personal deployable repair/support kits, or chipping in toward a host's queued upgrade**.
- **Seat etiquette & anti-camping:** Units include an **AFK auto-handback** to AI plus a **host-priority seat claim / request** on the host's own city units so a guest cannot camp a Tier-3 turret all round.
- **Capped late-game spending sink:** Once turret tiers cap out, surplus defender points flow into bounded, cooldown-gated sinks (emergency core repair pulse, replacement interception vehicles) rather than stacking unbounded firepower in the final city.

### Kaiju Bio-Energy economy & Evolution branches

- **How the Kaiju earns Bio-Energy:**
  - Smashing **frontier depots, city buildings (`EnergyValue`), bridges, turrets, and vehicles**.
  - Destroying **outward-bound interception mobs** (convoys, patrol tanks, helicopters, scout drones) sent out by cities during the Kaiju's march.
  - Major bursts on every **City Core collapse**.
- **Three diverse mid-round Evolution branches** (3-card quick picker):
  - **Siege / Demolition:** Wider Smash shockwave, longer/wider Beam, building-collapse splash damage, anti-turret EMP pulse.
  - **Juggernaut / Survival:** Hardened mineral armour (reduced cannon/rocket damage), unstoppable Charge through barricades, stronger heal burst on core kill.
  - **Mobility / Anti-Air:** Anti-air roar/pulse to swat helicopters, faster march stride between cities, leaping slam to clear canyons or strike rooftops.

---

## Vehicle ecosystem & unified direct control

Allied defences share one server-validated `PlayerControlled` possession pattern (walk-up `ProximityPrompt`, shared reticle from [AimController.luau](../src/client/Controllers/AimController.luau), automatic AI handback on exit/AFK/disconnect, safe parachute ejection on destruction):

Commanders buy their own tanks, gunships, siege tank and scouts at a captured factory, over three tiers, and give them all one order: Defend or Strike. Shooting a kaiju's glowing weak spots in person does 2.5 times the damage, which is the main reason to fight alongside your units.

| Unit Class | Speed Band (Provisional) | Primary Role | Mobile / Touch Control Model |
| --- | --- | --- | --- |
| **Turret** | Stationary | High-firepower city defence (street or rooftop) | Aim reticle + `FIRE` + `EXIT` (distinct manual overclock/burst, not raw AI obsolescence) |
| **Fast Recon / Transport** | `45–65 studs/s` | Essential city traversal, Stage-1 mobilization captures, flanking & turret building | Left thumbstick steer/throttle + light defensive gun + `EXIT` |
| **Combat Tank** | `26–35 studs/s` | Armoured frontline firepower & outward interception waves | Ground steer/throttle + reticle-aimed cannon + `EXIT` |
| **Arcade Helicopter** | `55–80 studs/s` | Rapid cross-city reinforcement, rooftop turret drop-off, harassing the Kaiju's march | **Automatic terrain-following altitude hold**, camera-relative horizontal move, optional `UP`/`DOWN` buttons, touch-friendly fire zone, airspace ceiling near Kaiju head/Beam reach (`~90–110` studs) |

*Engineering gate:* Measure anchored server-movement latency on the Combat Tank (Slice A / M0) before finalizing the helicopter movement architecture (Slice C2 / M5).

---

## Dynamic building destruction (iPad-safe hybrid architecture)

To deliver genuinely dynamic building destruction while keeping modern iPads smooth (`45–60 FPS` target, `>= 30 FPS` collapse floor, safe client memory):

- **Hero skyscrapers & core district blocks — Modular Structural-Chunk Destruction:** Built from `6–16` **anchored** modular sections (ground columns, facade bays, upper floors, rooftop slab). Attacks break the exact sections struck, leaving real traversable/sightline gaps. Knocking out load-bearing base sections triggers a dramatic collapse of unsupported upper floors—taking any rooftop turrets down with them. Server replicates a compact section bitmask; falling slabs, glass, and dust run client-locally from a fixed-cap pool.
- **Peripheral & smaller buildings — Fast Staged Destruction:** Retain the proven `Intact -> Damaged -> Collapsed` contract with impact-local rupture marks and pooled debris so a 4-city skyline stays well inside iPad streaming and memory budgets.

---

## Diverse original Kaiju roster (zero IP risk)

Start with **Brontide** through the single-city and multi-city vertical slices, then expand via original Blender rigs (or strictly audited zero-IP commercial-use assets) to a diverse roster where each monster forces defenders to adapt their turret placement and vehicles:

1. **Brontide (Armoured Siege Brawler — starter):** Balanced `~65`-stud titan; Smash, Charge, 4-second sustained Energy Beam. Punishes street corridors and grounded defences.
2. **Tempest (Agile Rooftop Leaper / Glider — post-slice):** Faster traversal, leaps onto skyscrapers or glides across gaps; hard-counters rooftop-heavy turret nests, weaker against Miniguns/AA.
3. **Tecton (Colossal Seismic Juggernaut — in the game):** Slower, massive HP, seismic stomps that topple whole blocks and flip tanks; forces defenders into helicopters and long-range Rockets.
4. **Voltscale (Ranged Bio-Sieger — post-slice):** Lower melee bulk, long-range arc/plasma barrages that out-range static turrets; forces defenders to dispatch outward tank/helicopter counter-attacks during its march.
5. **Maelgrim (Beast of the Deep — in the game):** the only kaiju of The Deep. A cold beam, and a whirlpool that pulls a group together and bursts; it punishes commanders who bunch up and is weaker against spread-out submarines.

---

## Vertical-slice discipline & non-goals

Before building all 4 cities, modular dynamic skyscrapers, and 4 kaiju, prove the complete loop in **one active city** (see [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) Milestones `M0–M3`):
- Verify and land the existing drivable-tank + particle-beam WIP and run the uncoached 1v1 `H9` combat test.
- Ship the Command Overlook Waiting Area, Shuffle-Bag Dice Roll, one unique City Core, win/loss/rematch, solo Kaiju vs. AI-city scaling, Stage-1 capture mobilization, personal points, manual ground/rooftop turrets + 3-tier upgrades, and turret possession.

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
