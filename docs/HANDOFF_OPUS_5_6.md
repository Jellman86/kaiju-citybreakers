# Handoff brief for Opus 5.6

Written: `2026-12-23T08:02Z` (scheduled continuation once Opus 5.6 weekly usage resets around `14:00Z` / 2pm Europe/London).

## 1. Where the project stands right now

The full **asymmetric 1-Kaiju vs. 3–4 City Commanders** blueprint is published on `origin/main` (`ca1ddc3`):
- [GAME_DESIGN.md](GAME_DESIGN.md)
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M0–M8` goals & exit gates)
- [MONETIZATION.md](MONETIZATION.md) (ethical, zero pay-to-win cosmetic strategy)
- [RESEARCH.md](RESEARCH.md) (`H15–H21`), [DECISIONS.md](DECISIONS.md), [ROADMAP.md](ROADMAP.md), [TECHNICAL_DESIGN.md](TECHNICAL_DESIGN.md), [TURRET_SYSTEM.md](TURRET_SYSTEM.md), [FACTORY_OBJECTIVES.md](FACTORY_OBJECTIVES.md), [DESTRUCTION_SYSTEM.md](DESTRUCTION_SYSTEM.md), [MIXED_SCALE_PLAYERS.md](MIXED_SCALE_PLAYERS.md).

**Feature branches built, verified (`./scripts/check.sh` 0 errors / 0 warnings), and pushed to `origin`:**
1. `feat/m0-tank-and-beam` (`27b5c0b`) — restored drivable allied tanks + pooled native `Beam` VFX + 4 Studio-caught fixes (`VehicleSeat.Disabled`, raycast exit clearance, `HoldDuration = 0`, cancelable fade tweens).
2. `feat/m1-core-loop-and-lobby` (`9bcb8e3`) — Command Overlook staging deck, `ShuffleBag` + animated Dice-Roll reveal + Kaiju Opt-Out, `CityCoreService` + skybeam beacon, single-life Kaiju HP (`2400` base + `22%` core-kill heal), defender bunker respawns + `3s` `ForceField`, solo AI city auto-activation, `DEFENDERS VICTORY` + `KAIJU VICTORY` + full building reset rematch, MVP results card, `Spectate Live Battle` orbit toggle, Settings drawer (`M` / gear button), `ReducedEffects`, always-on Kaiju horizon marker.
3. `feat/m2-economy-and-turrets` (`ab8af3f`) — `EconomyContract`, `EconomyService`, `TurretPlacementService`, `BuildController` (iPad-safe Build Tray, surface-snapping green/red ghost + range ring onto streets & intact destructible rooftops with `SupportStructureId` collapse linkage), 3 upgrade tiers (`T1 -> T2 -> T3` with Tier Crest halos & walk-up upgrade prompts), host-safe Tier-3 ownership.
4. `feat/m3-turret-possession` (`593f121`) — unified turret possession (`TurretPilotController`), `1.2x` manual overclock cadence, `1.35x` manual point bonus, `30s` AFK auto-handback, owner-priority seat reclaim, safe parachute ejection (`ForceField` + damped `LinearVelocity`).
5. `feat/m4-kaiju-evolution` (`8b83ea3`) — `EvolutionController` Bio-Energy bar + 3-card quick picker (`1`/`2`/`3` or tap, `12s` auto-pick) across Siege / Juggernaut / Mobility wired directly into `CombatService`, `TurretService`, and `KaijuService`.
6. `feat/m5-m6-vehicles-and-modular-destruction` *(HEAD — latest pushed commit)* — `TransportService` + `MobilityVehicleController` (`FastReconTransport` `55 studs/s`, `ArcadeHelicopter` `68 studs/s`, auto terrain hover, `UP`/`DOWN`, `105`-stud ceiling, safe ejection), `ModularDestructibleContract` + `ModularDestructionService` + `ModularDestructionController` (12-chunk anchored prototype hero skyscraper, compact `DestroyedChunkMask` replication, **tier-based progressive collapse so upper floors never float**, rooftop-turret collapse hook, fixed-cap `32`-slab client pool), plus `AtmosphereService` (golden-hour `Atmosphere` haze, `Bloom`, `ColorCorrection` with zero dynamic-light spam).

**Studio live proofs already passed (`0` project-script errors):**
- `M0` Beam pooled `0` leftover Parts, collapsed 7 buildings; factory capture spawned `Tank_1`; `seat.Disabled = true`, `HoldDuration = 0`, `MaxActivationDistance = 20`.
- `M1` Command Overlook, Dice-Roll card, Settings drawer, Solo AI city (`4` turrets + tank + heli), `DEFENDERS VICTORY`, `KAIJU VICTORY`, and `100%` building reset on rematch.
- `M4–M6` All 11 remotes registered; `5/5` pure unit checks (`ShuffleBag` + `ModularDestructibleContract`) passed; Bio-Energy hit `100/60` and auto-picked `siege_shockwave`; `ModularHeroTower_Alpha` carved individual chunks (`destroyedMask: 19 -> 819`); `FastReconTransport` & `ArcadeHelicopter` spawned cleanly.

*(NOTE: `origin/main` was intentionally left clean at `ca1ddc3` until multi-client & physical-iPad tests are signed off.)*

## 2. Tools & permissions you have access to

- **Local CLI:** `rokit`, `rojo 7.7.0`, `stylua 2.5.2`, `selene 0.31.0`, `git-lfs`, `./scripts/check.sh`.
- **Roblox Studio MCP (`roblox_studio`):** Live connection to Studio (`list_roblox_studios`, `open_place`, `start_stop_play`, `execute_luau`, `screen_capture`, `video_capture`, `user_keyboard_input`, `get_console_output`, `rbx-device-simulator-lua`, `rbx-network-simulator`, `rbx-perf-profiling`, `rbx-scene-analysis`, `rbx-unit-test`, `rbx-import-asset`, `get_best_practices`).
  - **Pro tip:** Check `get_best_practices` first! Newer engine features available: **SLIM distant models** (keep giant Kaiju visible on huge streamed maps!), **Orthographic camera** (top-down Evacuation / Tactical Map!), **Input Action System**, **Audio API**.
  - **Tip on stuck Studio save dialog:** If `close_place` stalls on a dirty-file dialog, restart cleanly with `pkill -x RobloxStudio && sleep 2 && open -a RobloxStudio <abs-path-to-build/KaijuCitybreakers.rbxlx>`.
- **Blender MCP (`blender`):** `Blender.app` is installed locally (launch it if needed). Free procedural `bpy` modeling + `look` inspections are great for modular city kits, skyscrapers, City Core monuments, Fast Transport shells, and low-poly kaiju blockouts (skip paid/credit-consuming tools per `£0` rule in `PROJECT_STANDARDS.md`).
- **Original & free-to-use assets:** User explicitly confirmed you may **build custom original models or adopt audited free-to-use `£0` commercial-use models** (always audit scripts/remotes and enforce original IP — zero Godzilla/franchise IP!).

## 3. Stakeholder priorities (do NOT drop these!)

1. **Massive, organic, non-prescriptive map:** The current greybox looks sparse and boxy. Make the world feel **dense, pretty, atmospheric, and genuinely massive** (`3,500–5,000+` studs across 3–4 organic city districts connected by wide curved roads, bridges, terrain hills/coastlines, parks, and dense varied skyscrapers — NOT rigid grid boxes!). Players should feel they **need** Recon Transports, Tanks, and Helicopters to cross cities.
2. **Real turret tracking:** `TurretEffectsController` already articulates `YawMotor`/`PitchMotor` via `CollectionService`. Visually verify in Studio (including runtime-placed + rooftop + piloted turrets!) that barrels visibly track moving Kaiju, tanks, and helicopters smoothly and fire right from `VisualMuzzle`.
3. **Visual polish & density pass:** Upgrade the visual look meaningfully (windows/facades/rooftop details, street props, parks, varied building silhouettes, atmospheric haze, Brontide polish, richer particles/collapse dust, and **original free Audio API sound effects**).
4. **Explicit review passes:** After each major chunk, run a **dedicated critical review pass** (self-review + subagent / cross-model review if available) covering security/trust boundaries, iPad memory/FPS budgets (`>= 30 FPS` floor, `45–60` target), visual quality screenshots, and `./scripts/check.sh`!

## 4. Exact recommended continuation plan

1. **Verify `M5`/`M6` live in Studio (quick pass):**
   - Confirm `ModularDestructionService` tier-based progressive collapse (no floating roof/crown when `Upper_W`/`Upper_E` break!).
   - Test placing a **rooftop turret** on `ModularHeroTower_Alpha`'s `RoofSlab`, collapsing the tower, and confirming the turret destroys + ejects any pilot safely with parachute brake!
   - Test boarding & flying `ArcadeHelicopter` (`UP`/`DOWN`/`EXIT`, ceiling clamp, rooftop landing) and `FastReconTransport` (`55 studs/s`) + **real `DrivePrompt` boarding** on captured `Tank_1` (plus `VehicleControl` exploit rejection!).
   - Fix the minor `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` warning (find where that asset ID lives).
   - Run a **native two-client Studio regression** (check `ShuffleBag` alternation, `Spectator` late join, defender respawn `ForceField`, guest vs. host Tier-3 restriction, host seat reclaim).
2. **Build `M7` — Massive Organic Multi-City Expansion (`3,500–5,000+` studs) & Evacuation:**
   - Extend `CityCoreService` for deterministic `1..4` active cities with live **global perks** (`TurretOvercharge` faster fire, `EconomyBoost` upkeep bonus, `AirSortieBoost` faster heli/vehicle respawn, `AegisShield` rechargeable shield on cores & nearby turrets).
   - Build the **top-down Orthographic Evacuation Map Picker** (tap surviving city → catch-up grant + emergency airlift, keeping personal points — never a shared host bank) + capped late-game sinks.
   - Author / generate an **organic, dense, pretty** multi-city map with `StreamingEnabled` + **SLIM** distant silhouettes / always-on Kaiju horizon marker (remember to capture authored Studio map changes via `python3 scripts/capture-map.py` when editing `Workspace.KaijuFeelLab` / `Terrain`, or modularize cleanly!).
3. **Visual Density, Blender Modular Assets & `M8` Audio/Roster:**
   - Build a cohesive low-poly **modular city kit** (windowed skyscraper chunks, facade trims, rooftop props, City Core monuments, Fast Recon Transport + Arcade Chopper shells) via Blender MCP or clean procedural geometry, keeping triangle/part counts iPad-safe!
   - Wire Roblox's modern **Audio API** (`AudioPlayer`, `AudioEmitter`, `AudioListener`, `Wire`) with free/original SFX hooked to the existing `SfxVolume` player attribute!
   - Add original Kaiju roster variety (*Tempest* rooftop leaper, *Tecton* seismic juggernaut, *Voltscale* ranged bio-sieger).
4. **Dedicated Review Passes & Clean PR/Merge Strategy:**
   - Run a thorough security, performance (iPad Device Simulator + `rbx-perf-profiling` + `rbx-scene-analysis`), and visual-screenshot review pass after every milestone.
   - Push verified branches to `origin`, log all evidence in [PLAYTESTS.md](PLAYTESTS.md) and [DECISIONS.md](DECISIONS.md), and keep `CHANGELOG.md` updated.
