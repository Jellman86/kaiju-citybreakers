# Handoff brief for Opus 5.6

> **Historical record:** Point-in-time engineering handoff note from M5 and M6 development in December 2026. For the current state of the project see [../README.md](../README.md), [PLAYTESTS.md](PLAYTESTS.md), and [../CHANGELOG.md](../CHANGELOG.md).

Updated: `2026-12-23T08:21Z` (scheduled continuation once Opus 5.6 weekly usage resets around `14:00Z` / 2pm Europe/London).

## 1. Where the project stands right now

The **asymmetric 1-Kaiju vs. 3–4 City Commanders** blueprint is published on `origin/main` (`ca1ddc3`) and intentionally left clean until multi-client & physical-iPad sign-off:
- [GAME_DESIGN.md](GAME_DESIGN.md), [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M0–M8`), [MONETIZATION.md](MONETIZATION.md) (ethical, zero pay-to-win), [RESEARCH.md](RESEARCH.md) (`H15–H21`), [DECISIONS.md](DECISIONS.md) (now includes `M1–M7` decisions, provisional thresholds, and remote build-out record), [ROADMAP.md](ROADMAP.md), [TECHNICAL_DESIGN.md](TECHNICAL_DESIGN.md), [TURRET_SYSTEM.md](TURRET_SYSTEM.md), [FACTORY_OBJECTIVES.md](FACTORY_OBJECTIVES.md), [DESTRUCTION_SYSTEM.md](DESTRUCTION_SYSTEM.md), [MIXED_SCALE_PLAYERS.md](MIXED_SCALE_PLAYERS.md).

**Stacked branches pushed to `origin` (`./scripts/check.sh` 0 errors / 0 warnings / 0 parse errors):**
1. `feat/m0-tank-and-beam` (`27b5c0b`) — drivable allied tanks + pooled 3-layer native `Beam` VFX.
2. `feat/m1-core-loop-and-lobby` (`9bcb8e3`) — Command Overlook, `ShuffleBag` + Dice Roll + Opt-Out, `CityCoreService`, solo AI city, win/loss/rematch, `HudController`, Settings (`M`).
3. `feat/m2-economy-and-turrets` (`ab8af3f`) — `EconomyService`, `TurretPlacementService`, `BuildController`, 3 upgrade tiers with Tier Crest halos.
4. `feat/m3-turret-possession` (`593f121`) — `TurretPilotController`, `1.2x` cadence, `1.35x` manual bonus, parachute ejection.
5. `feat/m4-kaiju-evolution` (`8b83ea3`) — `EvolutionController` Bio-Energy bar + 3-card quick picker wired into `CombatService`, `TurretService`, `KaijuService`.
6. `feat/m5-m6-vehicles-and-modular-destruction` (`2dafa14`) — `TransportService`, `MobilityVehicleController`, `ModularDestructionService` (tier-based progressive collapse), `AtmosphereService`.
7. **`feat/m7-multi-city-and-evacuation` *(HEAD — latest branch)*** —
   - Multi-city `1..4` core activation, global core perks (`TurretOvercharge`, `EconomyBoost`, `AirSortieBoost`, `AegisShield` rechargeable `15%` pulse), `EvacuationController` (in-place button updates + `+120` catch-up + `180 pts` proximity-gated `Emergency Core Repair` via `DestructionService:Repair`), modern Roblox Audio API foundation (`AudioController`).
   - **All 9 must-fix Opus 5.5 review findings resolved & live-verified** (`MathValidation`, `RateLimiter`, evacuation exploit/ForceField fix, NaN vector rejection, pilot lifecycle/tether/AFK/round-end release, single control mode server check, `ProximityPromptService` `E`-conflict suppression, `TransportService` `DamageHitbox` CG + hijack guard + safe exit/parachute + round-gen home respawn + `VehicleDestroyed` Bio-Energy, `ModularChunk` CG + rooftop turret link + non-farming Bio-Energy, Kaiju HP active-city scaling, `KaijuService` connection pruning, `AtmosphereService` Lighting restore).
   - **Client-side `HorizonController`** replacing server `OuterHorizonService` (zero server cost, always visible under `StreamingEnabled`, `ReducedEffects` Bloom gate): ocean bay rim, overlapping `WedgePart` coastal mountain ridges, four stepped warm-lit satellite-city skylines, distant suspension bridge pylons.
   - **Nine original `£0` stylized tokusatsu Blender assets** saved as `.blend` (Git LFS tracked under `assets/blender/`) and exported as `.glb` (gitignored under `exports/models/`), registered in [ASSET_REGISTER.md](../assets/ASSET_REGISTER.md) with export settings (`1 stud = 0.28 m`, `scale 3.5714`) in [README.md](../exports/README.md):
     - `ENV_Skyscraper_Modular_A.blend` (2,636 tris, 4 floor tiers + helipad roof)
     - `ENV_DistrictTower_B.blend` (732 tris, terraced mid-rise + green shelves + solar panels)
     - `ENV_CityCore_Reactor.blend` (1,396 tris, Arc Turbine Core monument)
     - `ENV_BridgePylon_A.blend` (372 tris, cable-stayed coastal highway arch pylon)
     - `ENV_CityTree_A.blend` (104 tris, layered park/avenue tree)
     - `ENV_CityProp_StreetKit.blend` (456 tris, streetlamp, water tower, transit shelter, bollard)
     - `DEF_ReconTransport_A.blend` (892 tris, 6×6 armored scout responder)
     - `DEF_ArcadeHeli_A.blend` (960 tris, twin-turbine chopper w/ separate `MainRotor`/`TailRotor` pivots)
     - `KJ_Tecton_Blockout.blend` (548 tris, original armored seismic quadruped Kaiju blockout)

**Key verified Studio proofs (see [PLAYTESTS.md](PLAYTESTS.md)):**
- `0` project-script errors; `14/14` fuzz + `5×` `Evacuate` + `NaN` exploits blocked (`Moved=0`, `ForceFields=0`); `ServerHumanFireWhilePilotingReason=piloting`; `PromptsEnabledWhilePiloting=false`; `SeatHijackBlocked=true`; `RoofCG=ModularChunk`, `RoofRaycastHit=RoofSlab`, `LinkedModularId=modular_hero_tower_alpha`; `ReconCG=DestructibleQuery`, `HeliCG=DestructibleQuery`; `BloomGate=true`; `HorizonController` creates `283` shadowless non-colliding `BasePart`s; live `TurretRig` tracking (`yawDeg: 0.0 -> 90.0`, `shotSeq: 57`).
- Both reviews completed before handoff: **Opus 5.5** (`thread:delegated-task:command%3Amcp%3A267cc3ad-8ae9-40da-b6b0-a8201a19480a%3Adelegate-task%3Ad69e2e89-d07a-4c71-ae49-2cd618f9453f`, all 9 must-fix resolved) + **Gemini Neon** (`thread:delegated-task:command%3Amcp%3A267cc3ad-8ae9-40da-b6b0-a8201a19480a%3Adelegate-task%3Aba11dcc8-3836-4bde-a56d-7262ae0bfc31`, all 4 must-fix resolved: `CombatService` overflow vectors, `DestructionService:Repair` sequence ordering + `AegisShield` recharge, `TransportService`/`FactoryService` `nil == nil` & exit-bucket/sit-verify/round-end release, and `NeedsEvacuation` mouse unlock in `CameraController`/`AimController`).

## 2. Tools & permissions you have access to

- **Local CLI:** `rokit`, `rojo 7.7.0`, `stylua 2.5.2`, `selene 0.31.0`, `git-lfs`, `./scripts/check.sh`.
- **Roblox Studio MCP (`roblox_studio`):** Live Studio access (`list_roblox_studios`, `open_place`, `start_stop_play`, `execute_luau`, `screen_capture`, `video_capture`, `user_keyboard_input`, `get_console_output`, `rbx-device-simulator-lua`, `rbx-network-simulator`, `rbx-perf-profiling`, `rbx-scene-analysis`, `rbx-unit-test`, `rbx-import-asset`, `get_best_practices`).
  - Always check `get_best_practices` first (notably **SLIM distant models**, **Orthographic camera** for the Evacuation Map, **Input Action System**, **Audio API**).
  - If `close_place` stalls on a dirty `.rbxlx` dialog, restart cleanly with `pkill -x RobloxStudio || true; sleep 2; open -a RobloxStudio /Users/powdrill/Developer/kaiju-citybreakers/build/KaijuCitybreakers.rbxlx`. Never run `save_place` on `build/KaijuCitybreakers.rbxlx` before rebuilding.
- **Blender MCP (`blender`):** Blender 5.3.1 installed locally (launch if needed). Pure procedural `bpy` geometry + `look` inspections (`£0`, never paid generators/renderboy/media). Remember `execute_blender_code` requires `user_prompt` set verbatim to the user's request, and reset scenes with `bpy.ops.wm.read_homefile(use_empty=True)` (never `read_factory_settings`).
- **Original & free-to-use assets:** Stakeholder explicitly confirmed you may **build as many original models as needed OR adopt audited `£0` commercial-use models** (zero scripts, zero protected IP, register in `assets/ASSET_REGISTER.md`).

## 3. Stakeholder priorities (do NOT drop these!)

1. **Massive, organic, non-prescriptive map:** The *outer horizon* now looks strong (`WedgePart` coastal ridges, bay water, warm-lit stepped satellite skylines, bridge pylons), **but the inner playable district still looks sparse and boxy.** Make the playable world genuinely **massive (`3,500–5,000+` studs), organic, dense, and pretty** across 3–4 distinct city districts connected by wide curved avenues, bridges, parks, hills/coastlines, and real buildings — so Recon Transports, Tanks, and Helicopters feel essential!
2. **Real turret tracking:** Visually verify runtime-placed, rooftop, and piloted turrets smoothly track moving targets (`Kaiju`, `Tank`, `Helicopter`) and fire from `VisualMuzzle`.
3. **Explicit review passes:** After every major chunk, run a **dedicated critical review pass** (security/trust boundaries, iPad `45–60 FPS` / `>= 30 FPS` collapse floor, visual screenshots, `./scripts/check.sh`).
4. **Honesty & evidence:** Clearly separate Studio single-client proofs, two-client regressions, and pending physical-iPad / uncoached human tests (`H9`, `H15–H21`). Keep `origin/main` clean until human sign-off.

## 4. Exact recommended continuation plan (start on `feat/m7-multi-city-and-evacuation`)

1. **Import & integrate the 9 original Blender `.glb` assets into Studio** (check `rbx-import-asset` Open Cloud permissions first; or script clean Roblox-native architectural shells matching the Blender dimensions if Open Cloud upload isn't authorized remotely!):
   - Swap `FastReconTransport` and `ArcadeHelicopter` visuals to `DEF_ReconTransport_A` & `DEF_ArcadeHeli_A` (spin `MainRotor`/`TailRotor` smoothly!).
   - Replace plain greybox City Cores with `ENV_CityCore_Reactor` silhouettes + build varied district skylines using `ENV_Skyscraper_Modular_A`, `ENV_DistrictTower_B`, `ENV_CityTree_A`, `ENV_CityProp_StreetKit`, and `ENV_BridgePylon_A`!
2. **Complete `M7` — Massive Organic 4-City Map & Orthographic Evacuation Map:**
   - Replace the list-based `EvacuationController` with a crisp **Orthographic top-down Tactical / Evacuation Map** showing all 4 cities, live core HP, active perk icons, Kaiju marker, and tap-to-airlift!
   - Expand terrain/roads/bridges across `3,500–5,000+` studs organically with `StreamingEnabled` + `SLIM` distant silhouettes; **push `HorizonController` radii outward (`r >= 2,800+`)** so satellite skylines (`960–1,180`), bridges (`980`), and coastal ridges (`1,380–2,320`) never intersect expanded cities. Add per-city defender spawns, per-city mobility hubs, and evacuation destination clearance raycasts.
   - Capture intentional Studio map changes cleanly via `python3 scripts/capture-map.py` (`Workspace.KaijuFeelLab` and `Workspace.Terrain` only).
   - Follow-ups from **Opus 5.5 + Gemini Neon**: clear `CityCoreService._lastEvacuateAt` on `ResetForRound` / `PlayerRemoving`, stack `TurretOvercharge` with manual pilot overclock, pass unweighted damage to `roundService:RecordKaijuDamage`, dedupe `TurretService` `EjectionShield`/`ParachuteBrake`, add `GetPhase() == "Active"` in `TryPilot`/`HandlePilotControl`, lay out iPad touch buttons in `MobilityVehicleController`/`TurretPilotController`, use `Config.Vehicle` zoom for `ActiveMobilityVehicleId`, raycast `ArcadeHeli` exit & altitude-gate heli ejection shield, add `Recon` horizontal obstacle check, use `Interactable` / callback guard on `EvacuationController` `repairBtn`, let Kaiju `Charge` hit `ModularChunk`, gate `EvolutionController` `1/2/3` against `MenuOpen`, apply `AirSortieBoost` to factory helicopters, add `VehicleDestroyed` Bio-Energy on tanks + tank Kaiju-hit points / Mineral Hide, and set `SoundService.DefaultListenerLocation = None` in Studio Edit properties.
3. **Live Studio & Multi-Client Verifications:**
   - Verify actual `TurretPlacementService` rooftop turret placement + collapse drop + parachute ejection (granting points via `EconomyService` in test probe).
   - Verify `ArcadeHelicopter` horizontal flight, `UP`/`DOWN`, `105`-stud ceiling clamp, rooftop landing, and safe parachute exit + real `DrivePrompt` tank boarding.
   - Run a **native two-client Studio regression** (Shuffle-Bag alternation, `Spectator` late join, guest vs. host Tier-3 restriction, owner seat reclaim, multi-city `KaijuHealth` scaling).
   - Profile with `rbx-device-simulator-lua` (iPad viewport), `rbx-scene-analysis`, and `rbx-perf-profiling`.
4. **Build `M8` — Audio API SFX, Original Kaiju Roster & Polish:**
   - Create/source `£0` Audacity-edited original SFX (`AudioPlayer` + `AudioEmitter` wired into `AudioController`'s `CitybreakersMasterFader`).
   - Rig/integrate *Tecton* (`KJ_Tecton_Blockout.blend`) plus a 3rd original Kaiju (*Tempest* rooftop leaper or *Voltscale* bio-sieger).
   - Run full security + iPad-perf + visual-screenshot review pass, commit, push, and update `docs/PLAYTESTS.md`, `docs/DECISIONS.md`, and `CHANGELOG.md`.
