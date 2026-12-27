# Capturable turret system

> **Older design specification:** Written for the M2 and M3 turret milestones before gun wrecks, repairs and the two-map build. For current gun costs, limits, and rules see `src/shared/TurretContract.luau`, `src/shared/TurretDefinitions.luau`, `src/shared/EconomyContract.luau`, and [GAME_DESIGN.md](GAME_DESIGN.md).

> **How a gun is built now:** `GunBody` (server) makes every gun from the original "battery" models: a base, a yaw motor, a pitch motor and whatever moves on that kind and tier (barrels that spin or slide back, a drum, hatches). `GunShape` holds the measurements, shared with the see-through preview. `TurretDefinitions` holds the numbers. `TurretEffectsController` moves it all on each client. The four Creator Store shells described below are no longer used.

## Purpose and evidence boundary

Turrets are core asymmetric city-defence emplacements under [GAME_DESIGN.md](GAME_DESIGN.md) and [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md):

- **Stage-1 Mobilization & City Ownership:** Dormant starter city turret pads can be quickly captured/activated by living humans during Stage 1 to earn startup points and bring defences online (configurable to pre-owned if `H15` playtests prefer it), after which turrets operate under city ownership (`CityId`, `OwnerUserId`). Optional neutral turrets between cities retain classic capture play.
- **Manual Street & Rooftop Placement (`M2`):** Defenders spend personal points to manually place any of the four sanitized archetypes onto flat street pads or intact destructible rooftops (`SupportStructureId` binds rooftop turrets so collapsing the building destroys the turret and safely ejects any pilot).
- **Three Upgrade Tiers (`M2`) & Direct Possession (`M3`):** Turrets upgrade across `Tier 1 (Base) -> Tier 2 (Reinforced) -> Tier 3 (Overcharged)` using readable silhouette cues, and any unoccupied allied turret may be directly piloted by a human defender using the shared reticle (with AFK handback and host seat priority).
- **Kaiju Counterplay:** The kaiju never captures turrets—it smashes, charges, or beams them directly, or collapses the skyscraper beneath a rooftop turret.

*Budget note:* Four articulated turret rigs are currently proven in Studio (`Articulated turret physics: 4`). Expanding toward the `12`-turret multi-city registration ceiling (`3` per city across `4` cities) and scaling projectile caps for Tier-3 bursts requires incremental iPad frame-time profiling (`4 -> 8 -> 12` rigs) before multiplying cities. Target priority in single-kaiju matches prefers the player Kaiju over secondary AI targets within line of sight.

Roblox provides the platform facts used here:

- The server is the source of truth for game state, and clients should render harmless presentation separately from authoritative outcomes: [client-server runtime](https://create.roblox.com/docs/projects/client-server) and [server authority model](https://create.roblox.com/docs/projects/server-authority).
- Instantaneous ray hits and physically simulated projectiles solve different gameplay requirements. Roblox's weapon guidance uses moving shot effects for visible arrows or rockets and separate explosive-projectile settings: [detect hits](https://create.roblox.com/docs/tutorials/curriculums/gameplay-scripting/detect-hits) and [weapons kit](https://create.roblox.com/docs/resources/weapons-kit).
- `Workspace:Raycast()` and filtering are the native obstruction tools: [raycasting](https://create.roblox.com/docs/workspace/raycasting).
- Roblox joints connect parts into one physics assembly; if one assembly part is anchored, the whole assembly is implicitly anchored. `Motor6D` provides an animatable transform between the connected parts: [assemblies](https://create.roblox.com/docs/physics/assemblies) and [`Motor6D`](https://create.roblox.com/docs/reference/engine/classes/Motor6D).
- High-frequency `RunService` work should be bounded and measured on a representative physical device; Studio emulation is not a memory-performance substitute: [design for performance](https://create.roblox.com/docs/performance-optimization/design) and [improve performance](https://create.roblox.com/docs/performance-optimization/improve).
- Creator Store models can contain scripts, and moderation cannot guarantee that every backdoor is removed. Imported models require inspection or sandboxing: [third-party asset vulnerabilities](https://create.roblox.com/docs/scripting/security/third-party-vulnerabilities) and [Creator Store](https://create.roblox.com/docs/production/creator-store).

No source establishes the correct capture time, radius, damage, range, projectile speed, target priority, or team-balance rule for Kaiju Citybreakers. Every numerical value below is a **provisional project threshold** and the fun/fairness claims are **hypotheses**.

## Reuse decision

Use native `CollectionService` tags, attributes, raycasts, anchored collision proxies, `Humanoid:TakeDamage()`, and server-to-client remote events. Do not adopt Roblox's complete weapons kit: it demonstrates supported effect patterns, but its player-weapon framework, camera/input assumptions, and configuration tree are larger than four stationary automated attacks require.

The four user-selected Creator Store models are retained only as sanitized visual shells. All imported scripts, remotes, sounds, effects, movers, values, and seat behaviour were removed before any Play run. Gameplay is supplied exclusively by source-controlled strict Luau. Exact provenance and audit results are recorded in `assets/ASSET_REGISTER.md`.

## Authoring contract

A capturable turret is a `Model` tagged `CapturableTurret` with:

- a unique `TurretId` string;
- a supported `TurretArchetype` string;
- an anchored descendant `Muzzle` part;
- an optional anchored descendant `CaptureZone` presentation part;
- positive `CaptureRadius` and `CaptureSeconds` attributes;
- replicated server-owned state attributes from `TurretContract`.

The map chooses identity, archetype, placement, muzzle, and capture geometry. Source-controlled definitions choose bounded attack behaviour. A malformed, duplicate, unsupported, or over-budget turret is rejected without stopping the server.

Each turret owns a `TurretRig` built from the actual imported shell. Its anchored `RigRoot` connects the body to a yaw carrier through `YawMotor`, then to the gun through `PitchMotor`; shell parts are welded to the appropriate carrier and `VisualMuzzle` follows the barrel. The server rejects a rig with the wrong motor chain or any free/unowned physics part. Each client eases the two motors toward the server-replicated target and starts tracers, shells, missiles, and lock cues at the moving visual muzzle. This motion is presentation only and cannot choose a victim or change damage.

The former `AimAssembly` remains hidden as a small anchored authoritative reference for stable server ray/projectile origin and legacy fallback. It is not the visible turret. This split keeps server hit resolution deterministic while making the model the player sees visibly traverse and elevate.

## State machine

```text
Neutral --living human present--> Capturing --uninterrupted hold--> Human owned
Neutral/Human owned --kaiju damage--> Destroyed
Destroyed --round reset--> Neutral
```

- Only living human player characters count toward capture; kaiju presence neither captures nor contests.
- Capture uses horizontal distance plus a bounded vertical distance so players cannot capture through a mountain, roof, or floor.
- Leaving an incomplete capture currently resets that attempt. This is a hypothesis chosen for a legible first test, not a genre standard.
- Human ownership persists until kaiju destruction or round reset.
- The capture zone communicates neutral, capturing, contested, and owning-team state through both colour and replicated attributes. A later accessible UI pass must not rely on colour alone.

## Targeting and fairness contract

- Only an owned, uncontested turret may acquire or fire.
- The server selects the nearest living visible opposing player inside the archetype range.
- The server raycasts from the authored muzzle and rejects targets obstructed by world geometry.
- A target change starts a visible lock/wind-up before the first shot. Loss of eligibility, range, or line of sight cancels the lock.
- A turret never accepts a target, hit, damage amount, capture result, or projectile position from a client.
- A minigun prefers the kaiju's young and a rocket launcher whatever flies. That is a preference among what it can see and reach, and it falls back to the ordinary choice when there is none.
- Target lock time, nearest-target priority, and the absence of friendly fire are provisional rules. Test whether the giant kaiju is unfairly focused and whether human cover creates real counterplay.

## Distinct attack profiles

All profiles share acquisition and team rules, but they must not collapse into one recoloured tracer.

| Archetype | Authoritative hit model | Required presentation | Intended counterplay |
| --- | --- | --- | --- |
| Machine gun | Single server raycast at a moderate cadence | short, medium-width tracer and small impact flash | break line of sight between shots |
| Minigun | Single server raycasts after a longer spin-up, at a rapid bounded cadence | thin rapid tracers and persistent spin-up cue | react during spin-up; use cover |
| Cannon | Fast server-simulated shell with swept segment raycasts and a small impact radius | visible travelling shell, trail, heavy impact ring | move after the firing cue |
| Rocket | Slow server-simulated missile with swept segment raycasts and a larger radial impact | clearly visible missile body, longer trail, warning colour, explosion ring | dodge the travelling missile or use solid cover |

Damage goes by tier. Against the kaiju a gun of tier 1, 2 and 3 does about `20`, `37` and `65` a second, and a minigun about a third more. What it does to the pack is written down separately (`UnitDamage`, `PackDamage`), so that making the kaiju tougher does not make its young tougher. The missile silo reaches `780` studs, the furthest of any gun, because it fires over the roofs.

The server owns logical projectile position, collision, lifetime, team filtering, radial damage, and active count. Clients interpolate bounded pooled visuals from launch data and render impact effects from server results. Cosmetic parts are anchored, non-colliding, non-queryable, and do not create damage or physical blast pressure.

## Initial budgets

These are provisional, not Roblox benchmarks:

| Budget | Initial ceiling |
| --- | ---: |
| Registered turrets | `12` |
| Capture/target perception | `5 Hz` |
| Logical projectile simulation | `20 Hz` while projectiles exist |
| Simultaneous logical cannon/missile projectiles | `16` |
| Logical projectile lifetime | `4 seconds` maximum |
| Client projectile/tracer pool | fixed cap; no unbounded creation |
| Articulated turret physics | `4` anchored-root assemblies; `0` free/unowned parts |
| Imported executable scripts/remotes | `0` |

## Placement guidance

- First expose one neutral turret in a broad open route with nearby hard cover and no simultaneous enemy introduction.
- Keep the capture circle and muzzle visible from both human and kaiju camera heights.
- Do not place the first lethal rocket at a spawn exit or in an unavoidable corridor.
- Use turret silhouettes and effect language consistently; placement may change sightlines but not make a missile look like a bullet.
- Capture objectives should create a route choice or local advantage, not become mandatory busywork for solo completion.

## Required tests before map-wide rollout

1. Static source build proves all four imported shells contain zero scripts, remotes, sounds, and movers; each unanchored visual part must belong to the validated anchored-root assembly.
2. A synthetic Studio rig check measures non-zero displacement of actual visible geometry on all four shells when their motors turn; a physical-device check still confirms orientation and muzzle alignment.
3. One-player Studio test captures a neutral turret, leaves and re-enters an incomplete capture, and verifies replicated states.
4. Native two-client test verifies human-only capture, kaiju non-capture, kaiju destruction, no friendly fire, server-selected targets, obstruction, death, respawn, and round reset.
5. Archetype test proves bullets are instant, minigun cadence/spin-up is distinguishable, cannon shells travel, rockets travel and apply bounded radial damage, and solid cover blocks each attack as specified.
6. Physical-phone test records whether an uncoached player identifies ownership, notices the firing cue, names the projectile type, and dodges at least one cannon or rocket.
7. Representative-device profile records client/server frame time, memory trend, active logical projectiles, raycasts per second, effect-pool cap, and cleanup after a four-turret stress exchange.

Do not duplicate turrets across the city until these tests pass. Failed readability should change cues and placement before damage is increased.
