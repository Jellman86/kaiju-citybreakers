# Master implementation plan & milestone goal list

> **Historical plan:** This is the earlier M0 to M8 milestone blueprint written before the living-island and two-map build was completed. For current facts see [../README.md](../README.md), [GAME_DESIGN.md](GAME_DESIGN.md), [TECHNICAL_DESIGN.md](TECHNICAL_DESIGN.md), and `src/shared/`.

This document is the concrete, execution-ready blueprint for building **Kaiju Citybreakers** under the asymmetric **1-Kaiju vs. 3–4 City Commanders** design ([GAME_DESIGN.md](GAME_DESIGN.md)). Each milestone has explicit goals, contracts, file scopes, iPad performance targets, and exit gates so an implementation agent can execute slice-by-slice without ambiguity.

## Starting baseline & git state

- **`main`:** Clean, buildable baseline containing the hand-authored 5-zone map (`src/world/`), `10:1` mixed-scale roles (`KaijuService`), localized staged destruction + pooled debris (`DestructionService`, `LocalizedDamageRenderer`, `CosmeticDebrisPool`), 4 rigged capturable turrets (`TurretService`), `Riftback` rogue kaiju (`EnemyService`), dormant reinforcement factory + AI tanks/helicopters (`FactoryService`), shared shoulder reticle (`AimController`), and 4-second sustained Beam (`CombatService`).
- **Pre-existing WIP ready for M0:** Branch `wip/mac-handoff-20261018/kaiju-citybreakers` (commit `cbbc444`, also preserved in local stash) contains statically clean, runtime-untested implementations of:
  1. Pooled native `Beam` + `ParticleEmitter` energy-stream VFX (`CombatController.luau`).
  2. Server-authoritative human-drivable captured tanks (`VehicleController.luau`, `FactoryService.luau`, `VehicleContract.luau`, `CameraController.luau`, `AimController.luau`, `Config.luau`).

## Non-negotiable engineering & hardware rules

- Follow [PROJECT_STANDARDS.md](PROJECT_STANDARDS.md): `--!strict` Luau, zero paid tools/assets, 100% original IP, server-authoritative gameplay, Minimal/Mild rating, `./scripts/check.sh` green before every commit, Conventional Commits, updated `CHANGELOG.md` / `PLAYTESTS.md` / `DECISIONS.md`.
- **Primary hardware target:** Reasonably modern consumer tablets (**iPads**) and mid-tier phones (`45–60 FPS` target, `>= 30 FPS` hard floor during heavy collapse + combat, bounded client memory to prevent Roblox iPad OOM crashes across consecutive rounds).
- **Do not skip gates:** Never multiply cities, turret rigs, or vehicles without measuring frame time, memory, and responsiveness at the preceding gate.

---

## Milestone M0 — Verify & land WIP + mandatory H9 combat gate (Slice A)

**Goal:** Close the open technical and human-playtest debt before adding new progression systems.

### Deliverables
1. Cherry-pick or re-apply commit `cbbc444` (`wip/mac-handoff-20261018/kaiju-citybreakers`) cleanly onto a feature branch or `main`.
2. Run single-client and native two-client Studio verification covering:
   - Particle/Beam energy stream visuals, endpoint cleanup, and zero leaked instances across repeated sessions.
   - Tank entry (`ProximityPrompt`), keyboard/gamepad/touch driving, reticle cannon fire, exit/AI handback, death/disconnect/destruction cleanup, and exploit rejection (non-driver/kaiju/out-of-range requests).
   - **Latency measurement:** Record perceived tank movement responsiveness under realistic network latency (this measurement gates how M5 helicopters are moved).
3. Run an **uncoached 1v1 playtest (H9 gate)** on a real iPad/phone + desktop using existing Kaiju vs. Human combat, turrets, and tank; record sample size, commit SHA, device, and findings in [PLAYTESTS.md](PLAYTESTS.md) and [DECISIONS.md](DECISIONS.md).
4. Commit the verified WIP separately as a focused Conventional Commit (`feat(vehicles): ...`).

### Exit gate
- `./scripts/check.sh` passes; Studio two-client regression passes; H9 1v1 observation recorded; tank latency judged acceptable or documented for tuning.

---

## Milestone M1 — Command Overlook Waiting Area, menus, shuffle-bag dice roll & single-city core loop (Slice B1)

**Goal:** Turn the sandbox into a complete, replayable end-to-end game with a real lobby, menus, fair role rotation, and win/loss resolution in **one active city**.

### Deliverables
1. **Command Overlook Waiting Area (`LobbyService` + authored staging deck):**
   - Elevated safe staging area overlooking the active map where players spawn on join, between rounds, and on late join.
   - Interactive lobby features: Kaiju Showcase pedestal (Brontide), Live Round Status Board (active cores, Kaiju HP, timer, player count), and a small aim/movement test pad.
   - **Late-joiner handling:** Mid-round joiners spawn in the Waiting Area with a **Spectate Live Battle** camera toggle and wait cleanly for the next round (or drop into an open defender slot if active defenders < cap).
2. **Server capacity & Round Rules (`RoundService`, `KaijuService`):**
   - Max server size `6` (`1` Kaiju + up to `4` active City Commanders; overflow spectates in Waiting Area and enters the next shuffle-bag cycle).
   - **Fair Shuffle Bag + Animated Dice-Roll Reveal (5–8s):** Guarantees everyone gets a fair turn as Kaiju per cycle with a visual dice/wheel reveal and an **"Opt Out of Kaiju"** toggle in Settings (never pay-to-choose).
   - **Kaiju single life:** One large server-scaled HP bar (no Kaiju respawn during a round); defeating the Kaiju triggers immediate **Defenders Victory**.
   - **Defender respawn & spawn protection:** Defenders respawn at their city bunker (`~5–7s`) with brief spawn invulnerability.
   - **Mid-round disconnects:** Kaiju disconnect ends the round cleanly as Defender Victory; Defender disconnect switches their city to AI defence.
   - **Solo mode (`1` player):** Solo player plays as **Kaiju** raiding an AI-defended city (auto-active turrets & factory vehicles).
3. **One Unique Destructible City Core (`CityCoreService` + `CityCoreContract`):**
   - Author one destructible City Core model tagged `CityCore` (`CityId`, `OwnerUserId`, `CoreId`, `MaxHealth`, `PerkType`) using the staged destructible contract.
   - Destroying all active City Cores triggers **Kaiju Victory**; timer expiry with any core intact triggers **Defenders Victory**.
4. **Core iPad-first Menus & HUD (`LobbyController`, `HudController`, `SettingsController`):**
   - Shared top bar: Round timer, City Core status icon(s), Kaiju HP bar, **always-on Kaiju horizon threat marker**.
   - Round Results & MVP screen (10–12s) with automatic transition back to Waiting Area + next Shuffle Bag roll.
   - Settings drawer: Volume sliders (wired for M8 audio), **Reduced Effects / Camera Shake** toggle, Kaiju Opt-Out toggle, quick visual controls reference.

### Exit gate
- Solo (1 player) and 1v1 (2 players) complete 3 consecutive full rounds (`Waiting -> Dice Roll -> Active -> Core Destroyed or Kaiju Defeated or Timeout -> Results -> Waiting -> Rematch`) with zero script errors, zero leaked instances, and clean disconnect recovery.

---

## Milestone M2 — Stage-1 Mobilization capture, personal defender economy, manual ground + rooftop turret placement & 3-tier upgrades (Slice B2)

**Goal:** Give defenders an engaging opening phase, a rewarding point economy, manual turret placement (streets + rooftops), and visually readable 3-tier turret upgrades.

### Deliverables
1. **Two-Stage Match Rhythm:**
   - **Stage 1 — Mobilization & Frontier March (~60–90s):** Starter city turret pads and the city factory begin **dormant/uncaptured** inside the defender's city. Capturing/activating each emplacement grants immediate startup points and brings AI fire + vehicle production online. Meanwhile, the Kaiju starts at the outer frontier and smashes destructible frontier depots/patrols during its opening march.
2. **Server-Authoritative Personal Economy (`EconomyService`, `EconomyContract`):**
   - Per-player point ledger (`DefenderPoints` replicated cleanly to owner/HUD).
   - Income sources tuned so **active combat/piloting clearly beats idle upkeep**: Stage-1 captures, damaging/staggering the Kaiju (with manual-piloting bonus), and modest periodic upkeep from intact city buildings & core.
3. **Manual Ground & Rooftop Turret Placement (`TurretPlacementService` + client Build Tray):**
   - Players spend personal points via an iPad-friendly Build Tray to place any of the **4 sanitized turret archetypes** (`Machine Gun`, `Minigun`, `Cannon`, `Rocket`) onto valid flat street surfaces **or intact destructible building rooftops**.
   - Client displays a surface-snapping green/red ghost preview + range circle; server validates surface normal, clearance, city bounds (`CityId` / `OwnerUserId`), points, and per-city turret cap.
   - **Rooftop collapse linkage:** Turrets placed on a destructible building record `SupportStructureId`. When `DestructionService` collapses that structure, `TurretService` destroys the mounted turret with collapse sparks and safely ejects any pilot!
   - Add fast **street-to-roof elevators / jump-pads** on key skyscrapers so foot players can reach rooftops before M5 helicopters arrive.
4. **3-Tier Turret Upgrades:**
   - Walk-up `ProximityPrompt` / nearby upgrade button shows cost and next tier (`Tier 1 Base -> Tier 2 Reinforced -> Tier 3 Overcharged`).
   - Clear silhouette/armour/glow changes per tier so the Kaiju reads high-threat turrets from across the street.
   - **Honest iPad Rig Budget Profiling:** Profile `4 -> 8 -> 12` articulated turret rigs and adjust projectile ceilings based on real iPad frame-time data before unlocking higher caps.

### Exit gate
- Two-client Studio + iPad test confirms: Stage-1 capture earns startup points, defender places a street turret and a rooftop turret, upgrades a turret to Tier 3, Kaiju collapses the supporting building and brings down the rooftop turret cleanly, and exploit requests (negative points, out-of-bounds placement, over-cap placement) are rejected server-side.

---

## Milestone M3 — Unified Turret Possession & anti-griefing etiquette (Slice B3)

**Goal:** Let defenders jump directly into any unoccupied allied turret using the same control grammar as tanks, while preventing seat camping and host/guest conflicts.

### Deliverables
1. **Unified Possession Architecture (`PossessionService` / `VehicleControl`):**
   - Extend the `PlayerControlled` state and `VehicleController` / `AimController` / `CameraController` stack to allied turrets.
   - Walk-up `ProximityPrompt` enters turret -> shared reticle aims yaw/pitch motors -> `FIRE` uses a distinct manual firing/overclock feel (preventing AI from feeling obsolete while rewarding manual skill) -> `EXIT` hands control immediately back to server AI.
2. **Safe Rooftop Ejection:** Destroying a piloted turret (directly or via building collapse) ejects the pilot with brief invulnerability and **parachute / zero fall damage**.
3. **Anti-Griefing & Host/Guest Permissions (tested with 2 defenders in 1 city):**
   - **AFK auto-handback:** Idle pilots automatically return the turret/vehicle to AI after a short timeout.
   - **Host-priority seat claim:** A city's owner can reclaim a turret/unit in their own city via a polite seat-transfer prompt; guests cannot lock the host out of their own Tier-3 turrets.
   - **Host-safe guest spending:** Guests keep personal points and may spend them on personal repairs/support or chip in toward a host's queued upgrade, never hijacking the host's archetype/tier choice.

### Exit gate
- Two-defender + one-kaiju Studio test verifies turret entry, reticle firing, rooftop collapse safe ejection, AFK handback, host seat claim, and clean guest/host point separation.

---

## Milestone M4 — Kaiju Bio-Energy economy, outward interception mobs & Evolution branches (Slice C1)

**Goal:** Restore the Kaiju's visible minute-to-minute reward loop and turn the march between zones into active fighting strife.

### Deliverables
1. **Visible Kaiju Bio-Energy Economy:**
   - Consume existing `EnergyValue` attributes on smashed buildings, frontier depots, turrets, vehicles, and City Cores to fill a prominent Kaiju **Bio-Energy** bar.
   - Core collapses grant both a provisional `20–25%` **HP heal** and an immediate **Evolution threshold**.
2. **Outward-Bound Interception Mobs:**
   - City factories dispatch bounded outward patrol waves (armoured tanks, helicopters, and lightweight aerial scout drones reusing `EnemyService`/`FactoryService` budgets) into the approaches between zones to harass the Kaiju during its march.
   - Destroying interception mobs awards Bio-Energy and makes open-terrain traversal a fighting strife.
3. **Three Diverse Kaiju Evolution Branches:**
   - **Siege / Demolition:** Wider Smash shockwave, extended Beam width/duration, collapse splash, anti-turret EMP pulse.
   - **Juggernaut / Survival:** Hardened mineral armour, unstoppable Charge, enhanced core-kill heal.
   - **Mobility / Anti-Air:** Anti-air roar/pulse (counters helicopters), faster march speed, leaping slam toward rooftops.
   - **Safe mid-combat UI:** 3-card picker activates safely (brief invulnerability during core collapse, or tap-to-open icon with timeout auto-pick so a popup never kills the Kaiju mid-fight).

### Exit gate
- Kaiju earns visible Bio-Energy from frontier mobs and buildings, picks upgrades from each branch without combat UI lockups, and stays within the server AI entity budget (`<= 20` active defenders/units).

---

## Milestone M5 — Vehicle ecosystem: fast city transport & arcade piloted helicopters (Slice C2)

**Goal:** Make vehicles feel essential for traversing massive cities and crossing between districts on iPad, desktop, and gamepad.

### Deliverables
1. **Fast Recon / Transport Vehicle (`45–65 studs/s`):**
   - Cheap/starter ground vehicle at each city garage so defenders can race across town during Stage-1 mobilization, fortify distant flanks, or rush to build rooftop turrets without slow 16-stud/s walking.
   - Light defensive turret/blaster, shared reticle, server-validated movement.
2. **Arcade Piloted Helicopters (`55–80 studs/s`):**
   - Extend `FactoryService` / `PossessionService` to allied helicopters (gated on M0 tank latency results—tune interpolation/server stepping accordingly).
   - **iPad-first arcade flight:** Automatic terrain-following altitude hold, camera-relative horizontal movement, optional `UP`/`DOWN` altitude buttons, touch-friendly fire/hold-to-fire zone, and **airspace ceiling (`~90–110` studs)** near Kaiju Beam/Smash/Anti-Air reach so helicopters are counterable.
   - **Rooftop landing:** Players can land helicopters on skyscraper roofs to place high-ground turrets, then take off again.
   - **Safe altitude ejection:** Destruction triggers parachute / zero-fall-damage descent.

### Exit gate
- Physical iPad + desktop playtest confirms players reliably drive fast transports across the district, fly/aim/land helicopters on rooftops without crashing or thumb overload, and Kaiju Beam/Anti-Air can shoot helicopters down.

---

## Milestone M6 — Hybrid Modular Structural-Chunk Dynamic Destruction (Slice D1)

**Goal:** Deliver dynamic-feeling skyscraper destruction ("break where you hit, topple upper floors") within strict iPad FPS and memory budgets.

### Deliverables
1. **Modular Chunk Contract (`ModularDestructibleContract`):**
   - Hero skyscrapers built from `6–16` **anchored** structural chunks (ground columns, facade bays, upper floors, rooftop slab) with a compact server-replicated bitmask (`DestroyedChunkMask`).
   - Direct hits destroy only struck chunks, opening real sightlines and paths.
   - **Structural failure rule:** When load-bearing base chunks fall below threshold, unsupported upper chunks trigger a progressive collapse sequence (pooled client tumbling slabs, dust, sparks) and destroy any mounted rooftop turrets.
2. **Hybrid Tiering:**
   - Hero/landmark buildings use modular chunk destruction; smaller/filler structures continue using the fast 3-state staged destruction + localized rupture marks.
3. **Mandatory iPad Stress Gate:**
   - Collapse 5 modular skyscrapers + 15 staged buildings in sequence on a modern consumer iPad while recording FPS (`>= 30 FPS` floor), client memory trend (no OOM creep), active pool parts (`<= 100`), and network replication bytes.

### Exit gate
- iPad stress test passes without memory leaks, FPS collapse, or late-join desync; rooftop turret collapse works cleanly on modular roofs.

---

## Milestone M7 — Massive multi-city map (`3,500–5,000+` studs), unique city cores & map-pick evacuation (Slice D2)

**Goal:** Scale from 1 city to **3–4 distinct cities** separated by wide vehicle-necessary terrain, turning the full 1v4 asymmetric vision into reality.

### Deliverables
1. **Massive Streamed Multi-City World (Human Map Owner + Code Contracts):**
   - Expand terrain and urban islands to `3,500–5,000+` studs with `StreamingEnabled`, atmospheric distance haze, broad arterial roads, bridges/passes, Kaiju frontier start zone, and an **always-visible distant Kaiju horizon silhouette/beacon**.
   - Deterministic city activation order (`1: Arc Power Plant`, `2: Central City`, `3: Azure Harbour`, `4: Titan Fortress`) scaling cleanly for 1, 2, 3, or 4 defenders.
2. **Four Unique City Cores & Global Perks:**
   - Wire each core's single unmistakable global perk (Turret Overcharge, Economy Boost, Air Sortie Boost, Aegis Core/Turret Shield) + dramatic collapse payoff + Kaiju heal/evolution.
   - Every city retains a baseline garage + helipad so losing Azure Harbour never deletes helicopters from the match.
   - Optional neutral side outposts between cities preserve capture play along the Kaiju's march.
3. **Map-Pick Evacuation & Final-Stand Balance:**
   - Core collapse triggers a catch-up grant + top-down **Evacuation Map Picker** -> tap a surviving city -> emergency airlift with spawn protection.
   - Evacuees keep their own personal points (no shared host bank), spend only on personal vehicles/repairs/host-queued upgrade chip-in, and hit a **capped late-game sink** so the final city stays tense without infinite snowballing.

### Exit gate
- Full 5-player (`1` Kaiju + `4` Defenders) playtest completes in 6–8 minutes on mixed desktop + iPad clients: players naturally rely on vehicles to cross cities, evacuees re-enter combat cleanly, Kaiju march feels like real strife, and iPad stays `>= 30 FPS` with stable streaming memory.

---

## Milestone M8 — Diverse original Kaiju roster, audio pass & beta hardening (Slice E)

**Goal:** Deliver replayable variety, physical weight through sound, and polished beta readiness.

### Deliverables
1. **Original Blender Production Art & Kaiju Roster (zero IP risk):**
   - Production Blender rig & animations for **Brontide**, then add 3 distinct original kaiju archetypes (*Tempest* rooftop-leaper, *Tecton* seismic juggernaut, *Voltscale* ranged bio-sieger) selectable by whoever rolls Kaiju (all free to play).
2. **Full Audio Pass (free/original SFX):**
   - Heavy kaiju footsteps, Smash/Charge/Beam layers, modular building collapse rumbles, turret/tank/helicopter engines & weapons, UI dice-roll & evacuation cues, volume sliders.
3. **iPad Soak & Beta Hardening:**
   - 3+ consecutive full multi-client rounds on real iPads & phones with zero memory creep, zero blocking defects, full analytics events ([RESEARCH.md](RESEARCH.md)), Minimal/Mild content check, and optional post-beta review of ethical cosmetics ([MONETIZATION.md](MONETIZATION.md)).

### Exit gate
- Three consecutive 5-player sessions (including iPads) complete smoothly with strong voluntary replay intent and zero critical performance or security defects.
