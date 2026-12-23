# Factory objectives and vehicle reinforcement hubs

> **Current behaviour (December 2026).** A captured factory no longer produces vehicles for free. It opens a shop with three tiers and a Defend or Strike order; prices, limits and strengths are in `src/shared/UnitContract.luau`. Cities with no commander still produce their own units. The capture, ownership and server-authority rules below still hold. See the 2026-12-23 entries in [DECISIONS.md](DECISIONS.md).

This specification defines vehicle-producing factories under the asymmetric **1-Kaiju vs. 3–4 City Commanders** design ([GAME_DESIGN.md](GAME_DESIGN.md), [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md)). A city factory produces bounded outward interception waves (tanks, helicopters, and scout patrols that turn the Kaiju's march into fighting strife) and supplies pilotable allied vehicles for defenders.

## Map shape and city relationship

The canonical multi-city layout and deterministic `1..4` city activation order are owned by [GAME_DESIGN.md](GAME_DESIGN.md) and [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M7`), replacing the earlier linear enemy-base sketch. Each active city contains a starter vehicle hub/factory (activated during Stage-1 Mobilization for startup points, then owned by that city's defender via `CityId` and `OwnerUserId`) plus baseline transport/helipad access so losing any single city never removes vehicles or helicopters from the round. Optional neutral factories or outposts placed in the open terrain between cities retain classic human-capture play.

Greybox and test one city before expanding to four cities. The map owner decides terrain, city composition, sightlines, landmarks, and exact placement; code reads visible authored markers and never procedurally replaces the saved map.

## Objective contract

Tag the top-level factory model `ReinforcementFactory` and set these attributes:

| Attribute | Required | Meaning |
| --- | --- | --- |
| `FactoryId` | yes | Stable unique ID used by turrets, vehicles, and objectives. |
| `OwnerTeam` | yes | `Enemy`, `Neutral`, `Human`, or `Kaiju`; the first asymmetric slice starts as `Neutral`. |
| `SpawnProfile` | yes | `Tank`, `Helicopter`, or `Mixed`. |
| `LaneId` | recommended | Authored route/lane identity for later MOBA waves. |
| `LinkedStructureId` | recommended | `StructureId` of the destructible factory building; collapse makes the objective `Destroyed`. |
| `ObjectiveId` | recommended | Stable campaign/objective-graph node. |
| `SpawnInterval` | optional | Server-clamped wave interval; minimum five seconds. |
| `CaptureRadius` | optional | Horizontal capture radius. |
| `CaptureSeconds` | optional | Uncontested time required to capture. |

The model uses visible, movable authoring children:

- `CaptureZone`: capture centre and Edit-mode footprint.
- `TankSpawn`: ground-vehicle origin.
- `HelicopterSpawn`: air-vehicle origin and altitude.
- `GroundRoute/Node01`, `Node02`, …: ordered road route.
- `AirRoute/Node01`, `Node02`, …: ordered aerial patrol route.

Route markers are level-design data. Keep ground nodes on roads with enough clearance for the proxy and final audited tank. Keep air nodes above nearby collision and away from spawn cameras. Names sort lexically, so use zero-padded numbers.

## Server-owned lifecycle

`Operational -> Capturing -> Captured`, or any of them `-> Destroyed`. A commander can pay to reopen their own destroyed factory as a field depot (`Destroyed -> Captured`, tier 1); the building stays in ruins, so a depot cannot be destroyed again.

- A neutral operational factory is dormant and emits no vehicles.
- Only living human players advance capture; kaiju cannot capture or contest the zone.
- Human capture starts bounded allied production and transfers factory-linked turrets to the Human side.
- Collapsing the linked destructible stops production permanently for that round.
- Human-owned vehicles ignore humans and engage opposing kaiju/rogue targets using server line-of-sight, sticky target selection, velocity-based projectile lead, short target memory, and route-stuck recovery.
- Direct player control rolls out incrementally per [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md): drivable allied tanks (`M0`, preserved on `wip/mac-handoff-20261018/kaiju-citybreakers`), fast city transports (`M5`), and arcade piloted helicopters (`M5`, gated on tank server-movement latency measurements).
- Existing defenders remain after destruction in the first slice; playtesting decides whether they should clear or retreat.

All capture, ownership, spawn timing, movement, target selection, projectile travel, damage, health, and defeat are authoritative on the server. Replicated attributes drive presentation and diagnostics. There is no client remote that can request a spawn, capture, hit, or ownership change.

## First feasibility slice

Build and test exactly one factory with:

- maximum two active tanks and one active helicopter;
- one authored ground route and one authored air route;
- physically distinct cannon shells and helicopter bullets;
- player attacks and captured turrets able to damage vehicles;
- human capture starting the bounded allied wave, or kaiju destruction preventing production;
- one or two factory-linked turrets changing allegiance on capture;
- primitive original proxy vehicles until replacements pass the commercial-use, IP, security, assembly, collision, and mobile-cost audit.

The proxy is an engineering presentation, not production art. An accepted imported model replaces visual descendants while preserving `VehicleRoot`, stable attributes, route behaviour, query geometry, and server authority.

## Pacing and encounter test

Use a sawtooth sequence: quiet approach, first visible wave, short pressure spike, capture/demolition choice, then a safe overlook toward the next island. Teach the factory in isolation before combining it with an elite kaiju, multiple turrets, or the enemy-base shield.

Record:

- whether the tester identifies the factory as the source of reinforcements without coaching;
- first-wave arrival, time to disable/capture, contested time, deaths, and idle/confused time;
- whether tanks remain on understandable roads and helicopters remain visible and avoid scenery;
- whether cannon and helicopter fire are named or dodged differently;
- active factories, vehicles, projectiles, server/client frame time, memory, and phone thermal behaviour;
- whether capture, destruction, or bypass feels like a meaningful route decision.

Do not multiply factories until the representative phone remains above the provisional `30 FPS` floor, every runtime count stays bounded, and a child tester can explain why enemies stopped spawning.

## Asset boundary

Creator Store candidates are leads, not approved assets. Nothing enters `assets/ASSET_REGISTER.md` or the authored map until the listing, uploader rights, terms, contents, scripts, remotes, sounds, textures/decals, mesh complexity, pivots, collisions, and commercial-use requirements have been inspected. Free fan-IP models are rejected even when a listing claims broad reuse.

## Research basis

- [Roblox greyboxing](https://create.roblox.com/docs/tutorials/curriculums/environmental-art/greybox-your-environment)
- [Roblox pathfinding](https://create.roblox.com/docs/characters/pathfinding)
- [Roblox instance streaming](https://create.roblox.com/docs/workspace/streaming)
- [Roblox performance design](https://create.roblox.com/docs/performance-optimization/design)
- [Roblox server-side security](https://create.roblox.com/docs/scripting/security/server-side-detection)
- [Creator Store Terms](https://en.help.roblox.com/hc/en-us/articles/21308223046932-Creator-Store-Terms)
- [Roblox asset intellectual property](https://create.roblox.com/docs/marketplace/intellectual-property)
