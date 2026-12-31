# Technical design

## Architecture principles

- The server owns round phase, damage, objectives, rewards, destructible state, and enemy decisions.
- Clients own input collection, camera, HUD, local animation prediction, cosmetic debris, and non-authoritative effects.
- Remotes express intent rather than outcomes. A client requests an attack; the server determines whether it can happen and what it hits.
- Rojo-managed files are authoritative for scripts. `src/shared/World/WorldPlan.luau` owns the generated Storm Island and The Deep maps (`Config.World.LivingIsland = true`), while `src/world/` stores mesh kits, props, and legacy feel-lab sources; see [MAP_AUTHORING.md](MAP_AUTHORING.md).
- Systems are built for one player first, then tested with two clients before expanding capacity.

## Rojo data model

```text
ReplicatedStorage
├── Shared                 <- src/shared
├── Remotes                <- created/mapped folder
├── CityKit                <- src/world/CityKitMeshes.rbxmx + CityKitSheets.rbxm
└── Props                  <- src/world/Props.rbxm

ServerStorage
└── KaijuKit               <- src/world/KaijuMeshes.rbxmx + KaijuSheets.rbxm

ServerScriptService
└── Server                 <- src/server/init.server.luau
    ├── Builders
    ├── Services
    ├── World              <- LobbyDeck, KaijuMind, UnitTactics, terrain and rigs
    └── Tests              <- Studio-only multiplayer orchestration

StarterPlayer
├── StarterCharacterScripts
│   └── Health             <- src/character/Health.server.luau
└── StarterPlayerScripts
    └── Client             <- src/client/init.client.luau
        ├── Controllers
        ├── Effects
        ├── World
        └── Tests          <- Studio-only client observations

Workspace
├── Terrain                <- src/world/Terrain.rbxmx (legacy feel-lab baseline)
└── KaijuFeelLab           <- src/world/KaijuFeelLab.rbxmx (legacy feel-lab baseline)
```

## Server services

### LivingWorldService and PrototypeWorldService

When `Config.World.LivingIsland` is `true` (the default), `LivingWorldService` builds both Storm Island and The Deep in the background from `src/shared/World/WorldPlan.luau` while players already stand in the lobby. Clients build matching local visuals from the same deterministic plan so only health, state changes, and collapses replicate. The heights are made outside the game by `tools/landform` (`sculpt.cpp` wears the land down with rain, `pack.luau` packs it) and read from `src/shared/World/Land`; `TerrainSculptor` turns them into Roblox terrain with materials of our own (`src/materials`). `PrototypeWorldService` remains as the fallback when `LivingIsland` is turned off.

### RoundService

Controls Waiting (the command deck), Countdown (the map vote and the draw for the kaiju), Active (Stage 1 Mobilisation until the first blow on a power station or 150 seconds, then Stage 2 Siege; 11 minutes plus one a city in total, `RoundLength`), and Results (5-second finale hold plus 20-second results) phases. Publishes timestamps rather than trusting client timers. Enforces the max `6`-player server flow, late commander joins while at least 20 seconds remain, idle timeout (`60s` warning, `85s` return to lobby), win/loss resolution, and mid-round disconnect recovery.

`TallyService` belongs to it and counts what each player does in a round. Whatever sees something happen says so through `RoundService:RecordFeat` or `RecordBest`. `RoundTally` (shared, no Roblox in it) decides the title, the numbers worth showing and what is a record. In the Results phase each player is sent their own card of at most four numbers. Bests are kept in memory until the player leaves; nothing is saved. `ResultsCard` draws it.

### LobbyService, PlayerReadiness and SpectateService

`LobbyDeck` builds the sky carrier deck. `PlayerReadiness` holds each player's map vote, side, kaiju choice, and city wish (`CityDraft`), checks them against `MapRoster` and `KaijuRoster`, and publishes votes. `RoundService` draws teams from it. `SpectateService` streams the world around whichever battle camera a watching player is using.

### KaijuService and AiKaijuService

`KaijuService` owns replicated `Human`, `Kaiju`, and `Spectator` roles assigned via a fair server **Shuffle Bag** (`ShuffleBag`). Solo `1`-player servers can play either Kaiju against three AI-defended cities or Commander against `AiKaijuService`, with `SoloTuning` stepping difficulty after each solo result. `KaijuService` builds the sculpted `Brontide`, `Tecton`, `Maelgrim`, and `Perigon` rigs from `KaijuKit`, applies `10:1` scale and collision groups, tracks single-life Kaiju HP and core-collapse heals, and runs escalating commander respawns (`15s` to `30s`, `RespawnRules`). `AiKaijuService` uses `KaijuMind` to drive the computer-run kaiju, including long-range sniper call-outs.

### CityCoreService and EconomyService

`CityCoreService` manages active cities (`CityId`, `OwnerUserId`), unique destructible `CityCore` models across all three maps, the power station that holds each core's shield up (`CoreShield`), small-game core damage scaling, global live perks, emergency core repair (`180` pts, `30s` cooldown), and evacuation transport. `EconomyService` owns per-player personal Defender Points (`150` starting points, captures, combat/piloting bonuses, upkeep, late-join catch-up, supply drops via `SupplyDropService`) and Kaiju Bio-Energy / Evolution selection (`140`, `240`, `380`, each from zero, across six upgrades). `AwardBioEnergy` takes the source of the energy, `Food`, `Fight` or `Core`: all fill the pack store, `Core` never counts towards evolving, and `Fight` only once the kaiju has evolved. `EvolutionRestUntil` on the player is when the rest after an evolution ends. Until the first evolution `CityCoreService:IsKaijuYoung` is true and `DestructionService`, `ModularDestructionService` and `CityCoreService` turn away blows on anything that belongs to a city.

`WildService` wakes one wild place at a time and works out who is in its ring, on the server, a few times a second. What it has to say is a set of attributes on `ReplicatedStorage.WildPlaces` (`WildRules.Attribute`), so clients need no remote and can ask for nothing. `WildScene` and `WildAnimals` draw the trees, coral, wrecks, deer and fish on each device from `WildLayout`; the server only has plain solid shapes where something can be bumped into. `WildPlaceController` draws the ring and the light.

`FloodService` watches for the kaiju at the glass of a dome in The Deep, floods each city once a round, and moves the commanders and vehicles in the way of the rush. When it broke and which pieces are gone are attributes on `ReplicatedStorage.FloodedCities`, so a player who arrives late sees the same. `FloodController` draws it, with `FloodVisual`, `DeepWater` and `CityDecorController:Wash`, from the shared `FloodRules`.

### CombatService, WeakSpotService, BroodService and AirstrikeService

`CombatService` validates role, living state, cooldowns, range, aim, obstruction, and target state across kaiju abilities (Smash, Charge, Beam, Rock barrage, Thunder clap, Quake, Whirlpool) and commander hand weapons (Blaster, Longshot rifle, guided Rocket launcher, Laser pointer). `WeakSpotService` tracks the two glowing spots per kaiju (`2.5x` player-aimed damage, a spot that breaks floors the kaiju for 2.7 s, at most every 12 s). `BroodService` spawns and drives kaiju packs (`BroodContract`). `AirstrikeService` runs what a laser pointer calls (`AirstrikeRules`): bombers, a submarine or a warship, by map.

### DestructionService and ModularDestructionService

`DestructionService` moves tagged buildings through `Intact`, `Damaged`, and `Collapsed` states while clients render local variants and pooled debris (`100`-part cap). `ModularDestructionService` handles anchored structural-chunk collapse and rooftop-turret linkage for modular landmark towers.

### EnemyService and KaijuIntelService

`EnemyService` runs the bounded rogue robot (`Riftback`). `KaijuIntelService` tracks line-of-sight kaiju spotting across settlements, commanders, and scout drones.

Tanks, aircraft, robots and guns each know only what they have seen, heard or been told. `PerceptionRules` is that mind as plain values (patrol, curious, alert, searching) and is covered by tests; `UnitSenses` gives it eyes, ears and a radio on the server, casting about three rays a second for each unit and only when the kaiju is where it could be seen; the numbers are in `Config.Perception`. A unit goes to where it believes the kaiju is, not to where it is. `AwarenessController` shows the kaiju's player who is on to them.

### MoonService

`MoonService` runs what only The Moon has: the lunar pull (`MapRoster` holds each map's gravity), the cities that keep their own weight until their power station falls, the long leap of the computer's kaiju, and the cable that ends one early. The numbers are in `MoonRules`. Perigon's leap and lift are ordinary attacks in `CombatService`, with their reach in `MoonRules` and `LiftRules`. `MoonController` sets how heavy this player is and how high they hop, and tells them when a cable catches the kaiju or a city loses its weight.

### FactoryService, TransportService, TurretService and TurretPlacementService

City starter guns and factories begin dormant for Stage-1 capture, then operate under city ownership (`CityId`, `OwnerUserId`). `TurretService` and `TurretPlacementService` handle manual street and rooftop gun placement (`SupportStructureId`, up to `8` per player), three upgrade tiers, direct manual piloting (`1.35x` point bonus, AFK handback, `SafeDescent` ejection), and wrecks that can be rebuilt for points (`EconomyContract.TurretRepair`). `FactoryService` runs the three-tier factory console and vehicle station (`UnitContract`), spawns AI and player-drivable tanks, gunships, attack subs, siege tanks, and scouts (`UnitTactics`), and supports depot rebuilding (`200` pts). `TransportService` manages free hub buggies, rescue helicopters, and transport subs. Player-driven vehicles move smoothly client-side via `VehicleDrive`, which keeps their momentum, while the server validates step bounds, health, and firing. A tank shell is solved once on the server (`ShellArc.Shoot`) for the point under the driver's sights and flown under gravity there and on every client alike. A tier-3 rocket launcher uses `MissileFlight.Vertical`, if there is open sky above it.

Each strike is a set of attributes on a `Configuration` in `ReplicatedStorage`, so every client draws the same one from the clock. The server picks a place for a ship to stop with open ground and no dome in its way, and settles each shot a fixed time before it lands (`Shot1`, `Shot2` and so on). `StrikeCraft` draws the ships and `StrikeShots` what they fire.

`AirstrikeService` throws the kaiju when a shot lands on it. A player's kaiju is moved by its own device, so the server sets the `Thrown` attribute (`LeapRules.ThrownAttribute`) and the client plays the flight with the shared `Leap`; the computer's kaiju uses the same module on the server.

## Client controllers

Client input is unified in `src/client/ActionPad.luau` using Roblox's Input Action System, generating touch buttons and device-accurate prompts (`Buttons.luau`, `ControlHintsController`) for keyboard/mouse, Xbox, PlayStation, and touch. Key controllers under `src/client/Controllers/` include:

- `AimController` and `CameraController`: shared centre reticle, over-the-shoulder commander aiming (with careful aim on `L2`/`LT`/right click), scale-aware cameras across every device, and vehicle/gun cameras.
- `CombatController`, `CombatEffectsController`, `WeakSpotController`, `AirstrikeController`, and `HatchlingController`: abilities, hand weapons, `KaijuPoser` attack animations, glowing spots, strikes, and packs.
- `ChooserController`, `LobbyController`, `SpectateController`, `TitleController`, and `TutorialController`: sky carrier lobby, game chooser (one question for a first game, up to four after that: `ChooserRules`), live battle cameras, and picture tutorial.
- `WinnerScene`: who won, behind the results. `HudController` has it copy the bodies in the last moment of the finale, runs it while the card is up, and ends it when the card is shut or somebody walks.
- `OpeningShotController`: the start of a round. A commander sees the kaiju wake in its lair (`WakeShot`), on the same black-barred stage as an evolution (`SceneStage`); the server asks for the lair to be streamed ahead.
- `CaptureMarkerController`, `KaijuIntelController` and the others that point at things: all of them ask `MarkerLayer`, and `MarkerRules` decides which has words. `OpeningRules` says how long the banners wait for the first goal.
- `HorizonController` and `SkyController`: Roblox stops drawing land about 1,700 studs away on a tablet, so `FarLand` shows the rest of the map, cities included, as light meshes made from the same heights (`tools/landform/far.py`). `IslandSky` has a photographed sky for day, sunset and night. After any change to the land, a road or a city, `far.py` and `map.py` (the pictures of `TacticalMapController`) must be run again.
- `HudController`, `RoundController`, `GuideController`, `AbilityBarController`, `TacticalMapController`, `EvolutionController`, `EvacuationController`, and `CoreShieldController`: HUD gauges, dynamic one-step goal cards (`GuideRules`), minimap and full map, evolutions, evacuation/core repair, and core shields.
- `BuildController`, `UnitShopController`, `TurretPilotController`, `VehicleController`, `MobilityVehicleController`, and `JetpackController`: gun placement, factory shop, vehicle/gun piloting, and jetpack flight.
- `DestructionController`, `ModularDestructionController`, `AudioController`, `FlockController`, `ShoalController`, and `UnderwaterController`: pooled debris, modern Roblox Audio API SFX/ambience, birds, underwater shoals, and biome lighting. What music, place and effects are heard when is decided by the pure `SoundRules`; the recordings are listed in `SoundBeds` and `Sfx`.

## World contracts

Use CollectionService tags and attributes so world building does not depend on fragile hierarchy paths.

### Mixed-scale characters

- `CharacterRole` is server-authored on both `Player` and character and is `Kaiju`, `Human`, or `Spectator`.
- Kaiju use real model scale `10`; humans retain ordinary Roblox avatar scale. Automated acceptance measures the resulting bounds and requires at least a `10:1` standing-height ratio.
- `KaijuCharacters`, `HumanCharacters`, and `HumanScaleGeometry` are registered collision groups. Character-to-character contact is non-colliding, while tagged human-scale geometry can block humans without trapping or flinging the kaiju.
- Combat remotes reject human characters before cooldown or spatial work. Collision groups improve physical stability but never grant damage authority.
- Both roles share the game's custom camera across keyboard/mouse, gamepad, and touch (with an over-the-shoulder commander offset and careful aim on `L2`/`LT`/right click; vehicles also keep the game's camera rather than switching to Roblox's seat camera).
- Commanders start with the Blaster and can buy the Longshot rifle, guided Rocket launcher, and Laser pointer (`WeaponContract`), plus wear a jetpack (`JetpackRules`), build and upgrade guns, and pilot allied vehicles and guns. Both roles share the same centre reticle and native Humanoid health/death with passive regeneration disabled.

### `Destructible`

Required attributes:

- `StructureId: string`
- `MaxHealth: number`
- `EnergyValue: number`
- `MaterialProfile: string`

Server-owned runtime attributes:

- `CurrentHealth: number`
- `DestructionState: Intact | Damaged | Collapsed`
- `DestructionStateSequence: number`
- `DamageImpactSequence: number`
- `DamageZoneState: string` — fixed-width compact zone encoding; `-`, `S`, `C`, and `B` mean empty, Smash, Charge, and Beam.
- `DamageSurfaceProfile: Box | Cylinder`

The full hierarchy, collision/query rules, evidence basis, and provisional gates are defined in [DESTRUCTION_SYSTEM.md](DESTRUCTION_SYSTEM.md).

### `CityCore` and City Ownership

Required attributes on city cores and defender-owned emplacements:

- `CityId: string`: district ID (`ArcPowerPlant`, `CentralCity`, `AzureHarbour`, `TitanFortress` on Storm Island; `PearlHaven`, `VentWorks`, `LanternBay`, `FortFathom` in The Deep).
- `OwnerUserId: number`: assigned defender (`0` for AI-controlled or dormant Stage-1 emplacements).
- `CorePerk: string`: global perk ID while intact (`TurretOvercharge`, `EconomyBoost`, `AirSortieBoost`, `AegisShield`).
- `ShieldPowered: boolean` and `ShieldHits: number`: whether a power station holds the core's shield up, and how many blows it has turned away (`CoreShield`).
- `GuardsStation: boolean`: on the two guns beside a power station, which are the city's from the start of a round.
- `ShieldPowered: boolean`: on a core, true while its city's power station stands. Blows do nothing while it is true.
- `SupportStructureId: string` *(optional, rooftop guns)*: binds a manually placed rooftop gun to its supporting destructible building so collapse destroys the gun and safely ejects any pilot.

### `ObjectiveTarget`

Required attributes:

- `ObjectiveId: string`
- `ObjectiveType: string`
- `RequiredProgress: number`

### `EnemySpawn`

Required attributes:

- `SpawnGroup: string`
- `MinimumDefenceLevel: number`
- `Weight: number`

## Remote contract

All remotes live under `ReplicatedStorage.Remotes` and are created by `src/server/init.server.luau`:

- **Server to client:** `RoundState`, `AbilityResult`, `AbilityEffect`, `DestructionState`, `TurretFired`, `ModularChunkEvent`, `WeakSpot`.
- **Client to server (intent):** `AbilityRequest`, `VehicleControl`, `MobilityVehicleControl`, `TurretAction`, `UnitAction`, `CityAction`, `EvolutionSelect`, `PlayerSettings`, `WatchBattle`, `GrabWriggle` (no payload).

Every client-to-server payload has type, finite-number (`MathValidation`), rate (`RateLimiter`), ownership, state, and spatial validation. Replicated attributes remain the durable late-join source of truth.

## Destruction implementation

Avoid unrestricted fracture simulation. Each building package contains authored variants with aligned pivots:

```text
Building
├── Visuals
│   ├── Intact
│   ├── Damaged
│   └── Collapsed
├── Collision
│   ├── IntactProxy
│   └── CollapsedProxy
└── DamageHitbox
    └── FxOrigin
```

The server switches authoritative health and simple collision proxies. Each client selects the visible authored variant and emits non-authoritative effects. Cosmetic fragments have no gameplay collision, no shadows, and a short lifetime. A client-only pool prewarms one collapse, grows to a hard 100-part cap, and recycles the oldest active fragment on overflow. Per-entry generations prevent an earlier delayed cleanup from deactivating a reused fragment. Inactive fragments are unparented, and controller destruction destroys the complete pool.

`DestructibleStructureBuilder` owns the repeated hierarchy, authoring attributes, atomic streaming mode, damage hitbox, effect origin, proxies, tag, and build-time visual safety assertions. Archetype functions supply only aligned visual variants and dimensions. The gate remains the legacy reference package until its objective label is separated from its variant visuals.

`DistrictDressingBuilder` owns the west park/plaza's reusable primitive scale cues. Its trees, planters, rings, pylons, and landmark are anchored local scenery with collision, touch, query, and shadows disabled; only the two broad ground surfaces participate in character collision. Road, sidewalk, and gate-cordon surfaces remain owned by `PrototypeWorldService` because they define the district route and objective boundary.

The same builder owns Arc Power Plant's low-cost functional silhouette: paired cooling basins and towers, generation halls, coolant and steam headers, a fenced transformer/switchgear yard, busbars, and an outgoing transmission gantry. These are original anchored primitives rather than a copied facility or imported pack. Decorative floor-light channels are prohibited because they weaken the industrial read without explaining how power leaves the site.

`KaijuPoser` plays every attack pose (smash, charge, beam, rock barrage, thunderclap, quake, whirlpool, lift, and roar) for all four kaiju (`Brontide`, `Tecton`, `Maelgrim`, and `Perigon`). Poses are angles for the waist, neck, shoulders, elbows and wrists, applied to the shell motors' `C0`, because Roblox's avatar animation overwrites ordinary joint transforms. `CombatEffectsController` runs it for other players' and the computer's kaiju. It is presentation only: `CombatService` decides hit timing and damage.

The kaiju's jump is `Leap` on its own device, with the numbers in `LeapRules`. Roblox's jump does not lift a character ten times the usual size, so `Leap` sets the upward speed itself. A player's own body is already moved by their own device, so nothing goes over the network and the landing does no damage. Every player's device draws the landing from how the kaiju's body moves (`CityDecorController`, `CombatVisuals.Land`).

In default mode (`Config.World.LivingIsland = true`), `LivingWorldService` generates both Storm Island and The Deep from `WorldPlan.luau`, and clients assemble buildings from `CityKit` meshes (`src/world/CityKitMeshes.rbxmx`, `CityKitSheets.rbxm`). The hand-authored `Workspace.Terrain` and `Workspace.KaijuFeelLab` models remain the fallback when `LivingIsland` is switched off; see [MAP_AUTHORING.md](MAP_AUTHORING.md).

`AuthoringGuides` and the sandboxed `AuthoringInbox` are source-controlled inside that world so the map owner can see full terrain bounds, compare human/kaiju scale, and place candidate assets in context. `PrototypeWorldService` destroys both before gameplay begins. They never become targets, collisions, objectives, AI, or production visuals. A candidate leaves the inbox only after the asset/reuse audit and removal of all imported executable behaviour.

Gameplay markers, turret aim assemblies, and enemy templates are also source-controlled and remain visible in Edit mode. Unlike the two authoring-only folders, server systems read or clone them at Play. Names, tags, and contract parts are code-owned; their world transforms and reviewed visual descendants are map/model-owner authored.

The versioned `StudioTestService` regression starts with one client, drives the real authoritative attack path, then adds a late client and compares server state with both clients' replicated attributes and locally selected variants. Test modules are inert outside Studio and unless their exact test argument is present; see [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md).

Concrete, metal, and lightweight material profiles vary fragment material, colour, size, and speed without changing gameplay. Dust particles, camera impulses, and sound remain separate evidence-gated layers; Roblox warns that particles add draw calls and that emitter property changes can be expensive.

## Performance budgets

Initial targets anchored to **reasonably modern consumer iPads and mid-tier mobile devices**, adjusted after physical-device testing:

- `45–60 FPS` target on modern consumer iPads, with a hard provisional `>= 30 FPS` floor during heavy multi-building collapse + combat.
- `60 FPS` target on desktop.
- Strict client memory stability across consecutive rounds (zero leaked debris, emitters, or streaming chunks to prevent Roblox iPad OOM crashes).
- At most `100` visible cosmetic debris parts per client (`~4–6` second lifetime).
- At most `20` simultaneously active AI defender/enemy units across active cities.
- Articulated turret rigs profiled incrementally (`4` proven baseline -> measure `8` -> measure `12` on an iPad before multiplying cities).
- Hybrid destruction: `6–16` anchored modular structural chunks on hero skyscrapers (compact bitmask replication) + lightweight 3-state staged destruction on peripheral filler buildings.
- No per-frame server raycasts for every AI unit.
- Streamed multi-city districts (`StreamingEnabled`) with an always-visible lightweight distant Kaiju horizon marker and simple collision proxies.
- Texture sizes normally `1024` or lower for reusable environment assets.

## Testing strategy

### Automated/free checks

- `./scripts/check.sh`: standards checks (`scripts/check-standards.sh`), StyLua formatting, Selene lint, `luau-lsp` missing-key check (`scripts/check-keys.sh`), and Rojo build validation.
- Standalone Lune tests under `tests/lune/`: thirteen suites. Eleven cover `AirstrikeRules`, `BroodContract`, `CityDraft`, `CoreShield`, `KaijuMind`, `MissileFlight`, `GuideRules`/`SoloTuning`, `TextFit`, `UnitTactics`, `VehicleDrive.Check` and `WeakSpotContract`; the others check the translations and that every script compiles.

### Studio tests

- Solo local server and Device Simulator (iPad, phone, PlayStation layouts).
- Multi-client `StudioTestService` regression (`KaijuLivingIslandV10Rounds`, `KaijuLivingIslandV10Siege`, and their `Deep` variants; see [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md)).
- Late join during Active state and player disconnect during countdown and Active play.

## Security checklist

- Never accept client-supplied damage, reward amount, cooldown completion, or target ownership.
- Rate-limit every client-to-server remote.
- Clamp positions, vectors, IDs, and numeric values.
- Confirm the player controls the requesting kaiju.
- Confirm round and knockout state before abilities.
- Calculate hits on the server using server-observed state.
- Keep mutation and unlock definitions in server-readable shared configuration, with ownership validated server-side.
