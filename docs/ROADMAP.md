# Production roadmap

> **Status note:** This is the original phased production plan. Phases 0 to 4 and milestones M0 to M8 (two four-city maps: Storm Island and The Deep; three sculpted kaiju: Brontide, Tecton, and Maelgrim; solo play on both sides; core shields; factory shop; weapons; jetpack; packs; evolutions; and rebuilt audio) are now implemented in code. What remains open is human playtesting on physical iPads, phones, and consoles, sound mix review by ear, multi-commander balance, and Roblox age-rating evaluation. See [../README.md](../README.md), [PLAYTESTS.md](PLAYTESTS.md), and [../CHANGELOG.md](../CHANGELOG.md) for current facts.

This roadmap assumes a small, part-time human team using Codex for implementation support. Calendar estimates are directional; phase gates matter more than dates. The entire implementation uses free tools and original assets.

Every phase begins with the relevant question in [RESEARCH.md](RESEARCH.md) and ends with evidence recorded in [DECISIONS.md](DECISIONS.md). Do not expand a system merely because its implementation is complete.

## Phase 0 — Pre-production and pipeline (week 1)

### Deliverables

- Product pillars, audience, rating, and non-goals agreed.
- Research ledger, hypothesis register, and initial instrumentation events agreed.
- Rojo repository, formatter, linter, Git workflow, and Studio plugin working.
- One-page art direction and scale guide.
- Greybox test place connected to Rojo.
- A thirty-minute design session with a young player to choose the starter kaiju's silhouette, movement, power, and name.

### Exit gate

A code change can move from Git to Studio, run in a local playtest, and be reverted safely.

## Phase 1 — Kaiju feel prototype (weeks 2–3)

### Deliverables

- Temporary block kaiju with a custom camera.
- Server-validated basic attack, charge, and signature ability.
- Hit reactions, cooldown indicators, and temporary sound effects.
- Keyboard/mouse, gamepad, and mobile control layouts.
- One target dummy and one breakable test wall.

### Tests

- Input latency and readability on mobile emulation.
- Network ownership and exploit-resistant hit validation.
- Camera clipping near buildings.

### Exit gate

Moving, attacking, and breaking the wall is enjoyable for five minutes without progression.

## Phase 2 — Destruction sandbox (weeks 4–5)

### Deliverables

- Three-state building destruction system.
- CollectionService tags and attributes for destructible assets.
- Modular warehouse, substation, and street-kit placeholders.
- Server state with client-only debris and effects.
- Debris pooling and cleanup budgets.

### Tests

- Twenty buildings collapsing in sequence.
- Late-joining client receives the correct collapsed state.
- Collision and navigation remain usable after destruction.

### Exit gate

Destruction is readable, repeatable, synchronized, and maintains the target frame rate.

### Phase 2D — Sustained Beam and destruction spectacle

This focused slice comes before enemy production. It must make the existing city satisfying to destroy before new combatants compete for attention.

**Map ownership:** visual environment composition has moved to a human-authored Studio workflow. The checked-in `KaijuFeelLab` and Terrain models are the editable baseline; procedural generation is fallback and measurement scaffolding, not the art-direction authority. See [MAP_AUTHORING.md](MAP_AUTHORING.md).

#### Deliverables

- Replace arbitrary glowing damage seams with impact-local rupture marks. Every accepted structure hit carries a server-derived attack type and quantized surface zone; replicated zone state reconstructs the same holes for late joiners without replaying transient debris.
- Prove archetype-specific damage first on the Arc Power Plant cooling towers: dark interior breach, torn non-emissive rim, attack-scaled silhouette, and no persistent Neon damage indicator. Retain authored health/collision/collapse states rather than runtime fracture physics.
- Replace the phone-failed small circular mark with an attack-scaled irregular breach: layered dark depth, displaced non-emissive rim pieces, and a strict eight-part-per-mark ceiling. Pair Smash with a visibly measured local wind-up, fast strike, impact response, and eased recovery while the server remains authoritative for the actual hit; phase changes alone are not animation evidence.
- Replace the flat-slab five-zone backdrop with bounded native terrain: real terrain water and sand banks at Azure Lake, clear park mounds outside the combat promenade, a layered rocky massif behind Mount Brontide, and perimeter relief that breaks the horizon without blocking the road grid. Increase central tower-height contrast before adding building count.
- Recompose Arc Power Plant dressing around a functional thermal-plant read: paired cooling basins, large generation/turbine halls, visible coolant/service pipes, a fenced transformer and switchgear yard, busbars, and an outgoing transmission gantry. Remove decorative floor-light channels that make the site read as a generic sci-fi plaza.
- Replace the single-impact Beam with a four-second sustained channel and recovery. Four seconds is a stakeholder-selected prototype value, not final balance.
- Keep a server-owned Beam session with bounded begin, aim-update, and end requests. Resolve damage at a fixed low frequency instead of every rendered frame; validate the living character, direction cone, duration, cadence, range, and cooldown on every session.
- Let the Beam draw a destructive path by damaging successive unique structures as aim moves or earlier structures collapse. Reuse the existing destructible registry, collision group, state machine, and cleared-rubble behaviour; cap targets per sample and per channel.
- Keep the visible Beam attached to Brontide's mouth and eased head aim for the full channel. Pool or reuse its trail, impact, and debris presentation rather than creating new instances every frame.
- Add scalable impact tiers: damage chips and sparks; collapse dust, shock ring, pooled chunks, silhouette transition, sound layers, and a brief local camera response; and one restrained chain finisher when several structures collapse.
- Add Reduced Effects controls that suppress strong shake and flashes, plus an automatic low-effects profile with shorter lifetimes and fewer particles on the representative mobile baseline.

#### Research spike

Compare bounded repeated `Spherecast` traversal with a native swept-volume overlap approach in one five-to-eight-building street. Select the smallest native query that preserves occlusion, supports successive targets, and stays within the server frame budget. Do not introduce a combat or effects framework unless the spike proves the existing service boundaries inadequate.

#### Validation

- Sweep across low, tall, near, distant, and partially occluded buildings with mouse, touch, and gamepad aim.
- Confirm one channel cannot exceed its duration, sample rate, unique-target cap, or damage budget even with malformed or repeated remotes.
- Stress a twenty-building chain while recording client/server frame time, memory trend, network traffic, active fragments, and concurrent emitters on a physical phone.
- Verify that damaged and collapsed states remain visually distinct after effects finish, late joiners reconstruct authoritative states, and two clients cannot double-apply one player's Beam samples.
- Confirm repeated hits create at most the configured persistent marks per structure, no damaged archetype uses placeholder Neon geometry, and reset/collapse removes localized marks without leaving client instances behind.
- Confirm Smash moves named visible Brontide shell parts by at least a provisional six studs, restores every dedicated shell-pivot offset, does not double-play on predicted confirmation, and still produces exactly one server-authoritative hit per accepted request.
- Raycast the generated mountain, park mound, and lake to verify tall Rock terrain, walkable Grass relief, and native Water respectively; record terrain cell count and retain the existing world-part ceiling.
- Check Reduced Effects, photosensitivity-safe flashing, camera comfort, and aim readability with no coaching.
- Ask phone testers to identify Arc Power Plant without reading its sign and name the visual clues they used; treat recognition from the cooling towers alone as insufficient evidence for the whole district.

#### Exit gate

The Beam visibly traces a controllable path through multiple buildings, each confirmed impact feels substantially stronger than the current prototype, all transient effects return to rest, and the representative phone remains at or above the provisional `30 FPS` destruction threshold without unbounded instance, memory, or remote growth.

### Phase 2E — Genuine mixed-scale players

Prove one human-scale player and one physically giant Brontide in the same server before rebuilding the full city or producing human-versus-kaiju progression. See [MIXED_SCALE_PLAYERS.md](MIXED_SCALE_PLAYERS.md).

**Status:** foundation implemented and automated two-client regression passed on 2026-08-01. Physical-device controls/performance and a useful human role remain open exit gates.

#### Deliverables

- Server-owned `Human` and `Kaiju` roles with solo-safe assignment, role-specific spawning and automatic human promotion if the kaiju leaves.
- One provisional `60–75` stud Brontide beside an ordinary `5–6.5` stud R15 human, with actual model bounds maintaining at least a provisional `10:1` standing-height ratio.
- Separate role metrics for movement, camera, spawn clearance, collision and combat reach.
- Non-colliding human/kaiju character groups so the giant cannot fling a human; explicit server spatial queries remain the only source of combat and destruction outcomes.
- A smooth kaiju contact hull that physically blocks humans while server queries apply capped contact damage and knockback; raw limb collision remains disabled.
- A stylized cross-device human blaster, damageable Humanoids for both roles, kaiju attacks that can defeat humans, and role-preserving respawn.
- A small human-scale doorway/approach reference inside the greybox and one useful mixed-role interaction before any production-scale human content.

#### Validation

- Run the native two-client Studio regression with one kaiju and one human, including role replication, actual bounds, respawn/promotion, collision filtering and human rejection from kaiju-only remotes.
- Extend the regression through human fire damaging the kaiju, a kaiju attack defeating the human, role-preserving human respawn, and contact-hull collision/damage checks.
- Verify both cameras, touch controls, human-scale navigation and kaiju-scale traversal on a physical phone.
- Measure client/server frame time, memory, moving character parts and streaming behaviour with both roles present.
- Conduct an uncoached two-player test in which both roles complete a useful task and can explain their contribution.

#### Exit gate

The size difference exists in replicated model bounds rather than camera presentation alone; both roles remain controllable and useful; contact cannot fling either player; server authority and solo play remain intact; and the representative phone passes the provisional performance gate.

## Phase 3 — Complete asymmetric round loop & single-city vertical slice (weeks 6–7)

See [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M0–M3`) for the exact milestone checklists, contracts, and acceptance gates.

### Deliverables

- **M0 (Slice A):** Runtime-verify and land the preserved drivable-tank + particle-beam WIP (`wip/mac-handoff-20261018/kaiju-citybreakers`), measure tank server-movement latency, and run the mandatory uncoached 1v1 `H9` combat test.
- **M1 (Slice B1):** Command Overlook playable Waiting Area, iPad-first menus/HUD/Settings (`Reduced Effects`, Kaiju Opt-Out), fair Shuffle-Bag Dice-Roll role reveal, max `6`-player server rules, single-life Kaiju + core-kill heal, solo Kaiju vs. AI-defended city, and one unique destructible City Core with full win/loss/rematch recovery.
- **M2 (Slice B2):** Stage-1 Mobilization capture of dormant starter emplacements, server-authoritative personal defender points (combat > idle), manual surface-snapping street + rooftop turret placement (linked to building collapse via `SupportStructureId`), street-to-roof access, 3-tier turret upgrades, and incremental iPad rig profiling (`4 -> 8 -> 12`).
- **M3 (Slice B3):** Unified server-validated manual turret possession (shared reticle, safe rooftop parachute ejection, AFK handback, host-priority seat claim, and host-safe guest spending permissions).

### Exit gate

One complete 6–8 minute round works end-to-end from Command Overlook through Shuffle-Bag Dice Roll, Stage-1 mobilization, manual turret placement/upgrades, unit possession, win/loss resolution, and automatic rematch on desktop and iPad with zero manual intervention.

## Phase 4 — Kaiju march economy, full vehicles, dynamic skyscrapers & 4-city scale (weeks 8–9)

See [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M4–M7`) for detailed slice gates.

### Deliverables

- **M4 (Slice C1):** Visible Kaiju Bio-Energy economy (`EnergyValue` + frontier depots + outward interception mobs + core collapses), bounded outward patrol waves (tanks, helicopters, lightweight aerial scout drones), and three diverse Kaiju Evolution branches (Siege, Juggernaut, Mobility/Anti-Air) with safe core-collapse/timeout upgrade UI.
- **M5 (Slice C2):** Fast Recon/Transport ground vehicle (`45–65 studs/s`) for essential city traversal, plus arcade piloted helicopters (`55–80 studs/s`, auto altitude hold, optional `UP`/`DOWN`, airspace ceiling near Kaiju reach, rooftop landing, safe parachute ejection) gated on M0 tank latency data.
- **M6 (Slice D1):** Hybrid **Modular Structural-Chunk Dynamic Destruction** for hero skyscrapers (`6–16` anchored chunks, compact bitmask replication, structural collapse bringing down rooftop turrets, pooled client falling slabs) paired with lightweight staged filler buildings, iPad stress-tested before rollout.
- **M7 (Slice D2):** Massive streamed multi-city world (`3,500–5,000+` studs) with atmospheric haze, always-on Kaiju horizon marker, 3–4 deterministically activated cities, four unique City Core global perks, optional neutral between-city capture outposts, and map-pick evacuation preserving individual personal points with capped late-game sinks.

### Enemy and defender AI rules

Enemy and allied AI decisions, health, damage, targeting, points, and rewards remain strictly server-owned. Clients predict only harmless presentation. Active unit counts (`<= 20` active AI units), perception frequency (`<= 5 Hz`), articulated turret rigs (incrementally profiled `4 -> 8 -> 12`), projectiles, and pooled effects remain explicitly budgeted for modern consumer iPads; see [ENEMY_SYSTEM.md](ENEMY_SYSTEM.md) and [TURRET_SYSTEM.md](TURRET_SYSTEM.md). *(Legacy co-op boss mech and Dominion enemy-base shield mechanics are moved to the post-slice backlog.)*

### Exit gate

Solo Kaiju runs and 5-player (`1` Kaiju vs. `4` Defenders) matches complete cleanly in 6–8 minutes on mixed desktop + iPad hardware at `>= 30 FPS` during heavy collapse, with players naturally relying on vehicles to traverse cities and evacuate without griefing.

## Phase 5 — Original art production (weeks 10–11)

### Blender deliverables

- Brontide production model, efficient rig, and animation set.
- Idle, locomotion, combo, charge, tail slam, hit, knockdown, victory, and defeat animations.
- Modular city kit with intact, damaged, and collapsed variants.
- Defence drone and boss silhouette pass.

### Studio deliverables

- Import scale and naming validation.
- Materials, effects, lighting, LOD strategy, and collision proxies.
- Server-synchronized day/night cycle with authored dawn, day, dusk, and night presets; gradual transitions; and no gameplay logic that depends on a client's local clock.
- Night readability pass for Brontide, destructible states, roads, objectives, attacks, and touch controls, using a fixed light/shadow budget instead of multiplying dynamic lights across the city.
- Animation event integration.

### Day/night validation

- Measure client frame time, memory, shadow cost, and visible-light count at every preset on the representative mobile baseline before enabling continuous cycling.
- Verify that a late-joining client receives the current phase and that all clients remain visually synchronized without per-frame remote traffic.
- Run uncoached visibility tests for navigation, building-state recognition, Beam/Charge telegraphs, objective markers, and accessibility settings at the darkest approved night value.
- Keep the cycle cosmetic during the vertical slice; weather, defender behaviour, spawn rates, and night-specific rewards require separate research and playtest gates.

### Exit gate

The production kaiju and complete day/night lighting range communicate scale and power without reducing mobile performance below budget or obscuring gameplay information.

## Phase 6 — UX, audio, and accessibility (weeks 12–13)

### Deliverables

- Mobile-first HUD and ability controls.
- Visual onboarding and objective guidance.
- Original or properly licensed free sound effects, edited in Audacity.
- Colour-blind-safe objective and team indicators.
- Camera shake, flashing, motion, and volume controls.
- Minimal/Mild content maturity review.

### Exit gate

A first-time tester can join, understand the goal, complete a round, and start another without developer help.

## Phase 7 — Alpha hardening (weeks 14–15)

### Deliverables

- Multi-client, device, latency, and reconnect test matrix.
- Performance and memory profiling.
- Security review of remotes, rewards, damage, and state changes.
- Crash/error logging through Roblox's included facilities.
- Private alpha with a small trusted group.
- Prioritized fixes based on observed play, not requested feature volume.

### Exit gate

Three consecutive group sessions complete without data loss, blocking defects, or critical performance regressions.

## Phase 8 — Private beta and launch decision (week 16+)

### Deliverables

- Original title, icon, thumbnails, description, and content questionnaire.
- Creator Hub analytics and funnel events.
- Private beta release with feedback form.
- Decision based on D1 intent signals, completion rate, replay rate, and qualitative fun.

### Launch decision

- Continue toward public release if destruction and replay intent are strong.
- Rework the core feel if users complete the round but do not replay.
- Stop or radically rescope before adding content if the first minute is not enjoyable.

## Post-slice backlog

Items already implemented in the current two-map build (Tecton, Maelgrim, Solo Defender vs. AI Kaiju, rebuilt audio) are recorded in [../CHANGELOG.md](../CHANGELOG.md). Remaining post-slice ideas:

1. Further original kaiju in Blender (*Tempest* rooftop-leaper, *Voltscale* ranged bio-sieger).
2. Physical iPad, phone, and console frame-rate, memory, and sound-mix hardening.
3. Ethical cosmetic-only monetization and Private Server host controls ([MONETIZATION.md](MONETIZATION.md)).
4. **Zombie night** (the owner's idea, 28 December 2026; after the planes of version 38). A mode in which everybody is a commander and there is no kaiju: on the island only, in the dark, a horde comes for one city or for all of them until dawn.
   - "An absolute ton of them": the server keeps places and health, and each device draws cheap bodies, near ones walking and far ones simpler. Aim: 300 to 400 at once (hypothesis; measure frame time and network use on an iPad and a PlayStation before anything else is built).
   - They run along the streets, pile on to guns, tanks and players, and batter buildings down. Guns, factories, vehicles, jets, points and the vote for a mode are what there already is.
   - Halloween look for the whole map: night, fog, a big moon, pumpkins, dead trees, orange and purple light, its own sounds. Cartoon zombies from a free licence, no gore, within [CONTENT_RATING.md](CONTENT_RATING.md).
   - Why: it works alone, and it lets a small group play on the same side. Measure: how often it is voted for, and whether PLAY AGAIN follows more often than after a kaiju round.
5. Optional boss mech or Dominion competitive variant.

## Current next steps

Milestones `M0` through `M8` from [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) have been implemented in code and tested in Studio. The remaining gates before public release are:

1. Run physical-device playtests on real iPads, phones, and consoles for frame rate, memory across consecutive rounds, controls, and multi-commander balance.
2. Review the rebuilt sound mix by ear during live play.
3. Complete Roblox account verification, content rating questionnaire ([CONTENT_RATING.md](CONTENT_RATING.md)), and evaluation steps ([RELEASE.md](RELEASE.md)).
