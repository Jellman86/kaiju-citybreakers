# Decision log

Use [RESEARCH.md](RESEARCH.md) to classify the basis for each decision. For playtest decisions, include the build commit, device, sample size, observed result, and whether players received coaching.

## 2026-08-02 — Human-authored map is the visual source of truth

Store `Workspace.KaijuFeelLab` and `Workspace.Terrain` as focused Roblox XML model sources, capture them from an ignored saved Studio place, and preserve them whenever Play starts. Keep the procedural builder only as a fallback for an intentionally empty place and as reusable metric scaffolding.

Basis: direct stakeholder feedback correctly identified that screenshot sampling, instance counts, and procedural coordinates do not provide continuous spatial judgement or convincing art direction. Roblox supplies a native visual Terrain Editor, while Rojo supports model files as project paths but does not reverse-sync Studio edits to the filesystem. Separating the two world roots from Rojo-owned scripts lets a human compose the map visually without introducing a second script source of truth. The solution uses only existing free tools and Git LFS already registered by the project.

Risk and review condition: XML world models are large and visually opaque in code review, so each capture must be rebuilt and inspected in Edit mode, with gameplay and device regression proportional to the change. Revisit asset partitioning if repeated captures materially consume the project's free Git LFS allowance or create merge contention.

## 2026-08-01 — Core format *(Superseded 2026-12-23)*

Choose a cooperative kaiju rampage roguelite as the first product. Treat competitive territory control as a later mode, not the initial build.

*Superseded on 2026-12-23 by the asymmetric 1-Kaiju vs. 3–4 City Commanders decision below.*

Basis: platform evidence plus project inference. Roblox's design guidance supports social play, while solo support prevents the first prototype from depending on server population. The superiority of this format for our players remains a testable hypothesis.

## 2026-08-01 — Vertical-slice scope

Build one kaiju, one compact district, one enemy, staged destruction, and one complete round before additional content.

Basis: project inference. Combat feel and destruction are the riskiest assumptions and should be tested before content production.

## 2026-08-01 — Original IP only

Use entirely original characters, designs, names, sounds, and branding.

Basis: Roblox intellectual-property requirements plus the zero-cost constraint. Original work gives freedom to publish and iterate without licensing cost or takedown risk.

## 2026-08-01 — Free implementation

Use only free/open-source tools, included Roblox services, original assets, and GitHub Free features.

Basis: explicit project requirement.

## 2026-08-01 — Source ownership

Rojo files own scripts; Studio owns world composition. Use the Studio MCP for world operations and playtesting without independently replacing Rojo-managed scripts.

Basis: engineering inference. One source of truth prevents synchronization conflicts and supports reviewable Git history.

## 2026-08-01 — Authored destruction states

Prefer Intact, Damaged, and Collapsed variants with client cosmetic debris over unrestricted structural physics.

Basis: Roblox performance and security guidance plus a project hypothesis. Staged states make networking, collision, and server authority predictable; client-local bounded debris provides spectacle without making every fragment authoritative.

## 2026-08-01 — Phase 1 dependency and asset audit

Use Roblox-native character, camera, input, tagging, overlap, constraint, and cleanup systems for the Kaiju Feel Lab. Defer general frameworks and adopt no Creator Store character or destruction model.

Basis: the [reuse audit](REUSE_AUDIT.md). Native systems already cover the small slice across devices. Marketplace kaiju results conflict with original-IP constraints, and generic destructible models do not match the authored-state or performance contract. Roblox's official modular city kit remains a Phase 2 candidate pending isolated inspection and profiling.

## 2026-08-01 — Kaiju Feel Lab engineering gate

Keep the current prototype path and proceed to uncoached human testing.

Basis: automated Studio integration at commit `3583660` completed the charge-and-smash loop without runtime errors, but synthetic input is not human evidence. See [PLAYTESTS.md](PLAYTESTS.md). Do not mark hypothesis H1 passed until people unfamiliar with the controls test it.

## 2026-08-01 — Comprehension-first visual blockout

Replace the visible scaled avatar with an original Brontide shell on the native R15 controller, and dress the test lane as a compact city before the first child playtest. Keep both as source-controlled Roblox primitives until their silhouette and layout pass the comprehension test.

Basis: direct stakeholder observation that a human avatar in an abstract arena did not communicate the intended kaiju game. The reuse re-check found no free Creator Store kaiju model that met the originality, provenance, relevance, inspection, and mobile-fit gates. The primitive shell retains proven native locomotion while the city composition supplies scale cues without committing to a production art asset. This is a project hypothesis: an uncoached player should identify the character as a giant monster and the setting as a city within ten seconds.

## 2026-08-01 — One action map across devices

Use Roblox `ContextActionService` to bind each gameplay action once across keyboard/mouse, gamepad, and generated touch buttons. Use `UserInputService.PreferredInput` only to change instructional text, never gameplay authority, and keep interactive HUD content inside `CoreUISafeInsets`.

Basis: Roblox platform documentation plus the project's mobile-first requirement. Native character controls already supply keyboard, thumbstick, touch joystick, and camera behaviour. The game-specific layer adds `Q`/Shift or left trigger/B for charge, mouse/`E` or right trigger for smash, and labelled touch buttons for both. Mixed-input players receive prompts for their most recently preferred input. Actual comfort, reach, and comprehension remain human playtest questions on representative phone/tablet and gamepad hardware.

## 2026-08-01 — Use camera-facing desktop movement without changing touch or gamepad semantics

On keyboard/mouse, lock the pointer, orbit a third-person camera from mouse delta, and align Brontide's yaw with the camera's horizontal forward direction so the creature's back remains toward the player. Keep movement camera-relative, use scroll-wheel zoom and camera collision, and restore Roblox's native camera and auto-rotation whenever touch or gamepad becomes the preferred input.

Basis: stakeholder feedback clarified that the intended reference is a classic behind-the-character action camera rather than independent cursor-to-world aiming. Roblox documents locked-center mouse delta for relative camera input, `CameraType.Scriptable` for experience-owned camera CFrames, and per-frame `Camera.Focus` updates. Character rotation is yaw-only and attacks remain server-authoritative.

## 2026-08-01 — Lay out touch actions within the live action-frame bounds

Compute `SMASH` and `CHARGE` size and position from Roblox's live `ContextButtonFrame`, rather than fixed screen percentages. Keep targets between 72 and 96 pixels, maintain a proportional gap, and stack them in a column immediately left of Roblox's native Jump control whenever the preferred row is obstructed. Clamp the fallback column against the full viewport, not only its narrower parent frame.

Basis: an iPad A16 reproduction showed the former percentage positions resolving inside Roblox's lower-right action frame, not the full screen, leaving a three-pixel action overlap. The first separated row also intersected Roblox's later-created Jump button. Frame-relative anchors, late native-control detection, and a screen-bounded obstacle fallback keep all three actions separated across resolution and orientation changes.

## 2026-08-01 — Make charge legible at kaiju scale

Increase the validated charge from 44 studs/second for 0.45 seconds to 80 studs/second for 0.6 seconds, producing an unobstructed travel budget of approximately 48 studs. On server acceptance, add a client-only 8-degree FOV kick, a short cyan particle burst, and a fading Brontide highlight; none of these cosmetics affect simulation or authority.

Basis: an actual iPad report said charge appeared to do nothing. Reproduction proved that the touch request was accepted but moved only about 20.7 studs, which read too similarly to the 24 studs/second walk speed on a four-times-scale character and distant camera. A roughly 3.3× walk-speed burst plus three brief feedback channels creates a distinct locomotion verb without adding input blocking, hit-stop, or camera shake.

## 2026-08-01 — Adopt the native, proxy-based destructible contract

Use one strict shared contract for full and objective structures: three authored visual variants, one damage-query hitbox, intact and collapsed collision proxies, stable IDs, and sequenced server state. Replicated attributes reconstruct durable state; a compact server event triggers live client feedback. Make each complete structure an atomic streaming model and keep decorative geometry outside gameplay collision and queries.

Basis: Roblox platform documentation supports tags and attributes, collision filtering and bounded spatial queries, atomic logical groups, server-authoritative outcomes, state-change replication, and client-local effects. The approach retains the already proven native overlap and remote path while eliminating hierarchy-specific variant assumptions and streamed Instance arguments. The claim that three states create enough spectacle remains H6, not a proven result.

The Phase 2A reuse audit adopts no runtime dependency or external asset. The official Modern City kit remains a modular-workflow reference because a wholesale import would introduce thousands of mesh parts and scripts before layout or destruction performance is validated.

## 2026-08-01 — Bound client debris with a purpose-built pool

Replace per-collapse `Part` creation and `Debris` destruction with a client-only pool that prewarms ten fragments, grows only to 100, recycles the oldest active fragment at saturation, and unparents inactive entries. Guard every delayed release with an entry generation so a timer from an earlier use cannot hide a recycled fragment. Keep concrete, metal, and lightweight presentation in data profiles and defer dust particles until the representative district is profiled.

Basis: Roblox recommends pooling frequently respawned instances and creating non-authoritative visuals on clients. This is an engineering inference to be retained only if the Phase 2B stress run reduces actual created instances while holding active fragments and cleanup within the configured caps. A generic package is not adopted because this lifecycle is small, local, and game-specific.

Result: automated Studio testing of commit `d21eaae` issued 200 overlapping spawn requests and created exactly 100 parts, recycled 100, peaked at 100 active, returned all 100 to the pool, and left no world instances after teardown. Fifty ten-fragment trials averaged `0.101 ms` on the prewarmed path versus `0.113 ms` for fresh creation plus timed cleanup in the same Studio session. Retain the pool for bounded allocation and lifecycle control. These editor microbenchmarks are not representative-mobile frame-time evidence, so particle dust remains deferred and H6 remains open.

## 2026-08-01 — Derive the first archetypes from Brontide metrics

Build a low broad warehouse, a two-kaiju-height signal tower, and a compact energy substation on a 2-stud grid through one strict destructible builder. Place the north pair beside the spawn-to-gate teaching route and the substation beyond the gate as a future energy landmark. Replace three similarly positioned static shells instead of expanding the world bounds.

Basis: live Brontide extents, movement, charge, camera, and attack dimensions; Roblox's modular-pivot, built-in-material, streaming, reuse, and simple-collision guidance; and the level-design introduce/develop/test/release pattern. Exact scale, health, visibility, and fun remain provisional until automated routing plus uncoached human and representative-device tests are recorded.

Result: the exact-commit Studio regression at `ff95af4` registered all four unique atomic structures without diagnostics. The three new archetypes stayed below their part ceilings, collapsed through the real authoritative hit path at their configured health, selected only the correct client visual and collision proxy, and allowed traversal across the substation rubble slab. Retain this blockout, but require a two-client state/late-stream regression before district multiplication; do not infer human readability or mobile performance from the synthetic run.

## 2026-08-01 — Automate the late-join destruction gate with StudioTestService

Use Roblox's native `StudioTestService` to start one client, collapse a representative structure through the real attack path, then add a second client and compare server state with each client's replicated attributes and local visual selection. Gate the harness on Studio plus an exact versioned test argument so ordinary Play and production sessions remain unaffected.

Basis: separate server and client processes are required to test replication; Roblox now provides a native asynchronous multiplayer-test API, player addition, test arguments, and structured completion. A third-party framework would add dependency and maintenance surface without improving this focused integration test.

Result: exact commit `eeaf523` returned a structured pass with two clients. Both reconstructed warehouse health `0`, state `Collapsed`, and sequence `2`; the initial client saw ten live fragments and the late client saw zero historical fragments. An ordinary Play regression created no test remote and produced no errors. The native harness is retained, and the district-multiplication gate is open.

## 2026-08-01 — Add one low-density park loop before dense streets

Extend west from a truthful cross street into one open park/plaza, then reconnect beside the spawn. Preserve the direct avenue as the critical path and keep all branch connections north of the gate. Use a 40-part expansion ceiling, existing built-in materials, no new lights, and no decorative physics.

Basis: Brontide's measured extents, 48-stud charge, and 24–42 stud camera distances; the level-design introduce/build/release/test rhythm; Roblox's greybox playtest questions; and Roblox's guidance on object density, anchored geometry, collision, shadows, and built-in profiling. Production park kits remain deferred because this is a route and density test.

Result: exact commit `ea02de3` added 38 parts and 11 models with no lights, completed the loop in both directions, kept eight camera rays clear at both distance limits, and preserved the authoritative gate path. Testing also found and closed a legacy side bypass with two primitive cordons. Retain this greybox but require an uncoached layout test and representative-device performance evidence before adding the dense avenue.

## 2026-08-01 — Publish production from a clean Rojo artifact

Treat a commit-labelled `.rbxlx` produced by `rojo build` as the production deployable. Keep live Rojo sync for iteration, restrict it to place `137103245194702`, and publish the tested artifact to that existing place through **Publish to Roblox As**. Require an explicit Studio success result followed by a fresh live-server smoke test.

Basis: Rojo documents built place files and live sync as separate supported workflows. Production version 6 was reported as blank on an iPad even though Studio logged a successful publish from a live-synced session; the server showed the template avatar and baseplate with no city, HUD, or gameplay bootstrap. The same commit built into an isolated place artifact started the server and client, generated all 323 world descendants, and created the Brontide character. Publishing that artifact directly to the existing place returned Studio's explicit success result and destination place ID. Retain artifact publishing so the tested source state and the uploaded DataModel are the same unit.

Follow-up: the artifact removed the Studio template spawn, exposing a join/bootstrap race in production. Commit `61eaea0` disables automatic character loading, builds the world first, and makes the server explicitly load and ground each scaled Kaiju at the generated spawn. Initial spawn and two forced respawns settled on asphalt with zero downward velocity in the isolated release artifact. This ordering is retained because it makes the runtime-generated world's readiness a server-owned precondition for character creation.

Second follow-up: a real phone session on the subsequently published artifact showed only CoreGui and sky. Creator Hub's live Error Report confirmed server and client errors stating `'StudioTestService' is not a valid Service name`, followed by module-load failures. Both production entrypoints were unconditionally requiring the multiplayer regression module, whose module scope acquired that Studio-only service. The server therefore stopped before creating the runtime world and character, while the client stopped before creating the HUD. Production entrypoints now require that harness only inside `RunService:IsStudio()`, the modules defensively guard service acquisition, and repository checks reject module-scope test imports from either entrypoint. Studio automation remains available without being a production bootstrap dependency.

## 2026-08-01 — Expand through the existing staged-destruction contract

Convert the five remaining decorative building shells to the same atomic three-state contract as the warehouse, tower, and substation, then add eight buildings across east and south districts. Extend the foundation and streets with anchored built-in-material primitives; keep one damage hitbox and two simple collision proxies per building, and keep collapse spectacle client-local and bounded. End the permanent gate cordons at the outer faces of the two now-destructible gate towers so a collapsed tower never leaves an invisible wall and can become an earned alternate breach.

Basis: the stakeholder requested that every building be smashable and the map become materially larger. Roblox recommends designing for mobile limits, reusing built-in materials, simple collision geometry, client-local outcome-independent visuals, and instance streaming for larger places. A bespoke physics-collapse system or imported city package would violate the project's validated destruction contract and add unmeasured mobile cost. Exact representative-device frame time, memory, and route comprehension remain open gates.

## 2026-08-01 — Give Charge impact and add a server-owned Beam

During the existing 0.6-second Charge, run a bounded server overlap query against only destructible damage hitboxes, damage each unique structure once, and cap the action at four affected structures. Add Beam as a server raycast along Brontide's validated facing direction with a 180-stud range, two damage, and a four-second cooldown. Send only confirmed origin, endpoint, and hit count to the requesting client for short local visuals.

Basis: Roblox's client-server security guidance requires combat outcomes, cadence, player state, and targets to be validated by the server. `WorldRoot:GetPartBoundsInBox()` matches a moving volume and `WorldRoot:Raycast()` returns the first filtered line target. Charge and Beam therefore reuse the existing collision group, damage service, cooldown/rate gates, and destruction states instead of introducing parallel combat logic. Damage values, action preference, and whether Beam improves the child's play experience remain playtest hypotheses.

## 2026-08-01 — Treat Roblox Jump geometry as live phone layout state

Watch the native Jump button's final absolute position, size, and visibility, then arrange Beam, Charge, and Smash outside that rectangle with proportional gaps. Prefer a horizontal row to the left of Jump and fall back to a bounded vertical column only when the available width is insufficient.

Basis: a physical iPhone screenshot showed Smash sharing the native Jump button's footprint even though the initial Studio layout appeared valid. Roblox creates and settles native controls asynchronously. A one-time descendant callback observed the button before its final geometry; property-driven relayout addresses the observed timing fault and remains subject to a final physical-phone check.

## 2026-08-01 — Expand into five performance-bounded greybox zones

Use a `1400 × 1100` foundation and five distinct material, density, silhouette, and landmark zones: Central City, Titan Park, Arc Power Plant, Mount Brontide, and Azure Lake. Keep all authored building silhouettes inside the existing atomic three-state destruction contract, keep terrain-like dressing non-queryable, use lean state variants for new buildings, and retain instance streaming.

Basis: the stakeholder requested a much larger city with clear places rather than more repeated blocks. Roblox recommends greybox testing, spatially coherent streaming models, anchored static scenery, built-in materials, simple collision, and measuring before optimization. A new imported city kit or unrestricted physics system would discard the validated destruction contract and introduce unmeasured mobile cost. The working-tree audit records 33 valid destructibles and 962 world parts, below the provisional 1,000-part ceiling; zone comprehension and physical-device performance remain unproven.

## 2026-08-01 — Supersede the horizontal Beam ray with shared aimed mouth fire

Use one exponentially smoothed client aim direction for Brontide's head pose and Beam request. Keyboard/mouse derives it from the pointer ray; touch and gamepad use the camera centre. Fire immediate harmless muzzle feedback from the mouth, while the server validates the request against the living character, cooldown, round, finite vector bounds, vertical limits, and a 75-degree forward cone before running a nine-stud-radius native sphere cast against only destructible hitboxes.

Basis: a physical-device report said Beam did nothing. The prior synthetic test hit a tall tower, but the horizontal cast originated above many low roofs, making a valid request appear broken. Roblox's weapon-targeting guidance permits client aim intent only when the server validates origin/context/cadence and resolves the actual hit. The smoothed pose is presentation; server cooldown, cast, target, and damage remain authoritative. The exact lag, turn limits, radius, and visual duration remain playtest parameters.

## 2026-08-01 — Prototype one lightweight scout before a defender army

The first enemy slice contains one server-owned scout-drone archetype with authored air patrol nodes, bounded line-of-sight acquisition, a long telegraph, a slow projectile, stagger, and defeat. Ground units later reuse native `PathfindingService` and modifiers; the boss is deferred until the drone and turret pass readability and performance gates.

Basis: Roblox provides native ground pathfinding and warns that many server-animated Humanoids can be expensive. A flying scout does not need a custom navmesh or ground-path computation. One shared state, team, damage, pooling, and authority contract avoids multiplying parallel AI systems before their contribution to the destruction loop is proven. See [ENEMY_SYSTEM.md](ENEMY_SYSTEM.md).

## 2026-08-01 — Prove a sustained demolition Beam before adding enemies

Insert a focused Phase 2D slice ahead of the scout-drone prototype. Replace the brief one-hit presentation with a bounded server-owned Beam session that accepts rate-limited aim intent, resolves damage at fixed samples, and can advance through successive destructibles as the player sweeps or rubble clears. Keep the mouth/head presentation and tiered impact spectacle client-local, transient, pooled, and scalable through Reduced Effects.

Basis: the stakeholder reports that the Beam needs to last longer, draw a destructive line across targets, and make destruction more spectacular. Roblox's security model still requires the server to validate combat context and cadence, while its performance guidance supports local outcome-independent visuals but warns that particle fill rate, transparency, property churn, and per-frame work can be expensive. A native-query spike against five to eight buildings and a physical-phone stress test therefore precede content rollout. The approximately `1.5`-second channel, sampling cadence, caps, feedback layers, and player preference remain explicit hypotheses rather than settled balance.

## 2026-08-01 — Begin a mixed-scale lab before rebuilding the city

Assign the first player as the solo-safe kaiju and later players as humans, with automatic promotion when the kaiju leaves. Prototype Brontide at scale `10`—expected to produce approximately `60–75` studs of actual height—beside an ordinary avatar. Give the roles separate server-owned spawn and movement metrics, separate local cameras, and non-colliding character groups. Keep all attacks kaiju-only and server-authoritative.

Basis: the stakeholder wants human-size and kaiju-size players to coexist without relying on perceived-scale tricks. Roblox supports manual character loading, custom humanoids, model scaling, per-player cameras and collision groups, but does not publish a generally safe maximum in-experience character scale. The scale, role fun and mobile cost therefore remain hypotheses. The existing R15 controller and original primitive shell are reused for the feasibility build; no external rig, character framework or asset is adopted. See [MIXED_SCALE_PLAYERS.md](MIXED_SCALE_PLAYERS.md).

## 2026-08-01 — Make mixed-scale players opposing combatants

Allow humans and Brontide to damage and defeat each other in the feasibility lab. Humans receive one stylized energy blaster resolved by a server raycast; Smash, Charge, Beam and sustained kaiju contact can damage humans. Both roles retain native Humanoid death and the manual role-preserving respawn lifecycle.

Disable Roblox's automatic passive Humanoid regeneration for the lab. It otherwise changes shots-to-defeat during a sustained exchange and makes damage tuning less legible. Any future healing will be an explicit server-owned mechanic with its own evidence gate.

Direct full-rig collision remains disabled because client-owned articulated giant limbs create an avoidable flinging and exploit surface. A single smooth, massless contact hull physically blocks human characters, while a throttled server overlap owns contact damage and clamps knockback. This satisfies the requested physical confrontation while keeping the damaging outcome authoritative. The tuning and the stability of even this bounded proxy remain hypotheses until a physical two-device test.

## 2026-08-01 — Replace glowing damage placeholders with localized authored rupture

Keep the server-owned `Intact`, `Damaged`, and `Collapsed` gameplay states, but add a separate fixed-width surface-zone string updated on every accepted hit. Smash, Charge, and Beam provide only server-derived impact geometry; the server quantizes it and replicates compact durable state. Clients render at most two non-physical rupture marks per damaged structure and reuse the existing debris pool for transient chips.

Basis: direct stakeholder playtest feedback identified the cooling tower's persistent orange Neon `EnergyFracture` slab as unconvincing. Inspection confirmed that repeated hits discarded location and attack type and emitted no new visual event unless the whole structure state changed. Roblox-native attributes, spatial geometry, and local cosmetic instances solve that observed failure without a framework, runtime CSG, EditableMesh permission, or authoritative rubble. Two marks, twenty-four zones, primitive cavity construction, and attack-specific diameters are provisional implementation thresholds pending physical-phone comparison.

## 2026-08-01 — Enlarge rupture depth and animate Smash after the phone gate

Keep the authoritative surface-zone contract, but replace each small five-part mark with at most eight client-local parts: three overlapping dark cavity layers and five displaced non-emissive rim pieces. Clamp the authored attack shape against the struck face so small buildings do not receive oversized geometry. Increase the provisional Smash diameter and give Charge and Beam distinct wide-tear and narrow-scar proportions.

Add a dependency-free procedural Smash pose on the existing R15 shoulder and waist motors: brief eased anticipation, fast downstroke, one impact callback, and eased recovery to the captured joint offsets. The client may predict this presentation for responsiveness, but it sends only the existing ability request at the strike moment; the server retains cooldown, role, round, character, spatial-query, damage, and result authority. A matching result sequence suppresses duplicate local playback, while non-predicted Studio requests still exercise the animation path.

Basis: the first physical-phone screenshot proved location correctness but showed that the twelve-stud circular mark read as a small flat bullet hole relative to Brontide and the cooling tower. The enlarged eight-part ceiling and animation timings are provisional H7/H10 parameters. If the second phone comparison still reads as decoration, preserve the server metadata and replace only the renderer with original archetype-specific breakaway meshes rather than adding runtime CSG or an external destruction framework.

## 2026-08-01 — Recompose Arc Power Plant around functional visual grammar

Remove the cyan floor-light grid and organise the district as an original stylized thermal plant: two cooling towers and basins feed visible coolant/service pipes toward the generation halls; a separate fenced switchyard contains repeated transformer bodies, insulators, breakers and elevated busbars; an outgoing gantry points toward the grid; concrete service lanes retain traversal space.

Basis: a physical-phone screenshot showed that the current district read as generic box buildings on a glowing plaza with one visible cooling tower. DOE, National Grid and EDF sources consistently tie recognizable power generation to grouped turbine/generator or heat-recovery buildings, cooling infrastructure, dense pipes/cables, voltage step-up equipment, switchgear/busbars, site control and transmission connections. The blockout uses original native primitives, no real operator branding, no external asset, and no claim of engineering-scale fidelity. Uncoached child recognition and phone performance remain the gates.

## 2026-08-01 — Supersede the overwritten Smash tween with dedicated visual-shell pivots

The previous regression counted animation starts and phase recovery, but a physical-device tester saw no wind-up or body motion. Roblox's avatar animation pass overwrote the tweened shoulder and waist transforms before display. Attach Brontide's visual shell through dedicated `Motor6D` pivots, animate their persistent `C0` offsets through a bounded `0.87`-second wind-up/strike/hold/recovery sequence, and measure displacement of named shell parts rather than treating internal phase changes as visual proof.

The client still sends the existing basic-attack intent only at the authored impact moment. Cooldown, role, round state, hitbox, targets, damage, and result remain server-authoritative. Six studs of visible shell displacement is a provisional engineering gate, not evidence that the timing feels powerful.

## 2026-08-01 — Replace the flat backdrop with bounded native terrain and skyline contrast

Use Roblox smooth Terrain for broad relief rather than adding hundreds of Parts or importing a terrain plugin/heightmap. Keep roads, spawn areas, the park promenade, and destructible foundations on the validated flat movement plane; place park mounds at open-space edges, native Water and overlapping Sand banks under Azure Lake, a tall layered Rock/Grass massif behind Mount Brontide, and low relief around the city perimeter. Increase selected central tower heights, add four bounded destructible infill buildings, and replace one giant city slab with separate urban pads so native grass breaks up the built area.

Basis: player-height iPhone inspection showed a continuous level slab and many roofs near Brontide's own height, so labels—not landform or skyline—carried district recognition. Roblox documents native smooth-terrain fill operations and recommends built-in materials, streaming, instance reuse, and representative-device profiling for large mobile worlds. The automated blockout now contains `37` destructibles and `1,064` world Parts beneath a provisional `1,250`-Part ceiling; the operation count, six-stud Smash displacement, mountain height, park-mound height, terrain cell count, skyline proportions, traversal, and subjective city credibility remain provisional test gates.

## 2026-08-02 — Pull a bounded capturable-turret feasibility slice ahead of the scout drone

Use the four user-placed turret models as sanitized visual shells only. Remove every imported script, remote, sound, effect, mover, value, and seat behaviour; anchor their parts; register exact provenance and audit results; and supply gameplay through one strict source-controlled server service. Turrets use neutral/capturing/contested/owned state, pause while contested, require an uninterrupted opposing capture, select only living visible opposing players, and stop firing unless owned and uncontested.

Do not implement all attacks as the same recoloured ray. Machine-gun and minigun shots use server raycasts with different wind-up/cadence presentation. Cannon shells and rockets are bounded logical projectiles using fixed-rate swept server raycasts; cannon impacts are smaller and faster, while rockets are slower, more visible, and apply a larger server-owned radius. Clients render only fixed-cap non-physical trails, projectile bodies, lock cues, and impacts.

Basis: the stakeholder already placed turret candidates and requested MOBA-like capture plus distinct projectile behaviour. Roblox's official weapon guidance distinguishes instantaneous and physically simulated hit checks and separately documents moving rocket effects and exploding projectiles. Roblox also requires authoritative gameplay state and warns that Creator Store models are a common backdoor source even after moderation. Exact capture, lock, range, cadence, speed, damage, radial falloff, targeting priority, visual treatment, and whether the mechanic improves this game are H12 hypotheses. The exception to the former drone-first order is limited to one four-turret feasibility scene; neither system may be populated map-wide before its readability, multiplayer, security, and device-performance gates pass. See [TURRET_SYSTEM.md](TURRET_SYSTEM.md).

## 2026-08-02 — Separate the first rogue-kaiju AI from its replaceable visual

Build one server-owned rogue-kaiju actor before the scout drone so the complete turret system has a non-player target. Clone its visual from the Edit-visible `EnemyTemplates` folder at a movable tagged spawn. Keep target acquisition, bounded native pathfinding, telegraphed melee, health, damage, and defeat in strict source code; use an original primitive proxy until the map owner imports a model that passes the reuse audit.

Basis: the stakeholder owns map composition, model importing, and testing while Codex owns code and model contracts. Separating `EnemyRoot` and stable template/spawn names from visual descendants lets either side iterate without overwriting the other. Exact movement and combat numbers remain untested hypotheses, and the actor cannot be multiplied before physical-device and multiplayer evidence.

## 2026-08-02 — Rig the visible turret shells and deepen the first enemy before multiplication

Convert each of the four sanitized turret shells into an anchored-root assembly with native yaw and pitch `Motor6D`s. Weld the real body and weapon geometry to those carriers, place a moving visual muzzle at the barrel, and have clients ease the presentation toward the target position selected by the server. Retain the hidden anchored aim reference for deterministic authoritative hit resolution, and reject any rig whose motors or assembly root do not match the contract.

Expand the single `Riftback` actor from nearest-player chase into a bounded server-owned behaviour loop: patrol, FOV/line-of-sight vision, hearing, target hysteresis and memory, last-known-position investigation, blocked/stuck path recovery, swipe/lunge selection, cumulative-damage stagger, low-health enrage, and defeat. Animate its original jointed proxy locally from replicated state while leaving target selection, movement, hits, health and defeat authoritative.

Basis: the visible shell—not a proxy overlay—must aim for the placed model to communicate turret intent. Roblox assemblies and `Motor6D` solve two mechanical pivots without a Blender round trip, while native pathfinding and `Path.Blocked` avoid a custom navigation implementation. A Studio smoke test measured non-zero displacement of visible shell geometry on all four turrets (`2.319`, `3.693`, `0.984`, and `3.613` studs), but orientation, state readability, mobile performance and multiplayer fairness remain H12/H13 human-test gates.

## 2026-08-02 — Require royalty-free commercial use and legitimate underlying IP separately

An adopted external asset must cost `£0` and permit use and necessary modification in a monetised Roblox experience without purchase, subscription, revenue share, royalties, usage fees, or later payment triggered by earnings. Separately, the uploader must own the work or have authority to license every protected element. A free or permissive fan upload cannot grant rights to someone else's character.

Basis: Creator Store terms govern use on Roblox services, but Roblox's IP rules still require ownership or permission for underlying content. The quarantined `Mire Godzilla` candidate was therefore removed despite being listed free; it also contained four scripts/modules and an unprofiled 119-mesh visual. Original work or a demonstrably authorised commercial asset remains the replacement route.

## 2026-08-02 — Add one factory objective as the bridge to urban-island conquest and future MOBA lanes

Implement one generic `ReinforcementFactory` contract rather than hard-coding the current game mode. Its server-owned owner, state, lane, spawn profile, linked destructible, capture progress, route markers, and bounded unit caps support the present cooperative assault and allow a later mode to enable allied production without replacing the objective system. Enemy ownership produces tanks and helicopters; capture or linked-building collapse stops production; capture transfers explicitly linked turrets.

Keep the first vehicles as original primitive proxies. Their gameplay roots, health, targeting, route movement, distinct travelling projectiles, and damage integrate through the existing enemy registry and combat services. Candidate Creator Store tank/helicopter visuals remain research leads until rights, contents, performance, collision, and device gates pass.

Basis: Roblox recommends layout-first greyboxing and testing traversal, orientation, choices, and bypasses before environmental art. Native streaming and pathfinding are appropriate building blocks for a larger authored world, while Roblox security guidance requires objectives, spawning, movement, hits, health, and ownership to remain authoritative. Whether factory capture improves pacing or just adds complexity is H14, so only one city-island slice may be built before evidence.

## 2026-08-02 — Make factory control asymmetric and aim both ranged attacks through one reticle

The first factory begins neutral and hostile to every nearby player. Only living human players inside its authored zone advance capture; kaiju presence neither captures nor contests it. Human capture transfers the factory, its active vehicles, future reinforcements, and explicitly linked turrets to the Human side. Brontide's alternative is physical demolition of the linked destructible, which permanently stops production for that round. A local world-space ring and event-driven ownership/progress label expose the otherwise server-only objective state.

Keyboard/mouse players use one bounded pointer-driven reticle with the custom third-person camera. The human blaster resolves immediately through the reticle; Brontide's Beam and visible head continue to approach that same intent with the existing smoothing. Touch and gamepad retain a centred reticle and native camera behavior. The client computes presentation and aim intent, while the server derives the true muzzle, validates role, life, cadence, finite direction, forward cone, allegiance and obstruction, and owns all damage.

Basis: Roblox's custom-camera guidance explicitly supports over-the-shoulder views, its UI guidance recommends safe-area-aware important HUD, and its client/server security guidance requires weapon origin, target, obstruction, firing cadence, team relationship and living state to be checked authoritatively. Whether neutral pressure, human-only capture, the virtual-reticle travel, shoulder offset, and Beam lag are understandable and enjoyable remains a playtest hypothesis; the first two-client and physical-device test must decide before factories are multiplied.

## 2026-08-02 — Fix desktop aim to a stable shoulder reticle

Keep the keyboard/mouse reticle fixed at a provisional `5.5%` of viewport width to the right of centre while the captured mouse controls the camera. Touch and gamepad retain a centred intent point. Remove the second mouse-delta consumer from `AimController`; the camera now owns mouse motion, and the reticle owns the exact `ViewportPointToRay()` position displayed to the player.

Human fire and Beam continue to send that ray-derived direction. Smash and Charge now send it as well; the server reduces those two physical attacks to a horizontal direction, rejects non-finite or more-than-`75°` off-forward intent, and retains authority over their hitboxes, movement, damage, cooldown, and state.

Basis: an owner keyboard/mouse playtest reported that normal aiming placed the crosshair far to the left and that attacks must converge on the visible point. Inspection found that `CameraController` and `AimController` both consumed `GetMouseDelta()` while the pointer was locked: the camera rotated and the virtual reticle accumulated the same movement toward the edge. A stable shoulder reticle matches the established captured-mouse camera model and eliminates that competing state. The `5.5%` offset is a provisional tuning value; an owner test must confirm perceived alignment for both human and kaiju scale before publication.

## 2026-08-02 — Make captured production a human reward and demolition the kaiju objective verb

Supersede neutral factory pressure and two-role turret capture. A neutral factory remains dormant until a living human completes its server-owned capture; capture starts bounded Human-owned tank and helicopter production and transfers linked turrets. Kaiju presence never advances or contests capture. Brontide instead damages turret health with Smash, Charge, or Beam and permanently stops factory production for the round by collapsing its linked structure.

Captured vehicles retain authored routes but only fire with server-confirmed line of sight. They prefer an existing visible target before switching, remember it briefly after occlusion, lead projectiles from measured travel time and target velocity, and advance past a route node after bounded lack of progress. These are small extensions to the existing server loop, not a general behaviour-tree dependency.

Beam is now a four-second server-owned session fired by right-click, `R`, gamepad, or touch. The client sends rate-limited aim intent; the server validates the living kaiju, round, cooldown, direction cone, duration and cadence, resolves fixed-rate sphere casts, and sends cosmetic endpoints. The client reuses two thick beam parts and emits capped impact particles instead of allocating a new beam every sample.

Basis: stakeholder playtests requested human capture as the strategic reward, kaiju destruction as the asymmetric alternative, dormant neutral factories, more credible vehicle behaviour, and a longer, stronger mouse-following Beam. Roblox's authority, raycast, and performance guidance supports bounded server outcomes and client-local transient effects. Four seconds, damage, health, target-memory, lead and stuck thresholds remain provisional playtest values.

## 2026-12-23 — Pivot to asymmetric 1-Kaiju vs. 3–4 City Commanders on a massive iPad-targeted map

Adopt asymmetric **1-Kaiju vs. 3–4 City Commanders** as the game's primary design north star, documented end-to-end in [GAME_DESIGN.md](GAME_DESIGN.md) and sequenced for execution in [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) (`M0–M8`).

**Superseded earlier decisions:**
- `2026-08-01 — Core format` (co-op-only PvE roguelite first, competitive deferred).
- First-player-always-Kaiju role assignment in `KaijuService` (replaced by server Shuffle Bag with animated Dice-Roll reveal + Kaiju Opt-Out toggle; solo `1`-player servers remain Kaiju vs. AI-defended city).
- Permanently neutral city defences (replaced by a **two-stage match rhythm**: quick Stage-1 Mobilization capture/activation of dormant starter city emplacements for startup points while the Kaiju smashes frontier depots/patrols, transitioning into defender-owned cities with manual ground + rooftop turret placement; neutral capture remains for optional between-city side outposts).

**Core design commitments adopted:**
- **Waiting Area & Menus:** Playable Command Overlook waiting deck with live battle overlook, showcase pedestals, test pad, late-joiner spectate/reinforcement flow, animated Shuffle-Bag Dice Roll, Settings (`Reduced Effects`, Kaiju Opt-Out), and Results/MVP auto-rematch.
- **Complete Round Rules:** Max server size `6` (`1` Kaiju + up to `4` active City Commanders); single large Kaiju HP bar (no Kaiju respawn, healing ~`20–25%` + Evolution pick on each Core collapse); Defender bunker respawns with spawn protection; clean mid-round disconnect handling.
- **Individual Economies & Grief-Free Evacuation:** Server-authoritative personal points per defender (combat/piloting income > idle upkeep); fallen-city defenders receive a first-hit catch-up grant, pick a surviving city on a map picker, and teleport there while keeping their own points (never spending the host's bank or overriding host turret choices), with AFK seat handback, host seat priority, and capped late-game sinks.
- **Manual Ground & Rooftop Turret Placement + 3 Tiers:** Surface-snapping placement of the 4 sanitized turret shells onto streets and intact destructible rooftops (`SupportStructureId` collapse linkage) with 3 crisp visual tiers and incremental iPad rig profiling (`4 -> 8 -> 12`).
- **Massive Vehicle-Scale World & Full Possession:** `3,500–5,000+` stud streamed map where Fast Transports, Combat Tanks, and Arcade Helicopters (auto altitude hold, airspace ceiling, rooftop landing, safe parachute ejection) feel essential, paired with an always-on Kaiju horizon marker and Kaiju Bio-Energy earned from buildings + outward interception mobs.
- **Hybrid Modular Dynamic Destruction on Consumer iPads:** Explicitly target reasonably modern consumer iPads (`45–60 FPS` target, `>= 30 FPS` collapse floor, strict client memory headroom) using `6–16`-chunk anchored modular destruction on hero skyscrapers and fast staged destruction on peripheral blocks.
- **Ethical Monetization Policy:** Strictly zero pay-to-win and zero paid Kaiju priority; optional post-slice cosmetics and Private Server host controls are documented separately in [MONETIZATION.md](MONETIZATION.md).

**Basis:** Direct stakeholder direction plus Opus 5.5 design review findings, aligned to the already-implemented mixed-scale/turret/factory/vehicle architecture and Roblox's server-authority, streaming, and hardware-profiling guidance. All gameplay-balance, economy, evacuation, placement, helicopter, scale, and modular-destruction claims are registered as testable hypotheses `H15–H21` in [RESEARCH.md](RESEARCH.md).

**Standards Exception Record (`PROJECT_STANDARDS.md`):**
- **Owner:** Project owner (`Jellman86`).
- **Exception:** Moves asymmetric PvP/territory gameplay ahead of the original co-op PvE vertical-slice gate and begins planning defender progression (`M2+`) before uncoached `H9` combat evidence is logged.
- **Risk:** Expanding progression, multi-city scale, or dynamic skyscrapers before proving basic `1v1` mixed-scale combat (`H9`), Stage-1 mobilization feel (`H15`), and tank latency (`M0`) could build complexity on an unproven foundation or exceed iPad rig/memory budgets.
- **Review Condition & Mandatory Gate:** **Do not begin `M2` progression or `M5–M7` expansion** until `M0` records an uncoached `1v1` `H9` playtest and tank latency measurement in [PLAYTESTS.md](PLAYTESTS.md), and revisit Stage-1 starter capture (`H15`) via its config flag if testers report opening activation feels repetitive.

## 2026-12-23 — M1–M7 remote build-out, security hardening, and reversible backdrop exception

- **Context & Stakeholder Scope:** While working remotely ahead of the Opus 5.6 usage reset (`~14:00Z`), the stakeholder explicitly directed building as far as possible across the `M0–M8` specification (stacked on feature branches leaving `origin/main` clean at `ca1ddc3`), producing original Blender models (`£0`) alongside audited free-to-use assets, keeping turrets visibly tracking targets, making the map feel dense, organic, pretty, and massive, and running cross-model review passes (Opus 5.5 + Gemini Neon).
- **Provisional Project Thresholds (to be tuned from physical-iPad and multi-client playtests):**
  - `KaijuHealthBase = 2400` HP (+ per-extra-city scaling wired after `cityCoreService:ResetForRound`)
  - Manual turret piloting: `1.2x` cadence overclock, `1.35x` point bonus, `30s` AFK auto-handback, `36`-stud tether
  - Modular skyscraper collapse: `0.5` base/tier survival fraction (`ModularHeroTower_Alpha`), one-time tower Bio-Energy award (no cascade farming)
  - Core economy: `180 pts` Emergency Repair (`25%` heal, `30s` cooldown, `260`-stud proximity), `+120` first-collapse evacuation catch-up grant, Aegis Shield `15%` max HP recharge every `25s` while the Aegis city stands
- **Reversible Runtime Atmosphere & Backdrop:** `AtmosphereService` (restores original `Lighting` properties in `Stop()`) and client-side `HorizonController` (zero server memory/replication, unaffected by `StreamingEnabled`, gates `BloomEffect` behind `ReducedEffects`) are runtime-only visual layers that do not edit `src/world/KaijuFeelLab.rbxmx` or `src/world/Terrain.rbxmx`. They remain subordinate to human-authored Studio map composition per `AGENTS.md`.
- **Cross-Model Review Decision (Opus 5.5):** Fixed all 9 must-fix security/runtime items (`CityCoreService` evacuation gating/cooldown/single ForceField, shared `MathValidation` NaN/Inf rejection across remotes, `TurretService` pilot lifecycle/tether/AFK/round-end release, server-enforced single control mode across Tank/Recon/Heli/Turret/Rifle, `ProximityPromptService` suppression while seated/piloting to eliminate `E` conflicts, `TransportService` `DamageHitbox` collision group + round-generation respawn + safe exit clearance + parachute brake + seat-hijack guard, `ModularDestructionService` `ModularChunk` collision group + cascade generation/idempotency + non-farming Bio-Energy, Kaiju HP city-count scaling, and shared `RateLimiter`). Remaining `M7`/`M8` goals (Orthographic Evacuation Map, `.glb` Studio import, multi-city organic terrain, Audio API SFX, Kaiju roster, two-client & physical-iPad tests) remain gated on `feat/m7-multi-city-and-evacuation` until human sign-off before merging into `main`.

## 2026-12-23 — Generate the island from a seeded plan and let each client draw it

- **Decision:** the playable map is now built in code. `WorldPlan` (shared, pure data, seeded) lays out four cities, eight villages, roads and terrain. The server builds only what gameplay needs: terrain, collision boxes, health, spawns, guns and factories. Each client draws buildings, streets, trees and traffic itself, at a level of detail that falls with distance.
- **Why:** the stakeholder asked for massive, dense, organic cities that run on iPads. Replicating about 700 detailed buildings would cost memory and bandwidth on every client. Clients already share the plan, so only collapses need sending.
- **Supersedes:** hand-composed `Workspace.KaijuFeelLab` as the playable map. The capture workflow in `docs/MAP_AUTHORING.md` still works, but a human map owner would now shape the plan or place landmarks on top of it.
- **Unproven:** frame rate and memory on a physical iPad. The provisional target stays 45–60 FPS with a floor of 30.

## 2026-12-23 — A lone player may defend, against a computer-run Brontide

- **Decision:** players pick a side between rounds. If nobody wants to be the kaiju, the server runs it with its own route finding, targeting and evolutions, at the same health and attack rates.
- **Why:** `AGENTS.md` requires that an empty server stays playable, and the commander half of the game had no opponent when alone.
- **Hypothesis:** solo players will replay both sides. Measure: share of solo rounds started as Commander, and rounds per session for each side.
- **Provisional balance:** left completely undefended, a core fell about 3m35s into a 7-minute round in one scripted run. No human has tested whether a competent defence wins.

## 2026-12-23 — Accept attacks up to 80 ms early

- **Decision:** the server accepts an attack that arrives up to `0.08` seconds before its cooldown ends, then counts the next cooldown from when the attack was due.
- **Why:** the two-player regression lost Smashes to ordinary timing jitter. Counting from the due time means the long-run attack rate cannot be raised by sending early. The 80 ms figure is a provisional project threshold.

## 2026-12-23 — Draw the crosshair in camera-viewport space

- **Decision:** the crosshair's `ScreenGui` uses `ScreenInsets.DeviceSafeInsets`, which shares the camera viewport's origin.
- **Why:** the earlier code added the top-bar inset to a point that did not need it, so the mark sat 58 pixels below where shots went. A probe part placed on the true aim ray now appears in the centre of the mark on a simulated Galaxy A06.

## 2026-12-23 — Add Tecton before the vertical slice has been playtested

- **Decision:** a second playable kaiju is in the game now. `AGENTS.md` places extra kaiju after the vertical-slice gate; the stakeholder agreed an order of work that includes them, so this is a deliberate exception.
- **Shape:** Tecton follows the design in `docs/GAME_DESIGN.md`. It is defined in `KaijuRoster` as a set of differences from the shared kaiju: 0.86 speed, 1.18 health, 1.25 smash damage, and a quake in place of the beam. Both kaiju share one body rig, one set of poses and all combat rules.
- **Counterplay:** the quake has a 0.62-second wind-up and does not touch anyone airborne, so commanders can jump it or fly.
- **Hypothesis:** the two feel different enough that players switch between them. Measure: share of kaiju rounds per character, and win rate for each.
- **Provisional balance:** every number above is untested by people. In one scripted run with nobody defending, the computer's Tecton destroyed the core about 2m50s into the round, against 3m35s for Brontide. Its quake cooldown was then raised from 12 to 15 seconds; the time was not measured again.

## 2026-12-23 — Decide gun placement in one shared module

- **Decision:** `TurretPlacementRules` answers "why can a gun not go here?" for both the client preview and the server. The server's answer is final.
- **Why:** the two had drifted apart. The preview showed green for spots the server refused, and neither checked for vehicles or walls.

## 2026-12-23 — Lay cities out on real street grids, and give the kaiju a home

- **Decision:** the island is now 6,144 studs across. Each city has its own street pattern (long blocks, square blocks with cut corners, uneven merged blocks) with marked lanes, crossings and avenues. The kaiju starts in a volcano in the middle, and open country separates the cities.
- **Why:** the stakeholder saw unmarked streets in odd shapes, a map that was too small, and no clear place for the kaiju to come from. Distance also gives commanders time to prepare.
- **Side effect:** the kaiju walks faster in open country, or the march would be dead time.
- **Hypothesis:** the walk builds tension and does not bore the kaiju player. Measure: time from round start to first building hit, and leaves during that time.

## 2026-12-23 — Sell units in a factory shop instead of making them for free

- **Decision:** a captured factory sells scouts, tanks, gunships and one siege tank over three tiers. One order, Defend or Strike, covers everything a commander owns. The numbers are in `UnitContract`. Cities with no commander still run their own factory.
- **Why:** the stakeholder asked for tiers, spending on upgrades, scouting and sending units at the kaiju. One order for all units keeps it playable by thumb.
- **Scouting has to matter:** commanders see the kaiju only while something of theirs can see it, and its last known place otherwise.
- **Hypothesis:** commanders buy scouts, not only tanks. Measure: units bought by kind, and share of the round with the kaiju in sight.

## 2026-12-23 — Reward aim with weak spots, not a damage multiplier

- **Decision:** each kaiju has two glowing weak spots. Only a commander's own shots do 2.5 times the damage there. Enough damage breaks the spot: it goes dark for 20 seconds and the kaiju staggers.
- **Why:** the stakeholder wanted players to have a reason to attack in person, and ruled out a universal bonus.
- **Measured in Studio:** aimed rays from nine positions, level and 35 degrees to either side, hit Brontide's back spot every time and its chest spot at least 88% of the time while it moved. Its hands cover the chest now and then. Tecton was measured later: see "Set both sides' balance with bots".

## 2026-12-23 — Redesign Brontide as a storm bull

- **Decision:** Brontide lost its glowing back spines and finned tail and became a hunched bull with a thundercloud mane, horns and a storm heart.
- **Why:** the old outline read as an existing film monster, which `AGENTS.md` rules out.

## 2026-12-23 — Make a lone player's round fair, and wait for slow devices

- **Decision:** computer-run guns do 0.65 of normal damage to a kaiju played by someone alone (replaced later the same day, see "Set both sides' balance with bots"). The countdown waits for players still loading, and the first one lasts 14 seconds. Leaving a gun or vehicle by choice gives no shield. Commanders can race for parachuted supply crates, and the light moves to sunset over the round.
- **Provisional:** 0.65 and 14 seconds are project thresholds with no player evidence.

## 2026-12-23 — Let tanks stop and shoot

- **Decision:** a tank with a clear shot in range holds and fires. It moves when it is hit, loses the shot or is blocked. Tanks in cities use junctions with a view of the kaiju; off-road spots are for open country only. Scouts keep outside the range at which the computer's kaiju fires at them.
- **Evidence:** before, tanks spent fights driving to a better corner. After, four tanks and a siege tank in Titan Fortress took Tecton from 2,832 to 1,395 health in about 40 seconds. That is one scripted fight.
- **Balance risk:** that squad was bought with a test budget of 4,000 points, not the normal 150. "Set both sides' balance with bots" covers a normal income.

## 2026-12-23 — Make the buildings and kaiju in Blender, by script

- **Decision:** buildings come from a 189-piece kit, and both kaiju are sculpted meshes. Both are generated by Python scripts in `assets/blender/` and uploaded once.
- **Why:** bodies and buildings made of Roblox parts looked like placeholders. Scripts can be reviewed and rebuilt, and contain no outside meshes or textures.
- **Trade-off:** changing a shape now means a rebuild, an upload and new asset IDs. A kaiju's head stays at full detail at any distance, because Roblox's simplified version dropped the middle of its tusks.
- **Unproven:** cost on an iPad. Each kaiju is about 34,000 triangles.

## 2026-12-23 — Make the computer's kaiju answer a group of tanks

- **Decision:** the computer's kaiju measures how much health it lost in the last 8 seconds. At 8% or more, units that hit it count double when it picks a target, it runs up to 1.55 times faster at them, and it charges more often. Both kaiju run at the same speed. It keeps breaking off from guns, but no longer from tanks. All provisional.
- **Why:** at 4,200 health the commander bot won in 130 seconds with its core at 162 of 170 and no tank lost. The kaiju walked at 31 studs a second (Tecton 27) and a tank reverses at 34, so chasing one was hopeless.
- **Evidence:** first it was given a reason to turn on tanks, but not the speed: Tecton still died in 187 seconds with the core untouched. After the final change, three complete rounds in three cities: the bot won two, one of them with its core on 13 of 170, and lost one. The kaiju destroyed 6, 12 and 7 tanks. Kaiju health stays at 4,200.
- **Limits:** three rounds, one bot, one commander. The bot never drives a tank, so how fair the run feels to somebody at the wheel is unknown.

## 2026-12-23 — Set both sides' balance with bots

- **Decision:** kaiju health 4,200 plus 800 per extra city. A lone kaiju player faces three cities, whose units and guns do 1.35 times damage. A destroyed factory can be replaced by a field depot for 200 points. All provisional.
- **Commander, evidence:** once tanks could shoot properly, a simple bot on the normal 150 points killed Tecton in about 40 seconds of contact. With 4,800 health and a kaiju that turns on its attackers, the same bot lost twice, with the kaiju on 457 and about 1,100 health. That bot never repairs its core, aims half its shots at the body, and ended one round with 593 points unspent, so a person playing with attention should do better. Health was then lowered to 4,200, which has not been replayed.
- **Kaiju, evidence:** a bot that walks at the nearest core pressing one attack beat two cities in 140 seconds and finished on 4,643 of 5,000 health. With three cities, more tanks and 1.5 times damage it took two, then died at the third with its core at half. The multiplier was then eased to 1.35. Replayed as Tecton, the bot won at 245 seconds on its last few hundred health.
- **Field depot, why:** a commander whose factory fell had hundreds of points and only guns to spend them on. The kaiju still takes the tiers, the queue and the time.
- **Limits:** one bot run for each setting. A bot does not dodge, evolve or plan. The real measure is win rate by role over human rounds. Provisional target: neither side above 60%.

## 2026-12-24 — Tell each player one thing to do at a time

- **Decision:** a card and a marker in the world show one goal, chosen from the state of the round on every update (`GuideRules`), instead of a scripted tutorial. It names the buttons of the device in use and can be switched off. A kaiju player starts facing a city that is in the round, and the core of a city that is not in it stays dark.
- **Basis:** `RESEARCH.md`, "Design visual, mobile-first onboarding" and "Deliver destruction during the first minute". Which steps, and in which order, is a hypothesis.
- **Why not a script:** a player who skips ahead, dies or loses the factory has to be told about now, not about step four.
- **Found by playing it:** the first version never moved on from a finished step. The kaiju was sent to the nearest village through a crater wall it could not climb, and then towards a city that was not in the round. Trampling a tree counted as smashing a building.
- **Measure:** at least 80% of first-time testers collapse a building (kaiju) or open the factory shop (commander) within 60 and 90 seconds, uncoached. Provisional.

## 2026-12-24 — Let solo rounds follow the player's results

- **Decision:** with one person in the round, the computer moves one step easier after a loss and one step harder after a win, and says so. Kaiju health changes by 7% a step and city damage by 9%, between -4 and +3, starting at -1. The computer's kaiju waits 12 seconds longer for each step below zero. Never used when a second person is playing.
- **A lone kaiju also** meets cities at half damage for 45 seconds, rising to full at 150, and gets back 0.6% of its health a second after 6 seconds without being hurt.
- **Why:** standing still in a city as a new kaiju cost 90% of its health in 44 seconds, with nothing to do about it. A player who is still reading the screen should not lose the round to it.
- **Evidence:** one bot, one round for each row in `PLAYTESTS.md`. The kaiju bot lost at 224 seconds before the last two changes and won at 249 after them.
- **Measure:** a first-time solo player wins one of their first three rounds. Provisional.

## 2026-12-24 — Give units a sense of self-preservation

- **Decision:** a tank that is being chased or is nearly destroyed goes back to the factory along a route away from the kaiju, is repaired and returns. Tanks without a target stand between the kaiju and the core. Gunships circle outside its reach.
- **Why:** units died where they stood, gunships flew within 10 studs of the kaiju, and the player lost points without having done anything wrong.
- **Rule change:** a gun belongs to its city, so only that city's commander can capture it. If a commander leaves, the computer takes over the guns and the factory.
- **Measure:** how often a player says a unit did something stupid, and how many units outlive their first fight.

## 2026-12-24 — One plain word for each thing

- **Decision:** everything a player reads uses short, everyday English and one word for each idea: core, factory, gun, unit, points, energy, evolve, glowing spots. "Bio-Energy", "weak spot", "field depot" and "turret" stay in the code and these documents only.
- **Why:** the main audience is about 9 to 15 and on an iPad, and several things had two or three names on screen. That plainer wording helps is a hypothesis.
- **How:** a language model drafted it and every line was checked against what the code does. Lines that promised something the game does not do, or could be read the wrong way, were changed.
- **Measure:** first-time testers can say, after one round, what the core, the factory and the glowing spots are for.

## 2026-12-24 — Act on the first console playtest

- **Evidence:** one adult, the project owner, on a PlayStation, playing published version 25 (`528feda`). First human and first console session. Findings are in `PLAYTESTS.md`. Sample size 1, so these fix what was reported; they do not prove a design.
- **Decision:** missiles that fly, a beam that goes to the crosshair, packs for the kaiju, purchases at the factory instead of anywhere, a vehicle station, a jetpack, weapons, a 15 to 30 second respawn, guns that can be destroyed, and controls drawn only for the device in use.
- **Why a console and a station:** the owner bought units without understanding where they came from, and never found out how to get into a tank. A place with a sign and one button answers both, and makes the player choose between shopping and fighting.
- **Why packs:** the owner asked for something for commanders to do. Small enemies also feed the kaiju's energy, so both sides have a reason to care. Hypothesis. Measure: share of commander deaths and shots that involve a pack, and whether testers mention them unprompted.
- **Limits:** only bots and one developer in Studio have played the new version. Balance with packs, weapons and two or more commanders is unknown.

## 2026-12-24 — Keep one camera on every device

- **Decision:** the commander is seen over the shoulder on mouse, controller and touch, with careful aim on L2, LT or right mouse. On touch there is no separate aim button, because the right thumb is already on the view and on FIRE. In vehicles the camera follows the player's body, never the seat.
- **Basis:** Roblox switches the camera to a `VehicleSeat` when somebody sits in one, and its vehicle camera turns to follow it. Our tanks steer towards where the view points, so the two pulled against each other. That fits the report that driving on PlayStation was "a bit iffy", but the owner has not tried the fix.
- **Measure:** a first-time controller player drives a tank from the station to a gun without hitting a building more than twice. Provisional.

## 2026-12-24 — Act on the second family playtest

- **Evidence:** version 27 (`37cbb0b`), reported by the owner after playing with family. Small, uncoached and not counted. These fix what was reported; they do not prove a balance.
- **Aircraft die to two direct hits.** The owner asked for exactly that. It is a rule about hits, not a health number, so upgrades to either side do not change it. Measure: share of gunships shot down before they land again. Provisional target: between a third and two thirds.
- **The driver's device moves the vehicle.** The server used to move it and the player saw late, uneven steps. The server still owns health, damage and shots, and refuses a step that is too long or leaves the map.
- **Three guns, not six.** Hypothesis: with fewer free guns, commanders build. Measure: guns built per commander per round.
- **An alarm before a bigger map.** 37 seconds of warning in one scripted round. Measure: whether testers still say they had no time.
- **Upgrades change the body, the attack and the pack together,** because the owner upgraded and saw nothing. Measure: whether testers can say what an upgrade did without being asked.

## 2026-12-24 — Performance reference for the living island

- **Measured** with `SceneAnalysisService` in Studio, Central City, middle of a round, worst of 18 views from street, kaiju and gunship height: 585 draw calls and 473,000 triangles without shadows. All client scripts together hold 6 MB.
- **Basis:** Roblox gives about 600 draw calls and 800,000 triangles as the range where most devices hold 60 FPS, and advises excluding shadows. The city already reuses meshes, streams, and keeps cosmetic parts on the client, as its [guide](https://create.roblox.com/docs/performance-optimization/improve) recommends.
- **Unproven:** frame rate and memory on a real iPad, phone or console. Studio on a laptop cannot show either.

## 2026-12-24 — A lobby to stay in, and asking instead of assigning

- **Basis:** the owner asked for a lobby where people can chill, with places to watch from, and for steps that pick the map, the side and the kaiju. The rest is a hypothesis.
- **Nobody is made to play.** The game used to put everybody present into the next round. Now a round starts only when somebody is in line.
- **The kaiju is drawn only from those who asked,** and whoever has waited longest goes first. If nobody asked, the computer plays it. Measure: how often a player who asks gets the part, and how many rounds the computer plays it with two or more people present.
- **Kaiju belong to maps.** A vote for a map also decides which kaiju can be picked, so a player whose map loses the vote may play a different kaiju. The card says so. Measure: whether testers are surprised.
- **Three steps, not one page.** Measure: seconds from stepping on the pad to being in line, and how many step off again first. Provisional target: under 15 seconds the first time.

## 2026-12-24 — An airstrike that needs a steady hand

- **Basis:** the owner asked for a laser pointer that calls bombers for as long as the commander keeps it on the kaiju. The numbers are provisional.
- **Everybody can answer it.** The commander has to stand and point for about seven seconds, so they can be found. The kaiju is warned, and can break the line of sight, attack whoever is pointing, or turn as the bombs drop.
- **Bombs do not hurt buildings or commanders,** so calling one near your own city is never a mistake.
- **Measures:** strikes called against strikes spoiled, bombs that hit per strike, and whether kaiju players say it was fair. Provisional target: between a third and two thirds of strikes land.

## 2026-12-24 — One bar, one place for labels

- **Basis:** the owner saw progress bars that were sometimes there and sometimes not. Before this, eight controllers each drew their own.
- **What shows a bar:** yourself, always. Your own units, always. Anything else for five seconds after it is hurt, so a full map is not a map full of bars.
- **Labels compete for space,** and the kaiju wins, then the current goal. The rest wait. Provisional limits: six at once, four on a phone.
- **Check signs in the Studio window itself.** Studio's own screenshot tool leaves out signs that are always on top. That is how leftover building signs went unnoticed until now.
- **Measure:** whether testers can say how hurt they are, and what they should do next, without being told where to look.

## 2026-12-24 — The underwater area is a map, not a bay

- **Basis:** the owner asked for an underwater biome, "maybe an underwater base", and for each map to have its own kaiju. This goes past the one-district slice on the owner's instruction.
- **A map of its own** instead of water beside the island. A kaiju that walks in and out of the sea would have needed two sets of moves, and commanders two sets of vehicles, in one round.
- **Same rules, different look.** Cities, cores, guns, factories and round length match Storm Island, so one balance covers both and nobody has to learn a second game. Hypothesis. Measure: win share of the kaiju on each map; investigate a gap over 15 points once there are 20 rounds on each.
- **Commanders walk on the sea floor as on land.** Swimming would have changed aiming, the jetpack and every path. Measure: whether testers find it odd without being asked.
- **The whirlpool pulls at most 26 studs a second, and a commander walks at 16.** A jetpack or a wall gets them out. Provisional. Measure: share of whirlpools that catch somebody who saw them start.
- **Both maps stand in every server.** Switching is then instant between rounds. The cost is memory on the server and about ten more seconds of building, now done in the background. Not measured on a live server.

## 2026-12-25 — A shield while everybody gets ready

- **Basis:** the owner reported that a kaiju which goes straight for a city leaves no time to react. The larger map helped, but a scripted commander who captured the factory, bought three tanks and shot back still lost at 2:44, 24 seconds after the kaiju reached the core. With one commander the first core is also the last.
- **PREPARE now means something.** The top bar has said PREPARE for the first 75 seconds since the first playtest, and nothing enforced it. Every core is shielded until then, for both sides and on both maps, so there is one rule to learn.
- **The fewer the cores, the tougher each is** (40%, 60%, 80% and 100% of each blow for one to four). More cores still take longer to break altogether.
- **Checked with one script, not people:** a commander who follows the goal card (factory, three tanks, three guns, two repairs) against the computer's Brontide on the first solo step lost at 5:21, with Brontide at 45% health and about 800 points never spent. The script that lost at 2:44 took no guns and made no repairs, so the two rounds are not a like-for-like comparison.
- **Hypotheses.** Rounds with one commander last over four minutes, and kaiju players use the shielded time to smash and evolve. Measures: round length by number of commanders, how many blows land on shields per round, and whether anybody calls the wait boring. If kaiju players mostly stand at the shield, shorten it.

## 2026-12-25 — The computer's kaiju answers somebody shooting from far away

- **Basis:** a review of our own rules. The rifle reaches 760 studs and the kaiju only looked for commanders within 95, so standing still and shooting was the best way to win and the dullest.
- **It warns first.** The kaiju turns and roars, the commander sees "IT SEES YOU! MOVE!" with a ring round their feet, and the attack comes about two seconds later for a lone commander. Afterwards it leaves them alone for about half a minute.
- **Moving beats it.** Its aim follows at 12 studs a second and a commander walks at 16. In Studio a scripted commander who walked sideways after the warning took no damage from Brontide or Maelgrim. One who stood still was knocked down each time.
- **Known limit:** the rifle can still outrange it beyond 370 studs. The pack is meant to cover that.
- **Measures:** share of call-outs that hit, and whether testers can say why they were hit. Provisional target: at most one in three hits somebody who has seen the warning before.

## 2026-12-25 — Choosing a city, leaving, and stopping

- **Basis:** the owner asked for commanders to pick their city. Leaving and stopping came from a review of what happens when somebody walks away.
- **A wish, not a claim.** Two people can want the same city. One is drawn, the other gets a city of their own, and both are told.
- **Stopping:** a warning after 60 seconds without any input and back to the lobby after 85. Provisional. Measure: how many warned players carry on. If more than half do, the time is too short.

## 2026-12-25 — Ten more languages, written by machine

- **Basis:** the owner asked for the common languages. Roblox translates a game's own labels from a table, and falls back to its free automatic translation for anything missing.
- **Our own table instead of automatic translation alone.** Automatic translation does not know that a core is a building's heart and not a fruit's, or that CHARGE is an attack. The table is also in the repository, where it can be corrected.
- **Letters shrink to fit, layouts stay.** One rule for every label beats ten sets of hand-tuned sizes. The floor is 55% of the English size. Provisional.
- **Nobody who speaks these languages has read them.** Measure: corrections sent by players, and whether the share of new players who finish a first round is lower in any of the ten languages than in English once there are 50 first rounds in each.

## 2026-12-25 — What was changed after the full review, and what was not

- **Basis:** a review of everything since version 29 by a second model, 21 findings about the code and 208 about the translations. Each was checked against the code before anything was changed.
- **Leaving is free, coming back is not a reward.** A commander may leave and return to the same battle. They keep their points, their weapons and any wait. The alternative, not letting them back in, would punish somebody whose tablet was taken away for a minute.
- **A city that is walked away from keeps the guns it has.** Only cities that never had a commander, or lost theirs with their connection, get better guns for free.
- **Repairs scale with how much a core feels, down to a half.** Below that a repair in a game of two would not be worth its price. Provisional. Measure: how often a lone commander's core falls, by city.
- **Not changed: somebody alone in line may read for as long as they like.** The review wanted a limit there as well. Nobody is waiting for them, and it would start a round while a new player is reading how to play.
- **Weak spots forgive lateness, not bad aim.** Whoever shoots sees the kaiju about a fifth of a second late, and at its walking speed of 31 studs a second that is 6 studs, the whole margin of a 12-stud spot. A shot now counts up to that far beside it, and never more than 8 studs. Provisional: the 0.2 seconds is an estimate for a home connection, not measured on players' own. Measure: the share of aimed hits on the kaiju that count as weak spots, walking against standing.

## 2026-12-25 — The kaiju sends commanders flying

- **Basis:** the owner asked for it: players enjoy seeing their avatar thrown a long way by something enormous, as in other Roblox games, as long as it is not done for everything. That it makes being knocked out more fun is a hypothesis.
- **Only the kaiju's own blows do it.** Its pack, stray fire and small enemies knock a commander apart on the spot, as before. If everything threw people it would stop being funny.
- **Not the accident the first combat decision ruled out.** On 2026-08-01 full-rig collision was left off because giant limbs fling players by chance. That still holds. These throws are chosen by the server from a table (`LaunchRules`), never faster than 200 studs a second, and nothing the kaiju's limbs touch adds to them.
- **Who moves the body:** a knocked-out body belongs to the server, which throws it. A living one is moved by its owner's device, which is told how. A changed client could refuse and stay where the kaiju is, which gains it nothing.
- **It aims for open space:** up to 45 degrees either side of straight away from the blow, if that is a longer flight. Without it, two of three knock-outs from Azure Harbour's helipad ended in the same alley.
- **The body is cleared away** about a second after it comes to rest. Nobody lies in the street for the 15 to 30 seconds until they return.
- **The speeds are provisional.** Measures: whether testers laugh or complain; how often somebody gets in the kaiju's way on purpose to be thrown (some is fine; if it is common, the wait is too short); and whether survivors of a hit say they lost control for too long (0.8 to 1.7 seconds).

## 2026-12-25 — Repairs, a run, and cars to throw

- **Basis:** the third family playtest on PlayStation, and the owner's request for cars the kaiju can throw and that deform.
- **Repair instead of only replace.** A repair costs 40% of what went into the gun, for the share of its health that is gone. A wreck costs 60% of a new gun and starts from tier 1, so letting one fall is still a loss. Neither works within 4 seconds of a hit, nor, for a wreck, with the kaiju within 170 studs. Measure: how many wrecks are rebuilt per round, and whether the kaiju's side feels its work is undone.
- **Running is 28 studs a second, walking 16, the kaiju 31.** Running gets a commander across a street, not away from a kaiju. They cannot shoot while they run. Measure: how often commanders are caught in the open.
- **Crewed gunships fire a pair of missiles every 8 seconds, 26 damage each,** less than a pilot's, so flying one is still worth more.
- **25 seconds to choose an evolution,** then the first card is taken.
- **The server never sees the cars.** They are drawn on each player's own device, so the server checks what it can: a street there, the kaiju near enough, five seconds since the last one. The kind of car changes only how it looks, so lying about it gains nothing. The damage is worked out by the server.
- **The computer holds a car up for 0.8 seconds first,** and throws at most one in 15 seconds. In Studio a commander had about 1.4 seconds between seeing it lifted and the hit. Measure: whether testers say they saw it coming.
- **Crumpling uses bones in ready-made meshes.** Roblox can also change a mesh while the game runs (`EditableMesh`), which would bend cars more finely. In a published game that needs a setting only the owner can turn on, and it costs memory for each car. Bones need neither.
- **Every number here is provisional.** They are in `CarryRules`, `CrumpleRules`, `SprintRules` and `EconomyContract`.

## 2026-12-25 — A new kaiju at every evolution, attacks that reach the sky, and yellow weak spots

- **Basis:** the owner asked for all three after version 31. Earlier family playtests had said the upgrades could not be seen.
- **The form follows how often it has evolved, not which card was taken.** Four forms for each kaiju can each be made plainly different. A form per card would be dozens of small differences nobody could name from across a street. The card still adds its own piece.
- **Colour carries it.** At 300 studs shapes blur and colour does not. No two forms of one kaiju share a colour, and none is near the yellow of the weak spots. Measure: whether a commander can say how evolved a kaiju is without being told.
- **It grows to 1.06, 1.12 and 1.2 times its size.** Enough to notice, and it still fits the streets. It is easier to hit as well, which is a fair price.
- **Area attacks reach aircraft up to a height** (`Config.Combat`, `AirReach`): 56 studs for a smash, 125 for thunder, 110 for a quake, 150 for a whirlpool. Players' gunships cannot go higher than 115, so hovering straight overhead is no longer safe. Each does at least a set share of the aircraft's health, from a fifth to a half, and one attack never hits the same aircraft twice.
- **An aircraft loses a share of its own health, and only that.** The first version added the attack's own damage on top, and a gunship could go down to one blow. After the review a gunship lost 34 of 100 to a smash or thunder and 50 to a quake, charge or whirlpool in Studio. Skybreaker Pulse makes that half as much again. Two or three hits bring one down, the same as two beams, which is what the owner asked for in the second playtest. Measure: how long a flown gunship lasts. Under 30 seconds on average would be too short.
- **What the kaiju hits grows with it.** Its hit boxes were measured from a body that evolving had lifted, so the last form's smash passed over commanders on foot. They now scale with the form and reach the street; `tests/lune/kaiju_form.luau` guards it.
- **The weak-spot mark is for commanders only** and shows through whatever has grown on the kaiju. Through buildings it is faint, so it does not give away more than the red marker already does. Measure: the share of commanders who hit a weak spot in their first battle.

## 2026-12-26 — A power station holds each city's shield up

- **Basis:** the owner asked for a longer game loop, with the shield up until a connected power station has been destroyed. Before this a kaiju could walk straight to the core, and the rest of the city had no part in it.
- **Two things to find and break, in order.** The station stands well away from the core, across the city. The kaiju has to enter, find it, break it, and cross to the core, and the commander can meet it at either place. That this makes a siege more fun and not only longer is a hypothesis.
- **Once it is down, it stays down.** A station that could be rebuilt would give the kaiju the same job twice. Its commander can repair it while it stands, at the price and wait of a core repair.
- **It pays.** 40 energy and 8% of the kaiju's health, so breaking it feels like progress and not like a toll.
- **Shown four ways:** a stream of light from the station to the core's dome, a mark on the map and in the world, the goal card, and a message with a burst of lightning when it goes.
- **30 more seconds for each city in play,** so the kaiju is not worse off for the extra job. In Studio breaking a station took about ten seconds of smashing, plus the walk between.
- **Every number is provisional.** Measures: rounds the kaiju wins, by number of commanders, before and after; how long after entering a city a kaiju first hits its station (over 30 seconds means they are not finding it); and blows spent on a shielded core.

## 2026-12-26 — The sea fills a broken dome

- **Basis:** the owner asked for water to flood in when a dome breaks. The first version was a wave rolling down the streets. The owner pointed out that it made no sense: the city is under water, so the whole dome has to fill. They asked for little effect beyond cars being thrown about, and little or no damage. The wave is gone.
- **It fills to the top in 7 seconds and stays full.** The first rush crosses the city in 2.8 seconds and is strongest by the hole.
- **It is a spectacle and not an attack.** A commander loses 1 health of 100, never the last of it, and vehicles lose none. If it did damage, breaking glass in a second place would become the best move for the kaiju.
- **One flood for each city in a round.** Walking out and in again does nothing more.
- **The server says when and where, and moves people and vehicles.** Cars and water are drawn by each device from the same rules (`FloodRules`).
- **Provisional.** Measures: whether testers laugh; whether any driver says they lost control for too long (about a second); and whether anybody loses sight of the kaiju in the froth.

## 2026-12-26 — Wild places, grown young, and longer rounds

- **Basis:** the owner wants a reason not to go straight for a core, more kinds of country, and better young for the kaiju in two tiers. They suggested a reef that strengthens it because it is home, and one more pack of young on land. That this makes a round better, and not only busier, is a hypothesis.
- **One rule for both maps: cities are for smashing, wild places are home.** A player should be able to say it back after one round. So nothing there can be broken, and the rings, colours and rewards are the same everywhere.
- **One place at a time, and everybody knows.** A string of separate random events was considered. Each would need explaining and most would be missed. One event that comes round about every two minutes becomes something to plan for.
- **Not compulsory.** The road straight to a core still works. The first place wakes 35 seconds in, while the kaiju is still on its way to a city.
- **It pays commanders 500 points,** which the owner asked for because getting there is hard. A cannon with both upgrades costs 490. The rest of the team gets 200, so sending one person is worth it for all.
- **They can be stopped by being near.** The kaiju need not hit anybody: within 110 studs of the ring their progress stands still. Left alone, it runs back at half the speed.
- **A second tier comes with evolving, not with points.** One currency fewer to explain, and an evolution now changes the pack as well as the kaiju.
- **Rounds of up to 15 minutes,** as the owner asked. A power station, a core and a trip to a wild place for each of four cities did not fit in ten. This goes past the five to eight minutes that H3 in RESEARCH.md was written for, so H3 has to be asked again. Commanders earn about 105 points a minute from an intact city, so a full round pays about 500 more than before.
- **Every number is provisional** (`WildRules`, `BroodContract.Trick`, `Config.Round`). Measures:
  - the share of wakings that a side takes, and which side. Under a third taken means the reward or the marker is not enough; over two thirds to one side means it is not fair;
  - rounds won by each side, by number of commanders, against the builds before;
  - how long rounds really last, how many run out of time, and whether anybody leaves between the eighth minute and the end;
  - whether testers can say what a wild place does without being told.
- **After a review by a second reader the same day,** the following was changed before anybody played it:
  - A stunned gun or vehicle has 2.5 seconds to itself before it can be stunned again. Two pairs of grown young on one tank could hold it still 99% of the time (simulated).
  - A place never wakes nearest the kaiju, and the first wakes at 35 seconds and not 12. Commanders have a factory to take and further to go.
  - The free pack is one step more grown than the kaiju's own, not always fully grown. A fully grown Tecton pack in the first minute would beat a beginner's gun (calculated).
  - A round has 12 minutes with one city, and one more for each other. A single station does not need 13½.
  - Not changed: whether the server checks that a commander walked to the ring. Commanders' own devices move them, as everywhere else in the game.

## 2026-12-26 — No countdown on the shields, and two guns at each power station

- **Basis:** the owner saw a countdown on a shield that is supposed to come from the power station, and asked for the station to be defended a little, by perhaps two tier-1 guns. Two rules for one shield was one too many. This replaces the 75 seconds of shield from the start of a round.
- **Nothing is on a clock.** A station can be hit from the first second. What gives a city its time to get ready is the walk and the guns. In one round against the computer on Storm Island, its kaiju raided a town first, reached the city after about 100 seconds and broke the station about 40 seconds later (n = 1, no human players).
- **PREPARE turns into FIGHT with the first blow on a station or core,** or after 75 seconds. It only sets the music and how often supply crates fall. The kaiju always sees FIGHT.
- **A rocket launcher and a machine gun, not two machine guns.** With two machine guns, Tecton's rocks broke one from 300 studs before it had fired. A machine gun reaches 260 studs, a rocket launcher 420.
- **They belong to the city from the start.** Nobody claims them, they pay nothing for being claimed and do not count towards the three guns a commander is told to take. They can be used, repaired, rebuilt and upgraded like any other, and stay at tier 1 in cities the computer runs.
- **Provisional.** Measures: how long after the start the first station is hit and falls, with human kaiju; and whether a commander ever says there was no time to do anything. Under 45 seconds to the first blow in a good share of rounds would mean the station needs more than two guns.

## 2026-12-26 — The kaiju gets a jump that works

- **Basis:** a family playtest on version 32: "You can't jump on tablet for some reason on the kaiju." Version 31 had taken away a touch button that did nothing. Players still expect a jump, so taking the button away was the wrong answer. This replaces that decision.
- **About 38 studs, 1.2 seconds in the air.** It is meant to feel heavy and to get over rubble, trees and low houses, not onto towers. It is no faster than walking.
- **Landing does no damage.** Smash and quake are the attacks; a third for nothing would make jumping up and down the best way to play. This is a design belief, not a finding.
- **Attacks that need both feet on the ground wait for the landing** and then go off by themselves, so a press is never lost.
- **Provisional.** Measures: whether players ask for damage on landing, how often a kaiju ends up somewhere it cannot walk out of (none in 33 scripted jumps), and whether anybody presses JUMP when they mean SMASH.

## 2026-12-26 — A kaiju has to grow in the towns first

- **Basis:** the owner played one round against their son, one against one, and the kaiju was at the city in "little to no time". They also found that standing at a core and hitting it evolved the kaiju to the top. They asked for a first stage in which the kaiju "literally can't" go for a city, and for a rest between evolutions. One round, two players, version 32.
- **Everything in a city is closed until the first evolution,** not only the core. A kaiju that could wreck streets but not the core would still stand in the city from the first minute. Guns and vehicles there can be hurt, so it can defend itself.
- **Each evolution takes 140, 240, then 380, from zero.** Before, one running total had to reach 140, 380 and 760, and what was left over counted at once towards the next.
- **Only eating counts.** Cores give pack energy but nothing towards evolving. A station pays 40 when it breaks, once, and nothing for being hit. Guns and vehicles count from the second evolution on, so that nobody grows up by camping at a city's guns.
- **60 seconds of rest,** shown on the meter, in which nothing is saved up. The card for the next form cannot come straight after the last.
- **Town buildings give twice the energy,** so one good town is about enough. The first evolution should take one to two minutes. That is a design guess.
- **Provisional.** Measures: seconds from the start to the first evolution and to the first blow on a station (the opening is too short under 90, too long over 180); how often a kaiju walks into a city before it can hurt it; whether anybody says they did not know why the city would not break; and rounds won by each side against version 32.

## 2026-12-26 — Bombs throw the kaiju, and vehicles have weight

- **Basis:** the owner asked for all of it: bombs that "yeet" the kaiju, vehicles that do not stop on a dime and feel the wind, tanks that can be aimed and matter, and a top missile launcher that fires upwards. That it is more fun is a hypothesis.
- **A strike throws once, then not for 8 seconds.** Nine bombs land together, and a kaiju that is never on its feet is not playing. The throw goes the way the bombers fly, so a commander can choose the direction: away from the station, or into the sea.
- **Weight is small enough to stay easy to steer.** A gunship reaches its speed in about a second and glides for about two. The wind moves a hovering one a few studs, and always back again, so letting go never loses the aircraft.
- **Tanks had a fault, not only bad numbers.** The server flew shells straight and players saw them fall. Both now fly the same arc. Damage went up by a third for a tank and a quarter for a siege tank on top.
- **The upright launcher does the same damage a second as before.** Twice the missiles at half the pace. What it gains is roofs no longer in the way of the flight. It still has to see the kaiju to fire.
- **Provisional.** Measures: how often a strike hits and whether kaiju players find the throw funny or annoying; whether anybody says a vehicle slides too much, on touch above all; the share of tank shots that hit; and what share of all damage tanks and tier-3 launchers do. Over half from either would be too much.

## 2026-12-26 — A broken weak spot floors the kaiju

- **Basis:** the owner asked for it: when commanders hit the weak points, the kaiju should "stumble or fall over for a little bit". That it makes aiming worth the trouble is a hypothesis.
- **2.7 seconds on the ground, then not again for 12.** A spot takes a third of a minute to light up again, but there are two of them and up to four commanders. Without the rest a good team could keep a player on the floor. In between, a broken spot still makes it stagger.
- **Backwards from the chest, forwards from the back,** so everybody sees which spot did it.
- **Not in the air.** A kaiju that is jumping or has been thrown only staggers when it is down again.
- **Provisional.** Measures: falls per round, damage dealt during a fall as a share of all damage, and whether kaiju players say they were stuck. More than four falls a minute, or a quarter of all damage, is too much.

## 2026-12-26 — A gun upgrade is a new weapon

- **Basis:** the owner said that all a tier did was add armour, and that the minigun and the cannon looked and felt the same. They asked for a missile silo, a long-range automatic cannon and a multi-barrelled minigun at the top.
- **Each kind has one job at every tier.** Miniguns do the most damage but only close up; cannons reach furthest; machine guns sit between and end as flak against packs; launchers chase. `tests/lune/turret_tiers.luau` holds them to it.
- **Rates are now true.** Shots used to be rounded up to the server's 0.2 s tick, so a 20% faster gun was often no faster. The lateness is carried over now.
- **The four Creator Store guns are retired.** The new ones are original models.
- **Provisional.** Measures: which guns people build and upgrade, share of damage by kind, and whether a kaiju player can say what each gun does. One kind doing over 40% of all gun damage would be too much.

## 2026-12-26 — Buggies slide, jump and ram; the view follows

- **Basis:** the owner asked for vehicle control to be improved in general. That these changes do it is a hypothesis; only scripted drives have been done so far.
- **The view follows on every device.** Before, with a stick it never turned by itself, because a turning view can fight somebody who steers by it. It now drifts gently, stops for 1.1 seconds when the player looks about, and never moves in anything with a gun.
- **Ramming cars is only for show.** Cars are drawn by each device and do no damage to anybody.
- **Provisional.** Measures: whether anybody says the view fights them, how often a buggy stands still against a wall, and which of the stick and the triggers PlayStation players use.

## 2026-12-26 — Wider streets, and where the frame time went

Avenue half-width 22 to 26 studs, streets 14 to 18.5, town streets 12 to 14. Block pitch, city radius, dome radius and lanes follow from the same constants, so nothing overlaps (`tests/lune/world_plan.luau`).

Basis: direct stakeholder feedback that streets feel narrow, above all downtown. The new widths are provisional.

For speed, one fight in Central City was profiled in Studio on an M5 MacBook at 1080p, quality 10. Drawing the buildings that stand in front of the camera as see-through took about 40% of graphics time: with them hidden the same view went from 39 to 50 frames a second. They now keep only their core parts. Client scripts took about 5 ms a frame; the gun, vehicle, missile and shield controllers now skip frames for what is far away, which cut gun effects from 34 to 13 ms per second and vehicles from 40 to 26.

Not measured: a real PS5 or iPad. Sample size: one machine, one place in one city. Review when the family plays version 34 on both.

## 2026-12-26 — Total Destruction, a second game mode

- **Basis:** the owner asked for a mode where cores are ordinary buildings and the kaiju has to destroy the whole city, picked in the vote. That players want it is a hypothesis.
- **Most of a city, not every last hut.** A city falls at 60% to 80% flat, less for a big one, and the rest comes down with it. Looking for the last shed in a 262-building city is not fun, and the ending is the best sight in the game. The screens say "flatten the city" and show how much is left.
- **Falling buildings hurt their neighbours** and each city adds a minute to the clock, because one kaiju and a big city need it. `tests/lune/city_ruin.luau` flattens all eight cities on paper: a kaiju that never misses and is never stopped needs one to two minutes for each.
- **The commander's repair covers the city,** as there is no one thing to stand beside.
- **The first evolution is still needed.** Without it the kaiju could walk straight in again, the fault the owner found in version 32.
- **Tested so far:** one scripted round as kaiju and one as commander in Studio on Storm Island. No people have played it.
- **Provisional.** Measures: which game wins the vote, the share of rounds each side wins, minutes for each city, and how often the clock decides. If the clock ends more than a third of rounds, lower the share before adding time.

## 2026-12-26 — What an outside look at version 34 changed

A separate agent read the code and judged the game as a critic would. It could not play it: this is expert opinion, not a playtest, and sample size is zero people. It found no crash, exploit or state left between rounds. Its verdict: the kaiju is the best toy, a commander's first two minutes are the weakest part, and the losing side has too little to hope for or look at.

Changed because of it:

- **The last city is seen falling.** After a kaiju win in Total Destruction the camera circles that city for 13 seconds before the results.
- **What falls by itself feeds nobody.** Before, a collapsing city could pay for a whole evolution.
- **Small cities are tougher in Total Destruction,** down to 55% damage for the smallest. On paper the island's cities now take 94 to 142 seconds and The Deep's 52 to 77.
- **Upgrades are priced by gun,** cheapest for the machine gun. At one price for all, a second machine gun was always the better buy.
- **300 points for every commander whose city falls,** not 120 for the first. The limit of eight guns counts for each city.
- **A commander is sent to hunt the young kaiju,** and told that hits pay double, when it is down, and where to build next.

**Corrected after version 34:** the owner pointed out that the first two minutes are there to build up the city. The card had sent anybody in a tank to hunt before they held a gun, and a young kaiju could walk in and break guns at full strength. The hunt now waits for three guns, and guns take 30% until the first evolution (a machine gun falls to ten smashes, not three). Provisional; measures: guns lost before the first evolution, and guns held when it comes. If more than one in five commanders loses a gun before then, go lower.

Not changed: a lost reload when 60 missiles are in the air already (hardly reachable), and a buggy being pulled back after a steep crest (not seen). For later: "same again" voting, clearer vote pictures, getting up faster by tapping, and the kaiju's camera between tall buildings, which needs players' opinions first.

**Provisional.** Measures: minutes until a commander's first hit on the kaiju, upgrades bought against second guns bought, the share of commanders who play on after losing a city, and how often a young kaiju dies before evolving. If more than one in five does, lower the double pay first.

## 2026-12-26 — The moon is tried as a patch before it is made

The owner asked for a moon map with low gravity, domes, a curve and a new kaiju, and agreed to try the leap, the rover and the cable first. It is a small third map with a borrowed kaiju body, on its own branch, behind a switch that a test keeps off.

Basis: a design belief that travelling by leaps is fun, not evidence. Nobody has played it. The measures and what would stop it are in [MOON.md](MOON.md).

Choices: a third of normal gravity, not the real sixth; cities keep normal gravity, so building and aiming there feel as they do elsewhere; the gunship's slowing hit becomes the cable, so the kaiju's new strength has an answer from the first shop visit; a rover's true height is shared with everybody on the moon, where on other maps the server puts a buggy on the ground.

**Provisional.** Next step only after the boys have played it.

## 2026-12-26 — Units and guns have to see the kaiju for themselves

- **Basis:** the owner found the kaiju is swamped as soon as it enters a city, and asked for units to meet it naturally so that it can sneak in. That this makes the game better is a hypothesis (H23 in [RESEARCH.md](RESEARCH.md)). Sample size: zero people. The rules are tested (`tests/lune/perception.luau`); what was seen in Studio is in [PLAYTESTS.md](PLAYTESTS.md).
- **Hypothesis: a kaiju walking in openly should face a defence that builds up over seconds, not all at once.** Units notice faster when it is near, in front of them, running or smashing. Measure: units on it 5 and 20 seconds after it enters.
- **Hypothesis: breaking off should work.** A unit that loses it searches for 18 seconds, then goes back to its patrol. Radio only makes others curious about a place; it never gives them sight. Measure: how often a player gets from SPOTTED back to HIDDEN inside a city.
- **Hypothesis: a core still gets a proper defence.** A hit on a core or power station alerts that whole city. Measure: seconds from the first hit on a core to its fall, against version 34.
- **Hypothesis: other cities helping less makes a fight easier to read.** At most two units come, after 22 seconds of fighting. Measure: share of cities lost with nobody else near.
- **Hypothesis: a short delay before a gun fires feels fair to both sides.** 0.5 seconds near, 2.4 at the edge of its range, none if it has just fired or been hit. Damage and range are unchanged. Measure: gun damage per round against version 34, and whether commanders call guns slow.
- **Hypothesis: players can read the marks.** Measure: whether a tester can say, unprompted, what the question mark means after one round.
- **Provisional.** All numbers are in `Config.Perception`. If the kaiju wins more than two thirds of rounds, shorten the noticing time before touching damage; if it is still swamped, lengthen it and shorten the radio's reach.

## 2026-12-26 — A chain for the kaiju, and one small goal at a time

- **Basis:** a playtester said "there isn't that much to do for the kaiju". That is one player's opinion (n = 1). That a chain and small goals answer it is a hypothesis (H24 and H25 in [RESEARCH.md](RESEARCH.md)); nobody has played either yet.
- **The chain counts what breaks, not what is hit.** Buildings, pieces of towers, guns, vehicles, robots and crates each add one, and what the pack breaks adds half. There are 5 seconds to break something else. Cores do not count, nor does anything that comes down with a falling city, so standing at a core builds no chain.
- **5, 10 and 16 are the steps.** They pay 2, 3 and 5 energy. The last is a rampage: 8 seconds at 1.12 times the speed and 1.15 times the damage to buildings and vehicles, then 45 seconds before there can be another. Everybody sees it steam, so commanders can wait it out.
- **The most it can add.** Three evolutions take 140 + 240 + 380 = 760 energy. Chains and goals share one allowance of 10% of each: 14, 24 and 38, so 76 in all, however well somebody plays. A rampage can be on for 8 seconds in 53, which is 15% of the time, and is worth at most 1.12 × 1.15 = 1.29 while it lasts: about 4% on average. Together that is at most 14 to 15%, and less for anybody who is not breaking things all the time. `tests/lune/rampage_rules.luau` does this sum and fails outside 10 to 15.5%. The rest of 60 seconds and what cities can take are as they were; nothing is paid during the rest.
- **Goals are only offered when they can be done from where the kaiju stands,** on this map, with this kaiju. Missing one costs nothing. They pay 8 energy, or 3% of its health when the allowance is used up. There are none in the first minute, before the first attacks have been tried, while an evolution is waiting, or when a core is nearly broken.
- **The computer's kaiju has the chain and no goals.**
- **Cars and lamp posts do not count.** Only each player's own device knows about them.
- **Provisional.** Measures: rampages a round and the share of rounds without one; minutes to each evolution, against rounds before this; goals done, missed and offered, by kind; the longest stretch in which the kaiju breaks nothing; wins by side; and whether kaiju players bring up the chain or a goal without being asked. If the first evolution comes more than 15% sooner, halve the allowance. If a kind of goal is missed more than two times in three, make it easier or drop it. If more than half of all rounds have no rampage, bring the last step down from 16.

## 2026-12-27 — The Moon becomes a full third level

- **Basis:** the owner tried the trial patch, liked it, and asked for a full level: a kaiju of its own ("creepy grey alien"), a bigger leap, reaction thrusters and not jet engines, and nothing reused from the sea floor. One person, who also commissioned it.
- **What changed from the patch:** four cities where there were two, each with its own buildings, core, streets, cars and vehicle works; four camps, three wild places and a crater for a lair; Perigon with its own body, pack, walk and voice; the leap up from 430 to 780 studs; LIFT as its power. It is described in [MOON.md](MOON.md), with six hypotheses and what would show each.
- **The switch is gone.** The moon is built and offered like the other two maps.
- **How long an undefended city lasts,** one round each, a lone commander who does nothing against the computer: about 290 seconds on the moon, 365 on Storm Island and 370 in The Deep. It was 170 to 215 before the kaiju had to feed first.
- **How strong a city is:** a kaiju with one evolution standing still in the middle of Deep Dig, against its starting guns and units, lost all its 5,568 health in 36 seconds. 94% of that came from guns. It was left as it is: a player who moves, breaks guns and backs off takes far less, and now has to be seen first. If kaiju players lose more than half of solo rounds, start with the guns' damage.
- **Provisional.** Measures: which map wins the vote; leaps a minute; the share of leaps that miss or are pulled down; wins by side on each map.

## 2026-12-27 — The interface is redrawn, and each side gets its own

- **Basis:** the owner's child said it was obvious the game was made by AI, and named the interface. The owner added that evolving should feel special and was "just an item at the bottom". n = 1, but it matches what the screens had: navy panels, teal lines, round corners, one safe typeface.
- **Decision:** two looks and not one. The kaiju's side is torn black ink; the commanders' is painted steel. The rules, and what must not come back, are in [ART_DIRECTION.md](ART_DIRECTION.md). The owner saw mock-ups of both first and approved them.
- **Evolving stops the show.** The meter is the biggest thing on the kaiju's screen. Full, it dims the world and three posters slam in.
- **Cost:** pictures are one sheet of icons and a few torn or plated shapes, tinted in code, so every device downloads them once.
- **Hypothesis:** nobody calls it AI-made. Measure: ask the same tester, without prompting, what they think of the screens.
- **Hypothesis:** players evolve sooner after the meter is full. Measure: seconds from full to chosen.

## 2026-12-27 — The end of a round is about the player, and remembers only this visit

- **Basis:** the old card said who had won and nothing about what anybody did. That this costs replays is an inference; nobody has measured it.
- **Decision:** everybody gets one title and at most four numbers, picked by how they compare with a normal round and not by how big they are. A poor round gets a kind, funny title and never a row of noughts.
- **Records last for the visit.** They are in the server's memory and gone when the player leaves, so the rule about saving nothing stands.
- **Provisional:** what a normal round comes to (`RoundTally.Stats`) is a guess from solo rounds. Correct it from real ones before judging which titles come up.
- **Hypothesis:** H26 in [RESEARCH.md](RESEARCH.md) has the measures. n = 0: no player has seen it yet.

## 2026-12-27 — One thing at a time at the start of a round

- **Basis:** a critic's report, checked against the code and pictures from an iPad and a PC. In its first second a commander's round showed the goal card, a banner about something else, and up to six named markers in one heap. A young kaiju was sent to smash a factory it could not scratch. Nobody new has played what is described here. [RESEARCH.md](RESEARCH.md) has the platform guidance: rapid onboarding, little text, camera framing, and the action within the first minute.
- **Decision, markers:** the goal and the kaiju have words. Everything else is a small picture until the player is near it or looks at it, and two sets of words never touch (`MarkerRules`).
- **Decision, banners:** the opening ones wait until the first goal is done, or until they matter. Each is still said once (`OpeningRules`).
- **Decision, sneaking:** a kaiju is told only HIDDEN, NOTICED or SPOTTED. The radar banner is gone from its side, because the two could disagree.
- **Decision, first game:** only the side is asked. The map and mode come from the votes, or else the map that is built, and CHANGE brings the other questions back (`ChooserRules`).
- **Decision, opening shot:** a commander sees the kaiju get up and roar before their own city. It lasts 3.5 seconds at most, waiting included, and any press ends it (`WakeShot`). Provisional.
- **Hypothesis:** a new commander does the first thing asked of them sooner. Measure: seconds from the start of a round to taking the factory, first rounds only, against rounds before this.
- **Hypothesis:** a new player can say what they are meant to be doing. Measure: ask ten seconds after the round starts; most should name what is on the goal card.
- **Hypothesis:** fewer questions bring more people into a first round. Measure: the share of visitors who step on the pad and are in a round afterwards, seconds from the pad to the last press, and how often CHANGE is pressed. If more than a third press it, ask for the map again.
- **Hypothesis:** seeing the kaiju first makes it worth being afraid of, and costs no building. Measure: the share of shots skipped, by round played; guns built in the first two minutes, against rounds before this. If more than half of first-time players skip it, shorten it. If most skip from the second round on, show it once a visit.

## 2026-12-27 — Why anybody would play a second round, and a tenth

- **Basis:** the owner asked how to make people want to replay it "over and over again". A critic's read of the game the same day put it at 6.5 out of 10 and said the same thing in other words: every round had the same five upgrades, the same start, and an end that did not show what you did. Both are opinions. No player numbers exist yet.
- **Decision, powers:** fifteen evolutions where there were five, three of them dealt each time, at least one of which changes what a button does. A kaiju that can already do something is not dealt it again.
- **Decision, twists:** one change to the rules a round, said in one sentence to each side (`RoundTwist`). It never adds a control and never takes one away. A round with nobody in it who has played before has none, and neither has one where more than half are new.
- **Decision, spectacle:** the thing people come for is a city falling down, so it does: with its core, from the middle outwards. A rampage goes straight through buildings and feeds nobody, or one would be half an evolution.
- **Night is moonlight.** The first version was dark enough to hide the ground. A round on an iPad in a sunny room has to be readable, so the light is bright and blue, and what tells you it is night is the sky, the moon and the windows.
- **Refused from the critic's list:** hiding HIDDEN / NOTICED / SPOTTED, because sneaking is something the owner asked for and it is the only thing that shows it. More maps or kaiju, because three and four are not worn out.
- **Waiting for the owner:** anything a player keeps between visits (levels, colours, titles). It needs saved data, which the project rules out until the owner says otherwise. Badges, which are made on the owner's account.
- **Provisional:** night sight 0.55; meteors every 15 seconds, 40 energy or 100 points each; head start 140 energy and 250 points; rampage speed 1.3 and strength 1.7. In a solo round with a script playing, gold paid 12 energy where a plain round paid 6, a pack had 8 where it had 4, and one blow in BOOM TOWN took four buildings.
- **Hypothesis:** H27 in [RESEARCH.md](RESEARCH.md). n = 0.

## 2026-12-27 — The kaiju's car button takes almost anything

- **Basis:** the owner's child said there is not much to do as the kaiju, and testers like throwing cars best. The owner likes players being thrown across the city. That more things to throw answers the first is a hypothesis (H28 in [RESEARCH.md](RESEARCH.md)). n = 0: nobody has played it. In Studio every kind of catch was seen picked up, held and thrown, and the computer's kaiju caught a commander, who was thrown 410 studs or wriggled free with 8 presses ([PLAYTESTS.md](PLAYTESTS.md)). The rules are tested (`tests/lune/grab_rules.luau`).
- **One button and no new one to learn.** It takes the best thing in reach by the same score as cars, with a head start in studs for what is more fun to throw: 18 for a commander, 12 for a vehicle, none for a car. A building is only taken when there is nothing else.
- **The server decides.** Cars are still drawn on each player's own device and checked as before. Everything else is real, so the device only names it, and the server looks it up and checks role, reach, state and cooldown.
- **One way out.** Every hold ends in one function (`GrabService._letGo`), whatever ended it, so that nobody can be left fixed in the air or without control of their own body.
- **Provisional numbers,** all in `GrabRules`: held for 3 seconds; freed by 8 presses, by 120 damage or by one hit from somebody else on the fist or a weak spot; 20 seconds before the same commander or vehicle can be taken again, 5 after appearing; the hand rests 8 seconds after a tank, a helicopter or a commander and 5 after the rest, counted from picking up, as with cars; reach upwards 78 studs for what flies; no tanks before the first evolution.
- **What a throw is worth:** a car has a splash of 24 and does 15; a buggy 25 and 16, a lump 26 and 17, a helicopter 28 and 19, a tank 30 and 22. A lump also costs the building it came from one ordinary smash.
- **The computer does it seldom:** to whoever has stayed within 54 studs for 2 seconds, at most once in 25. It roars and marks the spot 1.5 seconds before it closes its hand, misses anybody who is 16 studs from there by then, and holds for 1.5 seconds.
- **Left alone:** gunners, commanders on a hub's free helicopter or buggy, and anybody with a solid roof within 12 studs above them. Drivers cannot fire from the fist; commanders on foot can.
- **Hypothesis:** seeing the world from the fist is the fun of it. Measure: ask whoever was grabbed what happened, and whether they want it to happen again.
- **Hypothesis:** eight presses in three seconds is hard for a nine-year-old and not out of reach. Measure: presses reached and the share of holds that end in a wriggle, by device. If fewer than one in five get out on touch, ask for six.
- **Hypothesis:** the others will shoot to free a friend once they are told how. Measure: the share of holds ended by a hit, in rounds with two or more commanders.
- **Hypothesis:** the kaiju does not win more for it. Measure: wins by side, and vehicles lost to throws, against rounds before this. If it wins more than 60%, lengthen the rest of the hand first.

## 2026-12-27 — The maps are shaped by rain and painted with photographs

- **Basis:** the owner said the maps "look pretty bad", that the mountains are "not the right shape" and the sea bed is naff, and asked for pictures of real places as the guide. That was a fair description: every hill was a sum of smooth waves, and no real hill is.
- **Places used as the measure,** next to screenshots from the same height: the Na Pali coast in Hawaii, Moorea, the Alps, Torres del Paine and Ngauruhoe for the island; the Apollo 15 and 17 sites and Tycho for the moon; coral reefs, kelp forests and black smokers for The Deep. Their pictures were looked at and are not in the game.
- **Decision, shape:** the land is made before the game runs (`tools/landform`). The ground is lifted and rain cuts it, as in the stream power model geologists use. The game reads the finished heights, 1.4 MB for three maps.
- **Decision, surface:** real photographs (CC0) through Roblox's own terrain materials. What lies where follows the ground: bare rock on ribs, soil, snow and scree in gullies, grass where it is gentle.
- **Decision, distance:** Roblox stops drawing about 1,700 studs away on a tablet, less than half way across the island. A light copy of each map, with its towns, is always drawn behind. It is kept in a mesh whose box holds the whole map, which is what Roblox measures distance to. Found by testing, not documented, so it could change.
- **What had to stay:** where cities, towns, roads, lairs and wild places are, and level ways out of each lair towards every city. A kaiju's walk to its first town is as long as it was.
- **Lairs:** gaps in their walls used to widen upwards, which left four separate cones. They are now gorges with steep sides.
- **Seen** in Studio at a middling graphics setting, close to an iPad's. No person has played on the new land and no real device has run it: n = 0.
- **Hypothesis:** testers will say something about the place without being asked. Measure: unprompted remarks about how the map looks, good or bad, in the first round of each map.
- **Hypothesis:** seeing the next city from a hill helps players find it. Measure: seconds from leaving one city to reaching the next, against rounds before this.
- **Watch:** loading time and frames a second on an iPad and a phone. If a map takes more than 20 seconds to be ready, or a full city drops under 30 frames, thin the woods first and the reefs second.

## 2026-12-27 — What the laser pointer calls depends on the map

- **Basis:** the owner asked for it: in The Deep an attack submarine that "pulls up quite far away, fires some missiles" and leaves, and on The Moon a spaceship that pulls up "in high orbit" and fires cannons, "not a bombing run again". Bombers with new paint had been standing in for both.
- **Decision:** the same tool, price, `2.4` seconds of pointing, `5` seconds of holding and `45` seconds of rest everywhere. Only what comes is different. The submarine stops about 540 studs away and 70 up; the warship about 1,020 away and 640 up. Both stop ahead of whoever called them, a little to one side, so that they can be seen past the kaiju.
- **Each shot is aimed for itself.** Bombs fall where the kaiju was heading when they were let go. A missile or a shell follows it until 1.15 or 1.2 seconds before landing, and only then is its spot marked. A ship that shoots for several seconds would otherwise hit nothing that moves.
- **Provisional numbers** (`AirstrikeRules.Volley`): nine bombs of 70, eight missiles of 74, four shells of 140 with a wider blast. All that can land adds up to 630, 592 and 560. In the rules' own tests a kaiju that stands still takes most of each, and one that keeps turning takes little.
- **Seen** in Studio on all three maps at a middling graphics setting, in the open and through the glass of a dome, with the computer's kaiju held still. No person has played with it: n = 0.
- **Hypothesis:** a player who has never been told knows what is coming and from where. Measure: ask both sides, after the first strike they see on each map, what fired and what they did about it.
- **Hypothesis:** the three are worth the same. Measure: damage landed for each strike, by map. If one lands less than half of another, change its warning time first.

## 2026-12-27 — Bigger, tougher kaiju that lock on to what flies

- **Basis:** the owner and their children played version 35, which is the one that is published, and said the kaiju are "a little too soft" and "a little too small", and that some, "like Tecton, have no good way of destroying gunships". They asked for a quarter more of both, and for the beam and the stones to lock on, the stones to several things at once. How many rounds and which kaiju was not written down.
- **Decision, size:** `KaijuForm.Stature` is `1.25`, and everything that is measured on a body goes by it: camera, reach, throat, hands, contact, steps. Gaps in the lairs are 44 to 60 studs to each side and a grown kaiju is about 15, so all of them still fit.
- **Decision, health:** `5,250` for one city and `1,000` for each more, from `4,200` and `800`. A blow does what it did.
- **Decision, lock-on:** the player's device picks what the sights are near, because only it knows where the camera is. The server looks again at range, direction and side before it believes any of it (`LockRules`, `LockTarget`). It is help with aiming and not a sure hit: a rock ends up at most `45` studs from where it was thrown to, and a locked beam swings at `30` degrees a second where a hand can do `62`.
- **Seen** in Studio with gunships held on a circle: Tecton's one volley brought down 3 of 4 at an ordinary speed and hit 1 of 4 that turned hard at full speed. The first beam brought down 3 of 3 whatever they did, which is why it was slowed; after that, 1 fell, 1 lost half its health and 1 was not hit. A thrown car took a tier 3 gunship from 140 to 10. No person has played with any of it: n = 0.
- **Hypothesis:** gunships stop being the thing a Tecton cannot answer. Measure: gunships lost for each one built when Tecton is played, against the other kaiju. If Tecton still loses more health to them than the rest, raise the rocks before anything else.
- **Hypothesis:** pilots feel hunted and not cheated. Measure: ask whoever was shot down whether they knew it was coming, and the share of locks they get out of. Under one in four, give them more warning.
- **Hypothesis:** the kaiju does not win too often for being tougher. Measure: wins by side. Over 60% for the kaiju in rounds with two or more commanders, take the health back first and leave the size.

## 2026-12-27 — Guns, gunships and fliers have favourites, and a commander is a prize

- **Basis:** the owner asked for miniguns to go for the kaiju's pack over the kaiju, for missiles to go for its fliers and then the kaiju, for fliers and gunships to go for each other, and for the kaiju to get "an extra special reward for killing the commander". They were clear that these are "just preferential. They're not hard rules."
- **Decision, favourites:** a shooter first looks only at those of its favourite kind that it can see, reach and has not already sent enough at. If that leaves nobody, it chooses as it always did. A launcher counts how many missiles each flier needs and sends the rest of the salvo at the kaiju, so that one small flier is not a shield against six missiles.
- **Decision, a minigun does less to the young than to the kaiju:** `4`, `6` and `8` for each burst against `9`, `16` and `28`. With the full damage a tier 2 minigun wiped out a whole call, which costs 90 energy, in 3 seconds from 180 studs away. Now it takes 5 to 6 seconds, during which it is not shooting at the kaiju. In `brood_balance.luau` a call that runs at a lone minigun lasts 6.6 to 10.1 seconds and costs it 5% to 15% of its health.
- **Decision, a crew's aim at the young is off by up to `4` degrees.** First they never hit, which was a fault (see below), and then they hardly missed: 8 of 9, and the flier got in one bite. They should miss far away and hit close up.
- **Found on the way:** the bodies of the young are in a collision group that ordinary rays pass through, so no gunship and no gun with a player at it had ever hurt one. Two gunships fired at one flier for 20 seconds, for nothing, and it brought one of them down.
- **Decision, the prize:** `6%` health, `30` energy, `3` on the chain, and the special and power ready again. It has to be the kaiju's doing within `6` seconds, and the commander has to have been back for `25`. Only a player's kaiju gets it: the computer's has no use for a cheer, and a lone beginner should not be punished twice.
- **Seen** in Studio, by scripts: a tier 2 minigun shot four young one after the other and then the kaiju. Rockets of tiers 1 and 3 left the kaiju for a flier and brought it down with their first salvo; the kaiju was still hit by the rest. A gunship and a flier went for each other. The prize paid out and both attacks could be used again at once. No person has played with any of it: n = 0.
- **Hypothesis:** a player can say which gun is for what. Measure: ask commanders after a round which gun they would build against a pack. If fewer than half say a minigun, say it on the build tray.
- **Hypothesis:** calling the pack is still worth 90 energy. Measure: calls in each round, and gun health and buildings lost to each. If calls fall by a third against version 35, lower the miniguns before raising the pack.
- **Hypothesis:** the prize makes hunting commanders tempting without making it the whole game. Measure: commanders beaten in each round, and the time until one city core falls. If rounds with two or more commanders have one down more than every 60 seconds, take the attacks off the prize first.

## 2026-12-27 — Stronger kaiju that can get away, and guns that count by tier

- **Basis:** the owner and their children played version 36 and called the kaiju "way too soft", the third time anybody has. They asked for another quarter of strength and size, for fast healing away from a city because "that would promote reattacks", for a sprint "away from danger", and later for guns, tanks and aircraft to do less, by tier. How many rounds was not written down.
- **Decision, health:** `10,500` for one city and `2,000` for each more, twice version 36. **Decision, size:** `KaijuForm.Stature` is `1.65`, from `1.25`.
- **Decision, damage by tier:** against the kaiju every tier does about `1.8` times what the one below it does each second: `20`, `37`, `65`. The small ones were cut most, by a third, and the top ones by about a fifth. What guns do to the pack was not changed.
- **Decision, rest:** `110` studs outside the last houses and `3` seconds after the last hit, a kaiju heals `3.5%` a second, all of it in half a minute. While it is being shot at out there it heals a quarter of that. The computer's kaiju heals at `45%` of these. Commanders are told, so there is a reason to go after it.
- **Decision, sprint:** `1.55` times its pace for `6` seconds, full again in `11`.
- **Hypothesis:** a player's kaiju goes back out and comes in again. Measure: the share of rounds in which it heals at least `20%` out in the country and then attacks a city again. Under a third, raise the rate or lower the margin.
- **Hypothesis:** commanders can still win. Measure: wins by side in rounds with two or more commanders. Over `60%` for the kaiju, take the healing down first, then the health.

## 2026-12-27 — Treasures, places worth the walk, and a climb

- **Basis:** the owner wanted "more interesting parts to the maps", light that makes them "places where a player will want to visit", and for "whoever gets to the special locations first" to get a unique item or robot, because "that'd be a real reason to go". The climb was the outside critic's first wish.
- **Decision, treasures:** two places on each map, one prize for each side in each, once a round (`TreasureRules`). A commander stands in the ring for `6` seconds, a kaiju for `5`. A kaiju within `100` studs stops commanders from getting on with it. What is won lasts for the round and cannot be had in any other way. The computer's kaiju leaves them alone for the first `150` seconds.
- **Decision, light:** each place has a mood of its own, seen from about `400` studs: colour, mist, specks and one thing that moves. The low graphics setting keeps the colour and drops the rest.
- **Decision, the aliens are asleep.** They lie in glowing pods. Dead bodies would have cost the game its mild rating, and what might wake is more interesting.
- **Decision, climb:** hold the kaiju's back for up to `8` seconds, where shots count double, then wait `12` (`ClimbRules`). An ordinary smash does not reach its own back. A slam, a charge or a big attack shakes riders off, and the computer's kaiju puts up with it for 3.5 to 6 seconds.
- **Hypothesis:** a treasure is a reason to leave the city. Measure: treasures taken in each round, and by whom. If fewer than half are taken in rounds of ten minutes or more, bring them nearer before making them stronger.
- **Hypothesis:** the light is what makes people go and look. Measure: ask testers after a round which place they remember. If nobody names one, the money is better spent on what is in it.
- **Hypothesis:** climbing is fun and not a chore. Measure: whether a tester does it again without being told. **If nobody has by their third round, take it out.**

## 2026-12-27 — Airbases, a factory line, and orders in words

- **Basis:** the owner asked for an airbase in each city whose aircraft "don't stop, they fly like aircraft", for a factory that "churns it out" with "a slight delay", and was unclear on "what the mobs are doing" and what a press would change.
- **Decision, airbases:** two craft for each city, `95` health each, up only for a kaiju that has evolved and is near. They make four passes, go home to rearm, and a new one takes `40` seconds. Smashing the hangar ends it for the round. Each volley does `17` for each missile, so they are a nuisance and not the defence.
- **Decision, the line:** 2.5 to 11 seconds by unit and tier. One thing is built at a time and the rest wait. Whoever bought a vehicle to drive is put in it as it leaves, if they are within `110` studs.
- **Decision, orders:** all the choices are on the screen with the one in force lit, in place of a chip that named the next one.
- **Hypothesis:** the wait makes a purchase feel like something and not like a delay. Measure: the share of buyers who walk off before theirs is done. Over a third, halve the times.
- **Hypothesis:** players know what their units are doing. Measure: ask a commander in the middle of a round. Fewer than two in three right, make the heading larger.


## 2026-12-27 — What the second game critic said, and what was done about it

- **Basis:** a fresh critic (Claude Opus, told nothing about the first one's opinion) read the rules and looked at 22 pictures of version 37 while it was being made. It gave 7 out of 10 and named eight problems. It has never played the game, so this is one informed opinion, not a playtest.
- **Decision, a lone kaiju can lose again.** `SoloAiDamageScale` goes from `1.2` to `2`. The guns had just been turned down by tier and the kaiju doubled, and together that let one stand in a fully armed city for about five minutes. The critic asked for `3`. The owner has now called the kaiju too soft three times, so it is the smaller step.
- **Decision, its young come first.** Against the computer, a commander had 200 to 290 seconds before there was anything to shoot. Now five of the young come up in the commander's own streets after `65` seconds, once there is a gun to meet them, and at `100` whatever there is; seven more at `150` to `165` (`EarlyRaid`). They come up `110` to `380` studs from the commander, one a second, on the kaiju's side, and not at all if the kaiju is already close. They go for the commander and whatever is beside them. Only when the computer plays the kaiju. The first try was three and five, all at once, near a gun: one basic minigun had shot them in eight seconds, two streets from anybody, so it became this.
- **Decision, goals that suit the moment.** A new kaiju smashes something before it is sent anywhere else. "Rest in a wild place" is only offered below `65%` health and outside the cities.
- **Decision, the climb explains itself.** Whoever has hit a yellow spot and is within `190` studs on foot is told GRAB ITS BACK!, once. A page of How to Play says it too, and the body on the back now holds on with arms and legs.
- **Decision, losing has news in it.** The results say how many cities fell and how weak the next was, or how much health the kaiju had left. A flight of `60` metres or more is the headline of the respawn card.
- **Not done:** steering in the air after being flung, to land on the kaiju's back. It was the critic's biggest idea and is worth trying later, once anybody has climbed at all.
- **Hypothesis:** new commanders stay through the first four minutes. Measure: the share of first rounds as a commander that reach `240` seconds, before and after. If the raid costs more than one basic gun in more than a third of rounds, send three and not five.
- **Hypothesis:** a lone kaiju wins most rounds and not all. Measure: wins in rounds against the computer's cities. Over `85%`, go to `2.5`; under `50%`, back to `1.6`.

## 2026-12-27 — Steering a flight, and landing on the kaiju's back

- **Basis:** the critic's biggest idea, put off in the entry above. Players like being thrown and can only watch. Nobody has played with this: n = 0, and it was written without seeing it run in Studio.
- **Decision, steering:** the stick pushes with `0.2` of the body's weight, so a smash can be bent by about 35 studs to either side and never turned round (`FlightRules`).
- **Decision, a chance:** a knock-out by a smash, a kick, a clap, a quake or a lift throws the commander up over the kaiju and past its back, if there is a clear way and room on it. Unsteered they miss. Throws, rams, beams and rocks still send people straight across the city, with no way back.
- **Decision, not dead yet:** Roblox cannot wake a humanoid that has died. So whoever has a chance keeps `1` health in the air. Grabbing hold gives them `35%`. When it is too late they lose the last of it, and only then does the knock-out count, up to 3 seconds after the blow. The respawn wait starts then too.
- **Decision, once in each life,** and not in the `12` seconds after a climb. A kaiju that sprints gets out from under them, and it can shake them off as it can anybody.
- **Hypothesis:** being knocked out beside the kaiju becomes something to try for. Measure: of the knock-outs that leave a chance, the share that end on its back. Under one in ten, widen `Reach` or say it better; over half, raise `Miss`.
- **Hypothesis:** the player who is the kaiju laughs and does not feel robbed. Measure: ask after a round, and compare commanders beaten in each round before and after. If those fall by more than a quarter, give the chance to every second knock-out only.
- **Decision, nothing else counts until it is over (added after a code review):** for as long as the chance lasts, up to `5` seconds, other blows, bites, water and vacuum do nothing. Without that a second smash took the save away from somebody who was steering for it. The kaiju loses nothing: it already has the knock-out if they miss.
- **Decision, a save is a flight and no knock-out.** Its distance counts for the commander, it is one more thrown for the kaiju, and MEGA FLING pays the commander for it once. The kaiju gets no knock-out for it.
- **Decision, leaving is neither.** The lobby, an evacuation or the end of the round takes them out of the air with the same `35%`, with no SAVED! and no knock-out.
- **Decision, no grabbing on after a ram.** Whoever rammed the kaiju starts right beside its back, so the button would only cut the flight they earned short.

## 2026-12-27 — The numbers, played on paper

- **Basis:** a simulation, not people. `tools/balance/` loads the game's own numbers and plays whole rounds second by second. **n = 0 people.** Each line below is 160 or more rounds on paper, built on commit `d0a0b05`. What the guns, units and kaiju do comes from the code. What people do is guessed: how often they hit, how fast they buy, when a kaiju backs off. Against the three rounds measured in Studio with a commander who does nothing, the core falls within 40 s on Storm Island, 90 s in The Deep and 15 s on The Moon.
- **Everything here is a hypothesis**, and every number is provisional. Two runs of the same numbers can be 4 points apart, so the last three rows of the first table say nothing changed.

| Who wins (the kaiju's share) | Before | After | With every guess up to a quarter out, after | How sure |
| --- | --- | --- | --- | --- |
| Lone kaiju, first round | 97% | 92% | 71 to 100% | Fair: easy at first, by how much is not known |
| Lone kaiju, after four wins | 90% | 60% | not tried | Fair |
| Lone commander, first round | 25% | 33% | 8 to 58% | Low: it hangs on how well a child shoots |
| Lone commander, after two wins | 45% | 58% | not tried | Low |
| One against one | 97% | 95% | 85 to 100% | Fair: the kaiju is ahead whatever is guessed |
| One against two | 71% | 75% | 48 to 92% | Low |
| One against four | 27% | 29% | 8 to 54% | Low |

The four kaiju came closer together. Between the best and the worst, against four commanders: 1 to 96% before, 10 to 59% after. For a lone commander's opponent: 6 to 69% before, 19 to 49% after.

| What | Before | After | Why |
| --- | --- | --- | --- |
| Perigon's landing, on a building (`MoonRules.Landing.damage`) | 190 | 30 | One landing broke a power station (90) and two broke a core (170). Every other blow does 5 to 22. It looks left over from a test. |
| Tecton's fists (`KaijuRoster`) | 1.25 | 1.12 | The toughest kaiju also broke a core half as fast again as Brontide. |
| The beam (`BeamDamage`) | 2 | 2.3 | Brontide and Maelgrim, who have it, were the weakest two. |
| Kaiju health for each city after the first | 2,000 | 3,000 | Against four it was driven off before it could finish. |
| Healing for a fallen core | 22% | 17% | A kaiju with three cities to break got about a third of its health back at each, with the station. |
| What the computer's cities do to a lone kaiju (`SoloAiDamageScale`) | 2 | 3 | See the hypothesis of the critic's section above: over 85% goes up. It has more health too, so it lasts a fifth less long, and not a third. |
| What one level changes in that (`SoloTuning`) | 9% | 12% | Nine rounds in ten were won at the hardest level. |
| The computer's kaiju for a lone commander: health | 80% | 110% | Without Perigon's landing the commander nearly always won. |
| What one level changes in that | 4.5% | 6% | So that the easiest level is as easy as it was. |
| The same kaiju's pace (`SoloDifficultyScale`) | 0.78 | 0.9 | As above. Two commanders get 0.94. |
| What one core feels of a fist, and two (`CoreShield`) | 0.4, 0.6 | 0.32, 0.55 | A game of two was over four minutes in. |
| The least a repair mends there | 0.5 | 0.4 | Goes with it, or repairs would be worth more than in a full game. |
| Rockets: to place, second and third tier | 200, 150, 250 | 170, 130, 210 | Dearest for what they do at every tier: 10.5 points for a point of damage a second against 3.8 for a machine gun. Now 8.9. |
| Siege tank | 260 | 210 | It took 810 points to get the first one, and its crew does what a 450-point cannon does. Now 650. |
| Factory, second and third tier | 200, 350 | 160, 280 | As above. |

- **More than a quarter, on purpose:** Perigon's landing, the kaiju's health for each further city (18% more in all against four), and the numbers for playing alone. In smaller steps they changed nothing that showed.
- **Tried and left alone:** paying commanders less for each hit, more points to start with, and a first evolution that takes a quarter more. None of them moved who wins. Commanders run out of time to buy things, not out of points.
- **Not solved: one against one.** The kaiju is at the city after a minute and a half and has won after four and a half. A third less health for it brings that to 85%, growing up half as fast to 74%, and a core that feels a quarter of each blow to 62%. All three together go against what the owner asked for, so they are the owner's to decide (`tools/balance/tries.luau`).
- **Hypothesis:** a lone kaiju wins most first rounds, and an even share once the levels have settled. Measure: wins by `SoloLevel` over the first 50 rounds alone. Over `85%` at level 1 and up, go to `3.5`; under `50%` at the first level, back to `2.5`.
- **Hypothesis:** a lone commander wins a little more than half. Measure: the same. Under `45%` at the first level, take the computer's kaiju back to `0.95` health; over `75%`, up to `1.2`.
- **Hypothesis:** Perigon is as good as the others and no better. Measure: wins by kaiju in rounds with people on both sides, at least 20 each. More than 15 points above the rest, look at how early it arrives and not at its blows; more than 15 below, `40` for the landing.
- **Hypothesis:** in one against one the kaiju nearly always wins. Measure: the owner's next ten rounds of it. If the commander takes four or more, the simulation is wrong about it and nothing needs to change.
- **Hypothesis:** rockets and siege tanks get bought. Measure: ask what people bought and why. If nobody has a siege tank by the end of a ten-minute round, give its crew more to do before it is made cheaper again.
## 2026-12-27 — The computer's kaiju runs from a lost fight and comes back

- **Basis:** the owner's wish for a boss fight with a rhythm. No playtest yet. Every number is provisional and stands in `RetreatRules`.
- **Decision, when.** It runs when it loses health faster than the city loses its core and power station, at or below about `45%` (up to `8` points sooner when it goes very badly, `8` later the second time). At most twice a round. Never with a core nearly down, in the last `150` seconds, below `14%` or outside a city, so that commanders can always finish it.
- **Decision, the chase pays.** Hits while it runs or rests pay double, as they do for a kaiju that has not evolved: no new reward. It heals to `75%` at most, every hit lowers that by as much as it hurts, down to `55%`, and `8%` lost at rest gets it up early. Units told to defend stay near their city.
- **Decision, the return.** It sets out `42` to `58` seconds after it ran, from another side, and goes for the guns that hurt it most, then for the power station the next time. Tecton runs late, Brontide is back first, Maelgrim comes from furthest round, and Perigon goes furthest away.
- **Checked:** Lune tests of the rules, and of the ways out of and back into all twelve cities on the real maps: `20` to `49` seconds on foot at a run. Not yet seen in Studio.
- **Hypothesis:** the chase is what players tell each other about, and it does not make the round unwinnable. Measure, in rounds of a lone commander against the computer: how many have a retreat, in how many of those the commander hits it while it is away, and how many are won with and without one. If fewer than half give chase, bring `Ideal` nearer; if rounds with a retreat are won much less often, lower `Ceiling` to `0.65` or `Most` to `1`.
## 2026-12-27 — A run of five rounds, three more twists, and changing places

- **Basis:** the owner's list for the night: a reason for one more round, twists that change how a round is played, and two children who want to swap. Nobody has played any of it yet: n = 0. Every number is provisional (`RunRules`, `RoundTwist`).
- **Decision, the run belongs to the server and not to each player,** so that every card names the same next round. Wins and discs are each player's own. It moves on only when its next round is played to the end: not if the kaiju gives up, and not in the plain round a crowd of newcomers gets instead. It starts again when nobody who has played any of it is left.
- **Decision, pairs:** never two that both help the kaiju, never the same twist as the round before if there is another, and never LOW GRAVITY with MEGA FLING. Two that both pay double come to three times and not four.
- **Decision, THE BIG ONE leans towards commanders,** as most twists help the kaiju: `500` points to start with and not `250`, guns that see `75%` as far in the dark and not `55%`, and a kaiju with `85%` of its health. For the sake of an iPad: `14` young, `4` star rocks and `3` exploding buildings a second at the most.
- **Decision, changing places is asked for and not forced.** If both want the same side after it, the server draws and the lobby card says who got what.
- **Hypothesis:** the run makes people play on. Measure: rounds a visit, and the share of visits that reach a fifth round, against version 36. If rounds a visit do not go up, the discs are decoration.
- **Hypothesis:** naming the next round makes PLAY AGAIN quicker. Measure: seconds to the press after rounds 3 and 4 against rounds 1 and 2.
- **Hypothesis:** THE BIG ONE is fair. Measure: wins by side in it. Over `65%` for the kaiju, take its health down first.
- **Hypothesis:** two children swap. Measure: SWAP SIDES pressed after rounds between two. Under one in four, put PLAY AGAIN first again.

## 2026-12-28 — What a kaiju who quits leaves behind

- **Basis:** a review found that a kaiju who gave up still got a results card, wins and records. Nobody has played with this: n = 0.
- **Decision:** whoever walks out gets no card and nothing is counted for them. In the first `60` seconds (`RunRules.VoidSeconds`) the round counts for nobody: no win, no record, no round played. After that whoever stayed has won, with the point between two players, but sets no records against somebody who was not there. Neither is a round of the run.
- **Hypothesis:** nobody quits to spare themselves a lost point. Measure: how many rounds between two end by quitting after the first minute. If it is more than one in ten, look at why kaiju players give up before changing the rule.

## 2026-12-27 — Tall buildings fall over

- **Basis:** the outside critic's second idea, chosen by the owner's side for the night's work. Nobody has played it yet.
- **Decision, which ones:** `45` studs or more and slender (`TimberRules.IsTall`), not the `60` in the brief. At `60` The Deep and The Moon have about 35 each, which is too few to learn from. At `45` it is 342 of 1,243 buildings on Storm Island, 78 of 456 in The Deep and 50 of 462 on The Moon. Cores, power stations, and what comes down by itself, by a chain reaction or by the pack's teeth go straight down.
- **Decision, harm:** `180` to guns, `120` to vehicles, `30` to commanders and never their last health, `12` to the first three buildings. It takes `1.6` to `2.8` seconds to land. At most four are on their way at once. Buildings crushed like this add to the chain and are no food, so that the kaiju does not evolve faster than before.
- **Decision, Total Destruction:** the falling building hurts guns, vehicles and commanders, and no other building, because a building that falls there hurts its neighbours already.
- **Decision, for the one who did it:** on a small phone the kaiju, about `102` studs high, hides a tower of `45` to `90` that falls away from it. The end of the line now sends dust about `105` studs up and `78` out to each side, and its player feels the landing at `0.4` to `0.75` whatever the distance of the camera.
- **Decided against:** a camera that steps back or up. Worked out for the usual view, `60` back and `29` up still leaves everything under some `80` studs behind the kaiju, and towers fall every few seconds, so the view would pump. Also against a shout on the screen (CRUSHED: GUN comes a moment later) and more lean, which cannot be seen from straight behind.
- **Hypothesis:** that is enough for the player to know it came down, and where. Measure: ask a tester on a phone what happened to the last tower they knocked over. If fewer than half say that it fell over, let the kaiju itself fade for the second in which it lands.
- **Hypothesis:** a kaiju player learns to aim with where they stand. Measure: count CRUSHED: GUN and CRUSHED: VEHICLE in a tester's first and third rounds. If the third has no more than the first, the line needs to be shown before the last blow, or the idea is only decoration.
- **Hypothesis:** commanders find it fair. Measure: ask whoever was thrown whether they saw the shadow. If fewer than half did, lengthen the shortest fall from `1.6` to `2` seconds.

## 2026-12-27 — The heart of a core

- **Basis:** the outside critic's fourth idea, chosen for the same night. The last blows on a core were the same as the first ones. Nobody has played it yet.
- **Decision:** at `20%` or less, with the shield down and the core in reach of a fist, the grab button says RIP IT OUT! It works while the hand still rests from a car. Everything that follows a fallen core follows as before. The heart is held for up to `8` seconds and does `36` to buildings, `260` to guns, `190` to vehicles and `60` to commanders within `72` studs. Hitting anything pays `30` energy. Falling over, or using another attack, loses it.
- **Decision, the last city:** the round is over when the last core falls, so the kaiju holds the heart up through the ending and does not throw it. If the city wins on time, the server empties every hand the moment it is decided. Evolving empties the hand too.
- **Decision, commanders:** YOUR CORE IS CRITICAL! once a round, at `30%`, because nothing told them how their own core was doing.
- **Decision, the computer's kaiju** does it to about one core in three.
- **Hypothesis:** this is the moment a kaiju player tells somebody about. Measure: whether a tester mentions it unasked after a round in which they did it, and how many cores that could have been torn open were. Under half in a tester's second round, the button is not seen, and the core itself has to show it.
- **Hypothesis:** the shortcut does not cost commanders the city. Measure: how often a core that has been called critical is repaired to over `30%` again. If never, move the warning up to `40%`.

## 2026-12-27 — A jackpot while the kaiju is down

- **Basis:** a broken yellow spot already floors the kaiju for `2.7` seconds and the screen says HIT IT NOW!, but the shots of whoever could not see a yellow spot were worth no more than before. Nobody has played with this: n = 0, and it was written without seeing it run in Studio.
- **Decision:** while it is down, every shot a player aims is worth `2.5` times, anywhere on its body (`JackpotRules`). Guns, tanks and gunships that fire by themselves get nothing extra. A spot that still glows counts as it always did.
- **Decision, a limit:** the extra harm comes out of a purse that holds `4%` of the kaiju's full health and takes `40` seconds to fill. One commander with a blaster never notices it. Four with rail guns or big guns empty it in one fall, and a whole minute of falls costs the kaiju at most a tenth of its health.
- **Hypothesis:** everybody turns round and shoots when it falls. Measure: the share of commanders within range who hit it during a fall, before and after. If that does not rise, the gold is not saying it.
- **Hypothesis:** four commanders do not finish it much sooner. Measure: how long the kaiju lives in rounds with three commanders or more. Down by more than a tenth, halve the purse.

## 2026-12-27 — Driving into the kaiju on purpose

- **Basis:** being thrown across the city is what players laugh at most, and a free buggy or helicopter without guns had nothing to do near the kaiju. Nobody has played with this: n = 0, and it was written without seeing it run in Studio.
- **Decision, what counts:** a run-up, held for `0.5` seconds (`0.8` in a vehicle that was paid for), at `45` studs a second or more, pointed at the kaiju from within `170` studs, and then touching it between its feet and its head (`RamRules`). The server measures all of that from where it believes the vehicle to be. Tanks are too slow, on purpose.
- **Decision, what it does:** `2%` of the kaiju's full health for a free vehicle, `3%` for a bought one, a stagger of `1.3` seconds and `80` points. The kaiju gets nothing for the wreck. The driver is thrown `130` out and `150` up, to their own side of the kaiju, and is safe for `3` seconds.
- **Decision, against doing nothing else:** one ram in `10` seconds, whoever does it. After a player's third in a round theirs do `1.5%` and pay `40`. A free vehicle that was rammed takes twice as long to come back.
- **Decision, the kaiju's side:** it sees RAM! over the vehicle and hears a horn at least half a second ahead. A jump goes over a buggy; a smash that costs the vehicle `15%` of its health ends the run-up; a grab wins. The computer's kaiju swings at one in three.
- **Hypothesis:** players do it again. Measure: rams in each round by whoever has done it once. If most never do a second, it hurts too little or takes too long to get back to a vehicle.
- **Hypothesis:** the player who is the kaiju thinks it is fair. Measure: the share of run-ups with the sign up that end in a ram. Over three quarters, warn earlier; under a quarter, shorten the run-up.

## 2026-12-27 — Mines in the streets

- **Basis:** everything a commander can build shoots by itself, and nothing asks them to guess where the kaiju will go. Nobody has played with this: n = 0, and it was written without seeing it run in Studio.
- **Decision, in plain sight:** `40` points, six for each commander in a city, live after `3` seconds, not within `60` studs of the kaiju, and never on a roof (`MineRules`, `MinePlacement`). A trap that cannot be seen would only annoy, so its lamp blinks for both sides.
- **Decision, what it does:** a kaiju with its feet on it hears it beep for half a second, then loses `2.5%` of its health and stumbles for `1.3` seconds. Its owner gets `60` points for each of their first six in a round and `20` for the rest, which is less than one costs.
- **Decision, limits:** mines within `30` studs go off as well, three at most in `8` seconds. All the mines of a round cost the kaiju no more than `20%` of its health.
- **Decision, seen in time:** on a phone the disc itself is some `25` pixels wide from the kaiju's camera, by arithmetic, which is too small to act on. The kaiju's player now also sees a red ring as wide as its reach from `95` studs off, at least `1.2` seconds of walking before they are in it. Its owner reads `YOUR MINE GOT IT!` with the points, wherever they are looking.
- **Decision, answers:** a jump, anything thrown within reach of it, a tower that falls on it, the ground shaken by a big attack, or one of the pack that runs. None of those pays anybody.
- **Decision, the computer:** its kaiju notices one in two and walks round it for up to `5` seconds. Its cities lay four each for somebody who plays the kaiju alone.
- **Hypothesis:** commanders lay them where it will walk, and enjoy being right. Measure: the share of mines laid that the kaiju treads on. Under one in five, make them reach further; over three in five against a player, make them easier to see.
- **Hypothesis:** the player who is the kaiju starts to look where they walk and does not feel stuck. Measure: the share of mines dealt with by a jump, a throw or a big attack. If it stays near nothing after the first round, the warning is not saying enough.

## 2026-12-27 — The cities fight with you

- **Basis:** `tools/balance/`, not people. **n = 0 people.** 240 rounds on paper for each line, so a few points either way are chance. The retreat of the computer's kaiju is in both columns. The owner's rule: the kaiju must not get softer, so the city gets help instead.
- **Decision, help by the number of commanders** (`CityHelp`), against a person's kaiju only. An idle line builds a free unit, crews put up one wreck or mend one gun at a time, and they lay plates on the power station or the core once nothing has hit it for `6` seconds.

| Commanders | Free unit after | A gun every | A whole power station takes | What station and core feel of a blow | Kaiju's health |
| --- | --- | --- | --- | --- | --- |
| 1 | 30 s idle | 25 s | 200 s of calm | half | 1.7 times |
| 2 | 50 s idle | 45 s | 500 s of calm | 85% | 1.15 times |
| 3 or 4 | none | none | none | as before | as before |

| Who plays | Kaiju wins, before | After | Middle round, before | After | Close finishes |
| --- | --- | --- | --- | --- | --- |
| One against one, first round | 96% | 72% | 4:21 | 7:09 | 8% to 26% |
| The same, factory held from the start | | 63% | | 7:16 | 35% |
| One against two, first round | 75% | 66% | 6:26 | 7:07 | 34% to 37% |
| The same, factory held | | 65% | | 6:54 | 38% |
| One against four | 30% | 30% | 11:53 | 11:53 | 18% |
| Lone kaiju, first round | 92% | 94% | | 8:51 | 12% |
| Lone kaiju, two rounds won | | 82% | | 8:40 | 18% |
| Lone kaiju, four rounds won | 60% | 62% | | 8:44 | 24% |
| Lone commander, factory held | 36% | 29% | 9:09 | 9:29 | 27% |

- **Why the kaiju is tougher too.** With the help alone it won 41% of one against one. With help and no harder buildings it still won in four and a half minutes. Only the two together give a long, close round. With every guess a quarter out, the middle eight tenths of the answers run from 40 to 90% for one against one, and from 42 to 92% for one against two.
- **Decision, the factory from the second round as a commander on.** Same free tank as for capturing it. Rounds played as the kaiju do not count, because the guide has not taught them that yet.
- **Decision, a lone kaiju.** `SoloAiDamageScale` back to `2`. Each win makes the guns hit 8% harder and the cities grow faster; a loss above the first level takes two steps back. From minute four each city gets one gun a tier better every `45` seconds divided by the pace (`0.4` at first, `0.2` more for each win), and room for one more unit.
- **Total Destruction gets the units and the crews only.** The simulation does not play it. In a Core Attack that much alone takes one against one from 96 to 88% and one against two from 75 to 62%.
- **Guesswork:** how well people shoot, build and drive; how often a wreck lies within the kaiju's reach (45%); what a chase does (12% of the usual fire); that a person's kaiju goes for the nearest city as soon as it has evolved.
- **Hypothesis:** one against one is a fight. Measure: the owner's next ten rounds of it. Outside five to nine wins for the kaiju, change `KaijuHealth` for one commander by `0.15` a time. Never below `1`.
- **Hypothesis:** the kaiju does not feel softer. Measure: ask. If breaking a power station feels like hitting a wall, raise `Armour` to `0.6` and lower the crews' plates first, not the kaiju.
- **Hypothesis:** commanders notice the help. Measure: ask after the round who built the last tank. If nobody knows, the notice is not enough.
## 2026-12-27 — Less work for what nobody is looking at

- **Basis:** the last measurement on a fast Mac, about `138` ms of client script in every second of a fight in a city, and a reading of everything that runs every frame or on a short timer. n = 0: none of this has been measured in Studio yet. Pure functions timed in Lune on the check machine: the lane keys of `40` cars `3.6` to `0.9` µs a frame, the shop's counts `18` to `4` µs a step, the list of what `24` units can shoot at `117` to `7` µs, and which of `90` buildings are in the way `208` to `39` µs with Lune's own CFrame.
- **Decision, out of the picture.** `InView` is a cone round the whole screen with `8` degrees to spare. Vehicles, guns, the pack, cars, birds, fish and the factory line outside it are moved every third frame, by the time that has gone by, and the pack every sixth once it is behind the camera, as before. Vehicles, guns and cars within `60` to `70` studs are always moved, for their shadows and for turning round.
- **Decision, looks and moves apart.** What is only looked up goes by a clock: the kaiju's news, the map's goal, the clock and the build tray `10` times a second, the attack buttons `15`, a weak spot's light, the shield, the rampage card and an idle heart `20`. What moves on the screen still moves in every frame.
- **Decision, on the server.** A computer-run gun with nothing to shoot looks about only within `1500` studs of a player, of what they are watching or of the computer's kaiju. Its aim is unchanged: it still looks for targets five times a second.
- **Hypothesis:** client script falls by a quarter to a third in the same fight, and nobody notices anything late at the edge of the screen. Measure: the same fight as last time in the script profiler, before and after this branch, and then the camera thrown round with a mouse in a street full of cars. If anything is seen to jump, raise `SPARE` in `InView` to `15` degrees before undoing anything.

## 2026-12-27 — The kaiju can roar

- **Basis:** the owner's wish that both sides can show off. No playtest yet. Every number is provisional and stands in `RoarRules`.
- **Decision, what it is for.** Mostly for fun. It hurts nothing: tanks, gunships and robots within `170` studs that see it hold their fire and back away for `1.5` seconds, its young within `200` run `1.35` times as fast for `4`. Whoever sits at a wheel or a gun is never made to do anything. Once in `12` seconds.
- **Decision, the price.** The city hears it as far as the warning of the computer's kaiju (`HearRoar`), so it ends any sneaking.
- **Decision, the victory roar.** Within `4` seconds of a building, a commander or a core it is longer and louder and adds one to the chain, once for each.
- **Decision, the computer's.** At a city that it sees for the first time, on its way back from a rest and over a beaten commander, `40` seconds apart at least.
- **Checked:** Lune tests of the rules. Not yet seen in Studio.
- **Hypothesis:** children press it for the fun of it, and still when they know what it does. Measure: `Roars` a round, and whether somebody laughs. Under three a round after the first, it is too hard to find: look at the button before the numbers. If it is pressed the moment it is ready all round long, the flinch is worth too much: `1` second.

## 2026-12-27 — A commander can taunt the kaiju

- **Basis:** the owner's wish that both sides can show off. No playtest yet. Every number is provisional and stands in `TauntRules`.
- **Decision, what it is.** One of four short poses, made from the joints in code, on foot and standing still. A step, a shot or a hit ends it. It takes D-pad left from SWAP, which keeps R1. On a touch screen its button is there only after `0.8` seconds of standing still with nothing else to press.
- **Decision, what it pays.** Within `220` studs of the kaiju and in its sight, for at least a second, and then alive for `8`: `25` points, once in `60` seconds. That is under a third of a machine gun, so nobody can live off it.
- **Decision, the lure.** The computer's kaiju goes for them for `10` seconds, or until it has struck at them once, and takes no notice of any more for `30`. It wants them more than a core, and less than one that is nearly down. While it runs or rests it does not care.
- **Checked:** Lune tests of the rules and of the kaiju's choice. Not yet seen in Studio.
- **Hypothesis:** brothers do it at each other, and one keeps the computer's kaiju busy while the other repairs. Measure: `Cheeky` a round, and whether anybody says "distract it". If a city is saved by it over and over, raise `LureRestSeconds` to `45`. If nobody does it twice, it is too dangerous or too hidden: ask which.

## 2026-12-27 — Music that follows the fight, places that sound like themselves, and heavier blows

- **Basis:** the owner's wish. Nobody has listened to it yet: recordings were chosen by title, description, length and measured loudness (`ffmpeg`, `ebur128`). Every number is provisional and stands in `SoundRules` and `SoundBeds`.
- **Found on the way:** the old city and country sounds were played at about `-60` and `-57` LUFS, which nobody can hear, and the city recording starts with about `21` seconds of near silence. Helicopters were as good as silent.
- **Decision, music.** Four tracks: lobby, calm, tense, last. It heats up after `0.8` s and cools down after `9` s, and then not within `18` s of the last change. Borders differ on the way in and out (`110` and `240` studs beyond a city, `25%` and `33%` of the kaiju's health, `30%` and `38%` of a core). Two tracks at most, during a change of `2.4` s. Under an alarm it drops to `30%`.
- **Decision, it does not tell on the kaiju.** Whoever is not the kaiju hears music by `KaijuIntel`, which is what the map shows them.
- **Decision, no new switch.** There has never been a setting for music alone, only Sound (100, 50 and 0%). Music obeys that. One of its own is the owner's to decide.
- **Decision, places.** One of fourteen at a time, by where the camera is. On The Moon a low-pass at `850` Hz stands in for having no air, about `4,300` Hz in a dome that has lost its air, because that is where the fight is. Buttons, alarms and music are not muffled.
- **Decision, room.** At most `24` recordings: `5` kept for music and places, at most `11` for engines and the like, the rest for effects. What matters least and is quietest gives way.
- **Audio system:** still `AudioPlayer`, `AudioEmitter` and `Wire`, which is what Roblox recommends. A sound without a place now goes straight to the output and no longer drifts away as the camera moves.
- **Hypothesis:** players notice that the music has changed because something happened, and never that it restarted. Measure: ask after a round what the music did. If two in five cannot say, shorten the change to `1.5` s; if anybody mentions it jumping about, `least` goes up to `30` s.
- **Hypothesis:** the kaiju feels heavier when it has grown. Measure: ask testers which of two smashes was the bigger kaiju's. No better than a guess: the exponent in `PitchOf` goes from `-1.6` to `-2.2`.
- **Hypothesis:** the music does not hide what players need to hear. Measure: ask commanders what warned them of the kaiju. If alarms and footsteps are not among it, music goes down by `3` dB.

## 2026-12-28 — A first round shows one thing after another

- **Basis:** a review of the screens by somebody new to them, which counted five orders in the first twenty seconds and then only errands until the kaiju came. No playtest yet. Every number is provisional and stands in `FirstRound`.
- **Decision, who is new.** Whoever has not been to the end of a round on this server (`HasPlayedRound`) and has not switched the card off. Everybody else keeps the order they had.
- **Decision, a commander.** Factory, tank and guns, the first young, a treasure, then the wild places and supply crates. The treasure comes `8` seconds or more after the young arrived, once none are left; at `78` seconds with three guns if no young come ahead, as with a person for a kaiju; and at `110` seconds whatever is unfinished. The rest follows when a treasure has gone, or after `100` seconds, `150` for whoever is within `500` studs of one.
- **Decision, the quiet minute.** For `60` seconds one card, one marker with a name and no line across the screen. The kaiju close to the city, or evolved, ends it.
- **Decision, a kaiju.** Its buttons until the first evolution, then a treasure, then the rest. There are no small goals in a first round (see the next entry).
- **Decision, for everybody.** The goals to send a scout and to fly to a roof are gone. With the kaiju within `1,250` studs of the core (`900` while it is young) the card sends nobody to a treasure or a wild place, unless a treasure is within `300`.
- **Checked:** Lune tests of the order, second by second. Not yet seen in Studio.
- **Hypothesis:** new players do more of what the card says when it says less. Measure: of new commanders, how many have the factory by `0:50`, three guns by `1:30` and go for a treasure in their first round, and whether they come back for a second. If fewer than half go for the treasure, look at the way there before the timing. If anybody asks "what now?" in the first minute, it is too quiet: bring `QuietSeconds` down to `40`.
## 2026-12-28 — The night's work, played on paper

- **Basis:** `tools/balance/`, not people. **n = 0 people.** 400 to 700 rounds on paper for each line, so three points either way are chance. It now knows rams, mines, the jackpot, the heart, falling towers, climbing, taunts, treasures, goals, half food while resting, the long sprint and all twists but LOW GRAVITY.
- **Found:** the night helped the kaiju. Without any change it won 82% of one against one, 89% of one against two and every first round alone. Goals, the heart, food while resting and the sprint did that. Rams, mines and the jackpot take back 3 to 9 points.
- **Decision, a core in one against one.** A fist counted for 16%, and a core took 71 to 96 seconds from full to its heart with nobody there and 155 with a commander. `Armour` for one commander from `0.5` to `0.6`: 59 to 80 seconds, and 118.
- **Decision, what wins that back.** `KaijuHealth` from `1.7` to `1` for one commander and from `1.15` to `1` for two, which is what it has in every other round. For one commander a gun every `10` seconds and not `25`, a free unit after `10` idle seconds and not `30`. For two `Armour` from `0.85` to `0.6`.
- **Changed after that, for the feel of it.** A gun that stands again ten seconds after it was wrecked makes wrecking it pointless, and the owner's child asked to be able to destroy guns for good. So one commander gets a gun every `15` seconds, a third as strong as a new one, and a free unit after `15` idle seconds. On paper the kaiju then wins 48, 60 and 65% (weak, average, good) and a round lasts 5:51. A lean to the kaiju is what the owner has asked for four times, and SWAP SIDES gives both a turn at it. The table below was made before this change.
- **Decision, the second city of a lone kaiju.** The first to fall gives each of the others four better guns at once and room for one more unit (`CityGrowth.AfterFall`). The three cities cost it 35, 87 and 95% of its health, and no longer 35, 50 and 54%. The last city's own extra is not in here.
- **Decision, THE BIG ONE.** The kaiju's health in it from `0.85` to `0.95`: four commanders won three in four.
- **Decision, out of the fight.** `25` seconds at the most and not `30`.

| Kaiju wins, average players | Round 1 | Round 4 | Round 5 | Length of round 1 |
| --- | --- | --- | --- | --- |
| Lone kaiju | 90% | 85% | 88% | 8:01 |
| Lone commander | 34% | 35% | 58% | 9:57 |
| One against one | 55% | 61% | 71% | 5:53 |
| One against two | 53% | 50% | 51% | 7:35 |
| One against four | 60% | 47% | 33% | 10:43 |

- **How sure:** with every guess a quarter out the middle answer is 50% for one against one, 50% for one against two and 52% for one against four, and eight tenths of the answers lie between 25 and 77%, 25 and 81%, 19 and 85%.
- **Not known:** Total Destruction gets the quicker crews and units for one commander too, and the simulation does not play it.
- **Not reached:** one against one lasts six minutes and not nine. One core that takes two minutes leaves no more than that. The longest walk is 42 seconds, and 55 on Storm Island. A faster kaiju would be out of reach of whoever chases it, so nothing is changed.
- **Found on the way:** NIGHT RAID says that guns see half as far, but only crews of vehicles do (`UnitSenses`). Mines go on making the kaiju stumble after they have done all the harm they may.
- **Hypothesis:** one against one is even and the core does not feel like a wall. Measure: the owner's next ten rounds of it, and the time from the first blow on a core to its fall. Outside three to seven wins, change `GunSeconds` for one commander by `5` a time. Over 130 seconds, raise `Armour`.
- **Hypothesis:** a kaiju with less health in one against one does not feel softer. Measure: ask. If it does, put `KaijuHealth` up by `0.15` and `GunSeconds` down to `7`.
- **Hypothesis:** a lone kaiju notices that the second city is harder. Measure: ask which city was hardest. If they say the first, `AfterFall.Steps` goes to `6`.
## 2026-12-28 — LAST STAND, the finale of a round

- **Basis:** a critic's reading of a lone kaiju's round ("City three has nothing new and nothing threatens it") and a simulation. **n = 0 people**, built on commit `e814842`. Every number is provisional and stands in `LastStandRules`.
- **Decision, when.** `5.5` seconds after all cities but one have fallen, once a round, with at least `75` seconds left. A round that had one city from the start has none, so one against one never does. Total Destruction has it too: a city falls there as well, and nothing in it needs a core.
- **Decision, what comes.** The last city's wrecked guns are put up again one by one, except within the usual distance of the kaiju. Units without a commander go for the kaiju for `80` seconds. Free ones set out in waves `10` seconds apart: nine against a lone kaiju, six with one or two commanders, two with more, four against the computer's kaiju. None are added while `18` units are alive. Its aircraft are down for `40%` of the usual time and fly out `700` studs to meet it.
- **Decision, what the kaiju gets.** Both big attacks are ready at once and then need `60%` of the usual wait, and what it breaks counts `2` for its chain. The computer's kaiju has the same.
- **Decision, a commander's own units** stay under their orders, and what is sent for free takes no place in their factory.
- **Left out:** searchlights and flares at night. The game has none, and this was to be made from what there is.
- **On paper** (`tools/balance/last_stand.luau`, `480` rounds each way; two runs can be `4` points apart). The simulation leaves out the limit of `18` and what the double chain is worth.

| Who wins (the kaiju's share) | Without | With |
| --- | --- | --- |
| Lone kaiju, first round, very weak player | 76% | 75% |
| Lone kaiju, first round, weak player | 87% | 82% |
| Lone kaiju, first round, average player | 95% | 96% |
| Lone kaiju, first round, good player | 100% | 100% |
| Lone kaiju, level 1 | 81% | 83% |
| Lone kaiju, level 3 | 62% | 66% |
| Against two commanders | 66% | 62% |
| Against four commanders | 28% | 25% |
| The computer's kaiju against two | 8% | 11% |

- **It is no more dangerous than before, on paper.** Once one city is left, the average player falls below half health in `68%` of rounds and below a quarter in `21%`. Without it that is `76%` and `22%`. What the kaiju gets makes up for what is sent. So it changes what the last city looks and feels like, and not who wins. If it should bite, `WaitTimes` is the number to raise, to `0.8`.
- **Checked:** Lune tests of the rules and of the service through whole rounds. Not yet seen in Studio.
- **Hypothesis:** children tell somebody about it afterwards ("they sent everything at me"). Measure: ask what the best moment of the round was. If fewer than two in five name the last city, the waves are too thin or come one at a time: `WaveSeconds` to `6`.
- **Hypothesis:** it is a thrill and not a punishment. Measure: how often a lone kaiju loses in the last city in its first round. Over one in four: the third wave goes.
- **Hypothesis:** the waves are seen coming. Measure: whether they turn towards the marker. If they walk on to the city without looking, it needs a sound from that side.
## 2026-12-28 — LAST STAND with one city, and a flare

- **Basis:** a critic's reading: one against one and one commander against the computer never had a finale, and for ten seconds nothing visible happened. A simulation. **n = 0 people**, built on commit `b18225e`. This replaces "a round that had one city from the start has none" above. Every number is provisional.
- **Decision, when.** `7` seconds after the shield is down, because that has news and an alarm of its own. In Total Destruction, once `35%` of the city is left. Still once a round and with at least `75` seconds left.
- **Decision, what comes.** A tank and an aircraft, and a tank `10` seconds later. No guns are put up again and the airbase keeps its usual pace: with both, the simulation moved 13 to 18 points towards the commander.
- **Decision, the computer's kaiju** turns on the tanks that come to the rescue for `10` seconds, so that its commander has time to breathe, and gets `15%` of its health back to make up for it.
- **Decision, to be seen.** A red flare where each wave sets out. The first wave starts `150` to `300` studs from the kaiju if something hides it from its eyes and from a camera behind it, and else from a road `330` to `520` studs away. The server does not know where the camera really is. The camera is never moved.
- **On paper** (`tools/balance/last_stand.luau`, `1440` rounds each way with one commander and `480` otherwise). The lure is a rough guess in it (`FightsRescuers`), and it knows nothing of the nearer start.

| Who wins (the kaiju's share) | Without | With |
| --- | --- | --- |
| One against one | 60% | 55% |
| One commander against the computer, level -1 | 40% | 36% |
| One commander against the computer, level 1 | 64% | 63% |
| One commander against the computer, level 3 | 85% | 85% |
| One against two | 54% | 43% |
| One against four | 60% | 47% |

- **One against two and one against four** now move 11 and 13 points towards the commanders. Their waves have not changed since the section above, so that comes from what else changed in the game since. For the balance lab.
- **Checked:** Lune tests of the rules and of the service. Not yet seen in Studio.
- **Hypothesis:** a lone commander feels rescued. Measure: whether they say or do something about the units that come (follow them, point at them). If not, `LureSeconds` to `15`.
- **Hypothesis:** the kaiju's player sees the first wave within five seconds. Measure: whether they turn towards the flare. If not, it goes up higher and hangs longer.

## 2026-12-28 — A finish worth shouting about

- **Basis:** a critic's read of the game: the last minute is flat, nobody is told who finished it, and nobody is the champion of a run. Nobody has played any of this yet: n = 0. Every number is provisional.
- **Decision, who finished it:** the server writes down the blow that brings the kaiju down, where it hurts it (`LastBlow`), and the last blow to the last city. A gun or a unit firing by itself is the city's doing and nobody's name. Somebody who has left is not named. It is stamped across the last look at the battle for `3.6` seconds and takes the place of `Kaiju defeated!` on the card.
- **Hypothesis:** players say out loud who finished it. Measure: ask after a round who gave the last blow. If fewer than three in five know, the stamp stays up longer.
- **Decision, the last minute (`LastMinute`):** `1.5` times, for everything that hurts the kaiju and for its blows on what the round is about, against people and the computer, in both modes. It is put on last. The most a single shot comes to is `3.75` times, on a floored kaiju, and one fall costs it `6%` of its health on top and not `4%`. What one falling house does to the next in Total Destruction is left as it was, or a city would run down by itself. Crews lay no plates; what a commander repairs still counts.
- **Hypothesis:** more rounds are decided in the last minute than on the clock. Measure: the share of rounds that run out of time, and which side wins those that end in it. Over `65%` for one side, that side's share goes down to `1.25`.
- **Decision, time running out:** the winner is unchanged, but the line on how near it was has both numbers: the reader's own core or the weakest city, and the kaiju's health. If only one city was left standing, the kaiju is told so.
- **Decision, a run of four:** warm-up, one surprise, double, THE BIG ONE. Hypothesis: a visit is shorter than five rounds, so most people left before the best one. To tell: how many of those who start a run are still there for its last round, against version 36.
- **Decision, a champion:** whoever won most of a run in which players met each other. Rounds somebody walked out of do not count, two against the computer have none, and level at the top is a draw. Hypothesis: a title that can be lost brings two players into the next run. To tell: how often a run between two is followed by the first round of another.
- **Decision, the wait after a knock-out:** always 15 seconds for the only commander. Hypothesis: 30 seconds of watching the city fall alone is when they leave. To tell: whether lone commanders still leave while they are down.
## 2026-12-28 — What the big moments sound and feel like

- **Basis:** reading the code, and tests of its rules. **Nobody has listened to it or held a controller with it yet: n = 0.** Every loudness, pitch, length and pattern is provisional.
- **Found:** every kaiju's sounds were at the lowest pitch from the start, as its body's own size was counted in. One footstep in three was dropped by the limit on how many may sound at once. About 22 calls shared one siren that rests for five seconds, so `GRABBED!` could be silent.
- **Decision, room for what is big** (`SoundRules.Big`): under it, small sounds and loops step back for up to a few seconds. Nothing is cut off, and there are still at most 24 at once.
- **Decision, the siren is for cities.** Danger to the player, bad news, a critical core, the last minute and the last stand have sounds of their own, all made of recordings already in the asset register.
- **Decision, rumble** (`RumbleRules`): a pattern for each kind of blow, one at a time, and the bigger one wins. Small ones may take `30%` of the time in the long run. Reduced effects turns rumble and camera shake off altogether, as before.
- **Hypothesis:** players know what has happened without looking. Measure: play `Danger`, `Alarm`, `BadNews` and `CoreCritical` to five players after a few rounds and ask what each is. If fewer than three get one right, it changes.
- **Hypothesis:** the kaiju feels enormous on a TV and is still clear on an iPad. Measure: the same round on both, and ask what was hard to hear. If steps are missed on the iPad, their middle layer goes up before the low one.
- **Hypothesis:** nobody turns the rumble off. Measure: ask after ten minutes on a controller. If it tires anybody, `SmallShare` goes to `0.2` first.

## 2026-12-28 — Commanders together against the computer, and a first round as the kaiju

- **Basis:** `tools/balance/`, not people. **n = 0 people**, on commit `05070fd`. 400 rounds for each figure, so five points between two of them can be chance. Weak, average and good are `0.25`, `0.42` and `0.6` of one to a player.
- **Found, the lab was wrong.** It had the computer's kaiju change cities every second that it was hurt, and it spent the round walking. The real one (`KaijuMind`) does so once in `22` seconds, not back within `45`, only to a city with no more guns, and never from tanks. The lab now has that, its quicker blows when it is hurt or there are many guns, its flanking, and its time in a city counted from when it sets out. With the same numbers it then wins `20%` against two and not `2%`.
- **Found, what two lacked.** Somebody alone has a level that follows their wins (`SoloTuning`). Two or more had none, and the kaiju had the usual health against them, while whoever is not attacked gets their city ready in peace.
- **Decision, health** (`TeamTuning`): `1.4`, `1.7` and `2` times the usual for two, three and four. Every round won or lost together moves it by `0.08`, three steps at most. Not in Total Destruction, which the lab does not play.
- **Decision, no dawdling** (`HurrySeconds`): with less than `170` seconds left for each city that stands it wrecks one stop in a city, changes to no other and does not run away. With the lab put right `55%` of rounds against four went to the clock, and now `7%`.
- **Decision, a lone kaiju:** the cities' first damage from `0.9` to `0.8`, and `12%` more for each level, not `8%`. The second city and the last stand stay as they were. The cities cost an average player `33`, `77` and `88%` of their health.

| The kaiju wins | Weak | Average | Good | Length, average |
| --- | --- | --- | --- | --- |
| Lone kaiju, first round, before | 61% | 82% | 95% | 8:33 |
| Lone kaiju, first round, now | 72% | 90% | 96% | 8:28 |
| Lone commander, first round, before | 64% | 40% | 22% | 10:17 |
| Lone commander, first round, now | 54% | 42% | 21% | 9:12 |
| Computer against two, before | 6% | 2% | 1% | 13:00 |
| Computer against two, now | 59% | 43% | 26% | 9:36 |
| Computer against three, before | 0% | 0% | 0% | 14:00 |
| Computer against three, now | 55% | 45% | 26% | 12:06 |
| Computer against four, before | 0% | 0% | 0% | 15:00 |
| Computer against four, now | 57% | 40% | 27% | 13:35 |

- **"Before" is the lab as it was,** so most of the distance is the lab's mistake and not the game's. A very weak lone kaiju goes from `50` to `62%`. By level, `-1` to `3`, an average one wins `90`, `79`, `72`, `65` and `55%`.
- **How sure:** with every guess a quarter out, eight tenths of the answers lie between `12` and `79%` for two, `10` and `79%` for three, `8` and `65%` for four.
- **Not known:** whether commanders help each other. With `60%` of their time in the other's city the kaiju wins `38`, `36` and `32%`.
- **Hypothesis:** two brothers together find it close. Measure: their next ten rounds against the computer. Outside three to six losses, move the number for two by `0.1`. If no city falls in three rounds or more, look at the way it chooses cities first.
- **Hypothesis:** the kaiju does not feel like a sponge with twice the health. Measure: ask. If it does, take `0.2` off and shorten the pauses between its blows (`MaxDifficultyScale`).
## 2026-12-28 — Three, two and one against a person's kaiju

- **Basis:** `tools/balance/`, not people. **n = 0 people**, 800 to 1,500 rounds for each figure, equal skill. The lab now knows the last minute, and has LAST STAND with one city too. "Again" is any round after the first, in which the factory is theirs from the start, and is what two brothers mostly play. The older table that says 62% against two and 25 to 28% against four was made before the last changes; measured again, the odd one out was three, who got no help at all.
- **Decision, gun parts** (`CityHelp.CrateTiers`): against a person's kaiju every supply crate a commander opens makes the poorest gun of their city a tier better. The marker says GUN PARTS, and the crate says GUN UPGRADED! It is help they have to go out for.
- **Decision, a tougher kaiju** (`CityHelp.KaijuHealth`): `1.15`, `1.2`, `1.2` and `1.35` times the health against one, two, three and four. The parts alone took 12 to 30 points from it. Making up for them with health gives both sides something, and the kaiju is stronger in every one of these rounds than before.
- **Decision, the rest:** three and four also get a free unit and a gun put right now and then (every `60` and `90` seconds). Cores and power stations feel `68%`, `80%`, `85%` and all of a blow; it was `60%` for one and for two. For one, crews mend a damaged gun by `20%` at a time and not `35%`.

| A person's kaiju wins | Weak | Average | Good | Average, first round |
| --- | --- | --- | --- | --- |
| Against one, before | 43% | 55% | 58% | 58% |
| Against one, with the parts and LAST STAND but no more health | 40% | 38% | 39% | 50% |
| Against one, now | 46% | 51% | 54% | 64% |
| Against two, before | 36% | 45% | 47% | 45% |
| Against two, now | 50% | 53% | 49% | 56% |
| Against three, before | 60% | 66% | 62% | 66% |
| Against three, now | 48% | 53% | 48% | 48% |
| Against four, before | 42% | 46% | 49% | 46% |
| Against four, now | 46% | 54% | 47% | 52% |

- **Not reached:** two weak players against each other (46%), and a first round of one against one (64%), where the commander still has to take the factory. Whatever a city does by the clock costs a slow kaiju most.
- **Unsure:** how many crates people really open. The lab has an average commander at about half of them. If they open far fewer, the kaiju is too strong. Measure: `GUN UPGRADED!` for each commander in a round. Under three, take the health down again before anything else.

## 2026-12-28 — NIGHT RAID, and what the lab says of it

- **Basis:** `tools/balance/`, **n = 0 people**. The lab now lets one twist be played by itself, and guns lose sight in the dark.
- **Found:** the sentence was only true of the crews of vehicles. If guns simply saw half as far, a kaiju would win 74 to 80% of these rounds against two to four commanders.
- **Decision** (`RoundTwist.GunSees`): in the dark a gun makes out the kaiju from half as far, `75%` in the finale. One that was hit in the last five seconds, or had it in its sights in the last six, keeps it. And once the kaiju hits a power station or core, every gun of that city sees it as by day, until fourteen seconds after the last blow. Fliers and young are found as ever. Whoever sits at a gun has their own eyes.
- So the dark is for sneaking up and for breaking guns one by one, and a siege is lit. Both sentences say so.

| Kaiju wins, island, average players (800 rounds each) | No twist | PACK ATTACK | NIGHT RAID |
| --- | --- | --- | --- |
| One against one | 54% | 62% | 53% |
| A person against two / three / four | 50% / 53% / 48% | 53% / 56% / 55% | 56% / 56% / 56% |
| The computer against one / two / three | 32% / 41% / 46% | 45% / 46% / 48% | 39% / 44% / 46% |

- With everything of this night in, NIGHT RAID against PACK ATTACK is 60% to 66% with one commander, 58% to 58% with two, 56% to 55% with three and 60% to 54% with four.
- **Guess in the lab:** a kaiju that walks about in a dark city comes near a gun that has not seen it once in twenty-five seconds.
- **Hypothesis:** a kaiju takes another way in at night. Measure: guns broken before the first blow on a power station, at night and by day. If it is the same, nobody notices the dark.

## 2026-12-28 — Mines after the eighth

- **Found:** a round's mines may cost the kaiju `20%` of its health, which is eight of them. The ninth still paid its owner up to `60` points and held the kaiju up for `1.3` seconds, three in every eight.
- **Decision** (`MineRules.Bites`): from then on a mine does no harm, pays nothing and trips the kaiju for `0.5` seconds. It still stops one of its young. Its owner reads YOUR MINE TRIPPED IT! IT IS USED TO THEM NOW.
- **Why not nothing at all:** they are still `40` points, and a trap that somebody has paid for has to do something. A trip buys a moment to get away, and nobody can live off it.
- **In the lab** (800 rounds each, one to four average commanders) it moves who wins by no more than 3 points, which is within the noise.
- **Hypothesis:** few rounds get that far. Measure: rounds with more than eight mines gone off. If it is one in four, the cap is too low for two or more commanders.

## 2026-12-28 — Total Destruction in the lab

- **Basis:** `tools/balance/`, 800 to 1,500 rounds a line, average players, factory from the start, **n = 0 people**. The lab now plays it (`ruin = true`): `World.Flatten` takes the real city down building by building, with neighbours, and the round uses the time that takes.
- **How far to trust it: less than the rest of the lab.** All of it hangs on how far a smash reaches. The box ends `107` studs ahead of a kaiju; the lab says people make use of `60`. With `34`, every line against several cities falls by 10 to 30 points.
- **Found:** Total Destruction left out the kaiju's extra health against several commanders (`TeamTuning`, `CityHelp`), because the lab could not play it. Against one city a person hardly ever lost.
- **Decision:** the kaiju's health and the help for commanders are the same in both modes, except that a person against one commander has the usual health, and the computer's has `1.2` times its own against two and more. A blow counts for `0.6`, `1.6`, `2.6` and `3.4` with one to four cities (it was `1.2`, `1.6`, `2`, `2.4`). What a city does to hold up its core holds up towers only: a house still goes down at one blow, or the kaiju would feel soft. The only city falls at `85%` flat.

| Kaiju wins | Before (three and four with the extra health already) | Now | Length now |
| --- | --- | --- | --- |
| A person against one | 93% | 65% | 5:49 |
| A person against two / three / four | 60% / 35% / 44% | 48% / 39% / 51% | 7:26 / 9:23 / 11:09 |
| The computer against one | 57% | 33% | 9:16 |
| The computer against two / three / four | 40% / 22% / 20% | 54% / 51% / 46% | 8:31 / 11:31 / 14:41 |
| A lone kaiju | 78% | 82% | 8:59 |

- **The clock** decides 1% of these rounds.
- **Still outside 35 to 65%:** a lone kaiju, which is easier still in a Core Attack and gets harder with every round it wins, and by two points the computer against one, which gets easier with every round it loses.
- **How to tell in play:** seconds from the first blow on a city to its fall. The lab says about `210` with one city and `70` to `100` with more. If it is half as long again, the reach above is wrong and the kaiju needs more help against three and four.

## 2026-12-28 — LAST STAND in the last minute: left as it is

- **Question:** the kaiju's blows count `1.5` times in the last minute and its big attacks come back after `0.6` of the wait in a last stand. Do both at once decide rounds?
- **In the lab** (800 rounds a line) both are on at the end of 12 to 15% of rounds between people, and the kaiju wins at most 5% of those: it is the commanders who gain, as all harm to the kaiju counts for more too. Without any last minute at all no line moves by more than 3 points. So it does not come near one round in ten, and nothing was changed.
- **Where to look first if people disagree:** the computer against four, where both are on in 34% of rounds and the kaiju wins 45% of them.

## 2026-12-28 — Sooner to the first shot and the first smash

- **Basis:** a newcomer's round followed second by second on an iPad, and a second critic: a commander's first minute is errands, and a kaiju walks 20 to 40 seconds before it breaks anything. Every number is provisional.
- **Decision, young.** Three come for a new commander at `20` seconds once the factory is theirs, at `35` whatever happens, `60` studs or more away (`EarlyRaid.Greeting`). Each has `12` health, two hits, `0.7` of the pace and `0.4` of the bite, and leaves a commander half their health. Only against the computer's kaiju. The later waves stay as they were, and the treasure now waits for three guns or `110` seconds.
- **Found on the way:** a kaiju woke facing any city of the round, while its lair only opens towards cities and the towns lie between them. The way to a town was `1,105` to `1,900` studs, and up to `800` longer through the wrong gap.
- **Decision, the walk.** Somebody new faces the gap with the shortest way to a town and starts `90` studs short of the edge of the lair's floor. That leaves about `985` studs on The Moon, `1,040` from Storm Peak, `1,180` from the quarry and `1,740` in The Deep. None is under `900`: that takes a town moved, which is the map's designer's to decide.
- **Decision, errands.** No wild place wakes while a treasure is open, until `120` seconds. This also takes the first `85` seconds of wild places from the computer's kaiju.
- **Decision, words on the dial.** Not NEXT FORM IN 52: when the time is up the kaiju still has to eat, and only then does all of it count.
- **Checked:** Lune tests of the rules, the distances and the ground at the new starting points. Not yet seen in Studio.
- **Hypothesis:** new players act sooner. Measure: seconds to a commander's first hit (under `40` in most first rounds) and to a kaiju's first broken building (under `30`, The Deep apart). If new commanders leave the factory to chase the young, let them come only once it is taken.

## 2026-12-28 — One more round

- **Basis:** a second critic's read (`7.5` of 10). Nobody has played it yet: n = 0. Every number is provisional.
- **Decision, the next round is the default (`GoOn`)** *(taken back in version 38: see what the owner found playing version 37)***:** whoever played to the end and has pressed nothing by nought is in the next round on the side they had, in the way PLAY AGAIN does it. The server decides and marks it on the player, so the clock can say NEXT ROUND. If the other of two pressed SWAP SIDES, they change places. The device sends anybody who touches nothing for `85` seconds to the lobby. The server looks as well: without one request or step in a whole round, nobody is taken along.
- **Hypothesis:** more people play a second round. To tell: the share of players in a round who are in the next one, and how many of those leave in its first minute, who did not want it.
- **Decision, a named promise:** the server draws the surprise of the next SURPRISE ROUND while the results are up, by the usual rules (never one of the last round), and the round gets that one. It has to fit every map somebody has voted for, and is drawn again as soon as it does not. Going in and out of the line does not draw another. DOUBLE TWIST and THE BIG ONE keep their own names.
- **Hypothesis:** a name brings more people back than `SURPRISE ROUND`. To tell: the share that goes on after a warm-up, against version 36.
- **Decision, the last heart (`RoundService.HoldWin`):** the win is decided when the heart comes out of the last core, and the round ends when it lands. It is thrown by itself after `3.5` seconds, and after `8` the server ends the round whatever has happened. Until then nothing hurts the kaiju, the clock does not end it, and the core stands and cannot be broken or mended by anything else. A kaiju that leaves has won as well. The same for the computer's.
- **Hypothesis:** the throw is remembered. Measure: ask what the last thing was that happened. If fewer than half say the heart, the core falls at once again.
- **Decision, a record for the server (`FlightBook`):** the server measures every flight and keeps the longest, with the name. Under `100` metres is no record. A flight after a crash is moved by the player's own device, so no more than `600` metres of it is believed. A round of MEGA FLING or LOW GRAVITY counts like any other.
- **Hypothesis:** being knocked out hurts less with something to beat. Measure: whether anybody says the number out loud.
- **Decision, words after a loss:** without a commander in the round the headline is THE CITIES HELD! Two titles that sound like winning have another name in a lost round: UNSTOPPABLE is DOMINO MASTER, and CITY CRUSHER is ONE BITE SHORT. The computer still gets easier after a loss, and that is not said. That it fights back after a win still is.
- **Hypothesis:** at twelve, being told that it will be easier feels like being let win. To tell: ask, after a lost round against the computer, whether the next one will be easier, and whether they mind.

## 2026-12-28 — The lobby deck is dressed

- **Basis:** a reviewer called the lobby "a bare grey deck". Nobody has seen the result: n = 0 people, and it has not been opened in Studio. It was laid out from the numbers in `LobbyDeck` and looked at only as a plan and a side view drawn from them.
- **What was added:** paint (lines to the pad, a hold bar, a landing mark, lanes to the glass deck and the seats, a clawed footprint and claw marks), a flight line with a parked gunship, a motor pool with a buggy, stores, a control room behind the gate, a radar and a flag in the far corners, and rocks round the four plinths. All from parts and from props that were already in `src/world/Props.rbxm`. No uploads.
- **Cost:** 277 parts against a limit of 450, six lights against eight, one of them with shadows (the pad's). It is a model of its own, `LobbyDressing`, that streams in after the deck, so the pad never waits for it. Nothing moves on the server. `tests/lune/lobby_dressing.luau` runs the real `LobbyDeck` and fails if anything is in the way to the pad, in a station, through a rail, or painted on other paint.
- **Hypothesis:** a stranger walks about for a minute and still finds the pad at once. Measures: seconds from arriving to stepping on the pad (it must not go up), and whether a tester names anything on the deck without being asked.
- **Seen in Studio on 28 December:** by day the deck reads as a place, the pad and its gate stay the brightest thing on it, and the control room sits well behind the gate. Taken out: the canvas over the gunship, which looked like a black box. Changed: the footprint is dull now (it shone like a puddle), and the windows are darker (they burnt out to white). **Not known:** the frame rate on a real phone.

## 2026-12-28 — An outpost outside every lair

- **Basis:** three critics said the same, "something to smash within ten seconds". The first town is `985` to `1,740` studs from where a new kaiju starts, 20 to 35 seconds of empty walking. Nobody has played this and nobody has looked at it in Studio: n = 0. It was laid out from the numbers in `WorldPlan`. Every number is provisional.
- **Decision:** five small buildings beside the way out that leads to a town soonest, `395` to `439` studs from where a new kaiju starts, with the first wall at `343` to `381`. All are kinds the towns, airbases and moon camps are made of. None takes more than two smashes, and one or two in each are tall enough to topple (`TimberRules`). Nothing explodes: the game has fuel tanks, but none that go off by themselves.
- **What it pays:** `3` energy a building, the least any building pays, so `15` of the `140` for the first evolution (11%). Five in a row also pay the `2` of the first step of the chain (12%). That comes out of what chains may pay on the way to an evolution anyway.
- **It is not a town.** It is not on either map, it has no name of its own, no challenge asks for it, no commander is paid for it, and the computer's kaiju does not count it among the places it picks from. That one flattens what lies in its way and no more.
- **The goal card** says SMASH THE OUTPOST! once a kaiju that has smashed nothing this round is within `290` studs of it, and goes on to the town after the first smash.
- **The ground** under it is filled up to one level and nowhere dug away, as the land drawn from far off lies only `2` studs lower.
- **Hypothesis:** a new kaiju breaks its first building within ten seconds of leaving the lair, and is less likely to give up on the way to the town. Measure: seconds from leaving the lair to the first smash, from a recording. The server's log has the time from getting control (`[H1] first_structure_hit`). If it is over ten for half of the new players, or they walk past it, it stands in the wrong place or does not look like something to smash.
- **Closed the same day:** a kaiju that was not new started in the middle of its lair and faced a city of the round, and saw no outpost. See "What the fourth critic found".

## 2026-12-28 — Three critics, one mark, and what was done about it

- **Basis:** three separate critics in one night (two Claude Opus, one Claude Fable), none of whom was told what the others had said. Each read the rules and looked at pictures. The second and the third both gave **7.5 out of 10**; the first of the week had given 6.5. This is expert opinion from readers, not a playtest: **n = 0 players**.
- **Decision, a finale for everybody.** LAST STAND and LAST MINUTE now come in every line-up, one city or several, a person's kaiju or the computer's.
- **Decision, something to do sooner.** A new commander has something to shoot after 20 to 35 seconds. A new kaiju sees itself get up and roar before it has the controls.
- **Decision, the next round is what happens if you do nothing.** Going back to the lobby takes a press. The next surprise is named on the results (`NEXT: LOW GRAVITY`), and is kept.
- **Decision, a heart in the fist decides the round when it lands,** not when it comes off.
- **Decision, the lobby is a place.** See the entry on the deck.
- **Kept against their advice, because the owner asked for them:** the special places away from the cities, the vote for Total Destruction, and the HIDDEN / NOTICED / SPOTTED plate, which is the only thing that tells a kaiju that sneaking works.
- **Not taken:** one button for a tap CHARGE and a held SPRINT (two actions on one button fail under a small thumb), and a camera cut in the middle of LAST STAND (it takes the controls away at the worst moment).
- **What they say a 9 needs,** and nobody here can give it: ten rounds by children that somebody watches, and a frame rate read off a real iPad. The first ten sessions after version 37 are for that. Measures: whether a second round is started, how long the first smash and the first shot take, and what a child says out loud.

## 2026-12-28 — Nothing is done again that is done already

- **Basis:** the owner saw frames drop on a PlayStation. Everything that runs in every frame or on a short timer was read again, and counted for a busy city of `40` units, `60` guns and `60` frames a second. **Counted by hand, not measured on any device.** n = 0.
- **Traffic.** Short of a car, with the streets full or none in reach: up to `60` cars cloned and destroyed a second. Now none: room is looked for first, `6` places at a time, `10` times a second.
- **Small map.** About `55` markers with `8` writes each, `10` times a second: `4,400` a second, and the whole map painted again each time. Now only what has moved or changed colour.
- **Rings of the two treasures and the wild place.** Out of sight `600` writes a second each, now none. In sight `1,200`, now up to `600`, which is the pulse. While their ground has not streamed in, `600` rays a second, now `80`.
- **Far woods.** `4,200` squares a second for ever, now none once they all stand, until the camera reaches another square. Squares without ground are tried again after half a second.
- **At a gun.** `3,600` reads a second to find it among all the guns, for each part of the game that asks in every frame. Now `120`.
- **Smaller ones.** Health bars `4,000` reads a second, now about `930`. The sights' list of the pack is set when it changes, not `60` times a second; so is the beam of a stare. A factory stand's prompt is found once, not `10` times a second.
- **Left alone.** The server: its loops already go by clocks of `5` to `20` a second and send an attribute only when it changes. Vehicles pushing cars aside, robots (there is only one) and the search for the kaiju's back cost little for what a change would risk.
- **Hypothesis:** fewer long frames on a PlayStation and an iPad in a full city, and nobody sees a difference. Measure: the same fight in the script profiler and the MicroProfiler before and after, on one of those two. If frames still drop, it is drawing and not script, and the next thing to look at is the number of draw calls.

## 2026-12-28 — How loud everything is

- **Basis:** the owner, after playing version 36: things that happen should be heard, "such as helicopters", and "the levels seem off". That is one group of players, n = 1. The rest is measurement: what a meter says, not what an ear says. **Nobody has listened to the result.** Every number is provisional.
- **What was wrong.** Rendered as version 36 played it and measured in LUFS (ITU-R BS.1770): a smash came to `-3.4` and the helicopter to `-30.4`, `27` lower. Through a loudspeaker that plays next to nothing below 250 Hz, which is what stands in for a tablet here, the helicopter was at `-63.6`: not there at all. Almost everything in that recording lies below 62 Hz. Only one aircraft and one ground vehicle had an engine, and only while they moved, so a gunship hovering over a city was silent. Submarines played the helicopter. The biggest blows went up to `14` dB over full, so the limiter pushed the whole mix down with every smash. The music was `22` under the effects on a tablet.
- **Decision, one list.** `src/shared/SoundLevels.luau` says for each of the 126 effects how loud it is (measured), how loud on a tablet (measured) and how loud it should be (by hand). `tools/sound/measure.sh` does the measuring, and the game works out the volume. `tests/lune/sound_rules.luau` fails if a sound has no level, or loses more than `12` on a tablet.
- **The order,** loudest first: a city falling `-7`; the kaiju's own blows `-8` to `-10.5`; explosions `-11`; the guns after it `-12.5` to `-17.5`; engines `-19` to `-24`; music `-20` to `-27.5`; places `-30` to `-38`. A step of the kaiju, twice a second for a whole round, is `-14.5` where it was `-6`.
- **Decision, engines** (`EngineRules`): the three nearest aircraft, two ground vehicles and one jet, and always the one this player sits in. What hovers never stops. What stands still goes off after `6` seconds, or `1.5` in the air. Each kind has its own recording, and each map its own aircraft.
- **The other faults like the helicopter,** found with the same measure: the hum under the domes and the bubbles in the reef. Both have other recordings now.
- **Hypothesis:** a player can say what is near them without looking. Measure: ask a tester on an iPad, with their back to it, whether a helicopter is there; and note who turns the sound off or down, and when.
- **Open:** the one Sound switch (100, 50 or 0%) is for everything. Whether music wants a switch of its own is the owner's to say.

## 2026-12-28 — What the fourth critic found, and playing the kaiju

- **Basis:** the owner, after playing version 36 with family: the kaiju is too weak, and "playing as them was not as rewarding as playing as the commanders"; and the submarine's missiles did little, so make them torpedoes "that blast and push everything away including the kaiju". A fresh critic (Claude Fable) then gave **7 out of 10**, and said much the same about the kaiju. Both are opinion. **n = 0 players on what follows**, and every number is provisional.
- **Decision, torpedoes (`AirstrikeRules.Volley.Submarine`):** three, `1.4` seconds apart, each marked `1.25` seconds before it lands. Each throws whatever is within `105` studs (`ShoveRules`). The first two push the kaiju, the last one takes it off its feet. The submarine keeps `215` studs above the sea floor, so it is seen from inside a dome.
- **Decision, hitting back (`AirstrikeRules.Bat`):** a blow in the last `0.8` seconds before a torpedo lands, facing it, knocks it away. A big attack or a slam in the last `1.1` seconds does the same all round, and blows bombs up in the air. Nothing can be done about the spaceship's shells or the rocks of a meteor shower. Two torpedoes back at the submarine sink it, and the next strike waits `60` seconds. The computer's kaiju tries it with `30%` of them. Played in Studio by hand: three of three came back with a press every `0.7` seconds, which may be too easy.
- **Decision, a strike is `5%` of the kaiju's health (`AirstrikeRules.Worth`),** never less than it was. It was meant to be a twentieth and had fallen to a thirtieth when the kaiju grew.
- **Decision, a bomb is why you climb (`ClimbRules`):** `4` seconds on its back sets one, it goes off `2.4` seconds later for `3%`, and whoever is still on is blown off with it. Shots from there count `1.5` times, not twice.
- **Decision, one clock for everything that stops the kaiju (`WeakSpotContract.SteadySeconds = 7`).** A spot, a mine, a ram, a bomb and a strike in a row kept a player from doing anything for up to `20` seconds.
- **Decision, a chain pays as you go (`Config.Rampage`):** `5`, `9` and `15` energy for its steps and `1%`, `2%` and `4%` of the health back. Feats pay too: a thing knocked back `12` energy, a submarine `25` and `5%` health, a climber shaken off `15` and `2%`. All of them together pay at most `35%` of the next evolution, and a climber pays only after `1.5` seconds on it and once in `30`, so that a friend cannot feed it by hopping on and off. The third evolution costs `320`, not `380`, and the rest after one is `40` seconds, not `60`.
- **Decision, a siege has beats (`CityRuin.StageOf`, `Config.Rampage.Feats.Cracked`):** the critic called hitting one core for two to four minutes the dullest part of playing the kaiju. A station and a core crack at `66%` and `33%`. Each crack readies both big attacks, pays `4` energy and keeps a chain alive. With a heal of `2%` as well the kaiju won `10` to `20` more rounds in a hundred on paper, so there is none, a core feels `30%`, `50%`, `66%` and `72%` of a fist (from `32%`, `55%`, `80%` and all of it, by how many cores there are), and a kaiju against four has a quarter more health, not a third.
- **Hypothesis:** nobody hits a core with nothing but SMASH any more. Measure: the share of blows on stations and cores that are big attacks, and whether a tester uses one within `4` seconds of a crack.
- **Decision, every player's kaiju wakes facing the outpost,** and its five buildings pay `7` each, `35` of the `140`. In one run in Studio the first wall fell `10` seconds after the first step, and `12` seconds after it the ring stood at `40`.
- **Decision, a twentieth is told (`TollRules`):** `-2%`, `-3%`, `-5%`, counted up over the kaiju's head while hits follow each other within `4` seconds.
- **Decision, a handicap that is said out loud (`ComebackRules`):** two lost rounds in a row to other players give `15%` more health or `250` points (`120` each in a team), three or more give twice that, and a win ends it. Only between players.
- **Decision, Brontide `1.1` and Maelgrim `1.16`** of the usual health, from `1` and `1.08`. In `tools/balance/rounds_versus.luau` (paper rounds, seeded) the kaiju wins this often. The last number in each cell is with the cracks:

  | | one commander | two | four |
  | --- | --- | --- | --- |
  | Brontide before, after | `54%`, `59%`, `56%` | `34%`, `51%`, `55%` | `42%`, `49%`, `46%` |
  | Maelgrim before, after | `63%`, `69%`, `65%` | `53%`, `56%`, `61%` | `45%`, `45%`, `57%` |
  | Tecton | `74%`, `81%` | `69%`, `68%` | `59%`, `74%` |
  | Perigon | `83%`, `78%` | `72%`, `82%` | `68%`, `78%` |

  The lab knows nothing of healing by chains, of hitting back or of the bomb, so the real kaiju is stronger than this.
- **A fault that made the kaiju feel light:** its hips are `33` studs up, so Roblox called it landed until it was `32` studs off the ground, and every throw and leap was cut off after `0.3` seconds. The same throw went `26` studs before and `97` after.
- **Hypotheses, and how to tell.** The kaiju is as much fun as the commander: ask both sides which they want to play next, and count SWAP SIDES. A torpedo is remembered: whether a child tells somebody about it. The bomb is worth the climb: how many climbs end in a bang. If the kaiju wins over `65%` of rounds between people once there are `20`, take the healing by chains down first.
- **Not done:** progress kept between visits (the owner has to want it), and a run watched with children.

## 2026-12-28 — What the fifth critic found

- **Basis:** a fresh critic (Claude Fable, not told what others had said) read the rules and the pictures of commit `d213291` and gave **7 out of 10**: playing the kaiju `8`, looks `8`, playing the commander `7`, clarity `7`, the first five minutes `7` (`8.5` as the kaiju, `5.5` as a commander), and reasons to play again `5`. Expert opinion from a reader: **n = 0 players**. Every number is provisional.
- **Decision, every commander has their factory from the first round.** Reaching and capturing it took a newcomer half a minute before anything happened. The first card is JUMP IN YOUR TANK. When the stand is far off it says to take a vehicle, and at the stand the parked buggy no longer takes the button that belongs to the stand.
- **Decision, the monster comes sooner for a lone newcomer** (`SoloTuning`): `78` seconds until it sets out in place of `120`, and `6` more a level in place of `15`. In the lab it stands before the city at `2:26` in a first round. Its first young wait until the commander sits in a tank, `40` seconds at the latest (`EarlyRaid`).
- **Decision, the ring pays after the third evolution** (`EconomyContract.FrenzyEnergy = 240`): a free rampage with the heal of a whole chain, as often as it fills. Before, the best-played minutes of a kaiju were the ones in which its meter was dead.
- **Decision, CHARGE is taught before GRAB CAR,** as one is an attack and the other a trick.
- **Decision, the bomb takes `5%`, not `3%`** (replaces the `3%` in the entry on the fourth critic). It costs a climb and six seconds on its back, and paid less than a mark with the laser pointer. A hit is told as health lost, `-650`, not as a share of it: a child reads a big number as big.
- **Decision, HIDDEN stays out of sight until something has nearly noticed the kaiju,** and the ground of The Moon is lit blue in the shade.
- **In the lab,** how often the kaiju wins against people with all of this, except that it knows nothing of the free rampages:

  | | one commander | two | four |
  | --- | --- | --- | --- |
  | Brontide | `56%` | `54%` | `56%` |
  | Tecton | `70%` | `61%` | `71%` |
  | Maelgrim | `55%` | `54%` | `64%` |
  | Perigon | `73%` | `72%` | `74%` |

  Against a lone commander the computer's kaiju wins `39%` of first rounds, and `15`, `27`, `39`, `53`, `58`, `70` and `68%` from the easiest step to the hardest. The ladder still makes a round harder with every win, so somebody who keeps playing ends up near the middle of it.

- **Hypotheses, and how to tell.** A new commander shoots at something within a minute: seconds from the start of the round to the first hit, from a recording. A kaiju with its third form keeps attacking: free rampages a round, and what it does with them. Nobody lands in the parked buggy at the stand any more: watch the first three testers there.
- **Not taken:** wins in Roblox's player list (the list is switched off on purpose, as it covers the clock on a phone), and a camera on the kaiju's face for a victory roar (every evolution shows it already, and turning the view in a fight takes the aim away).
- **Not done, and the biggest thing on the critic's list:** something that is still yours tomorrow. That needs saved progress, which the owner has to want.

## 2026-12-28 — What the sixth critic found

- **Basis:** a fresh critic (Claude Opus 5.6, not told what others had said) read the rules and the pictures of commit `c1e2e8a` and gave **7 out of 10**: looks `8`, playing the kaiju `7`, playing the commander `7`, the first five minutes `7` (`8` as the kaiju, `6` as a commander), clarity `6`, and reasons to play again `5`. Expert opinion from a reader: **n = 0 players**. A second reader went through the code and found three small faults, all mended.
- **Decision, a commander starts beside the vehicle stand** and not at the hub across the city, for the first `10` seconds of a round only. A newcomer is put in the tank as it is finished; a veteran finds it next to them and may want something else first.
- **Decision, the first young leave a tank half of its health** (`BroodContract.GreeterSpares`), as they already did with people. They are there to be shot at, not to take away the first toy.
- **Decision, an outline through the kaiju's back** for the station or the core that it is close enough to break (`SiegeOutline`). The critic's own idea, a camera further out over the shoulders, was built and looked at first. It hid as much as before and made the kaiju small, which is the last thing it should be.
- **Decision, the card never leads away from the kaiju** once it has been seen within `300` studs. Its young come first only when they are at the commander's feet.
- **Decision, the pack's price is shown as a share,** `40%`, with its icon filling up. ENERGY now means the ring in the middle and nothing else.
- **Hypotheses, and how to tell.** A new commander fires within `30` seconds: time to the first shot, from a recording. A kaiju player can say how nearly a station is down: ask them. Both provisional.
- **Not taken:** cores that shrug off fewer blows in one against one (they crack twice on the way now, and more damage would end the round too soon), sprint without a button on a tablet (the owner asked for the button, and two things on one stick go wrong), and an album of what somebody has met in one visit (worth little if it is empty again tomorrow).
- **Already so:** the climber's camera is `13` studs from them. The critic had seen a picture from a free camera.
- **For the owner:** a second city run by the computer in one against one, about a week's work, and saved progress, which both of the last two critics call the biggest thing missing.

## 2026-12-28 — The winner behind the results

- **Basis:** the sixth critic's last point: "The round ends on text over a dark lobby." Expert opinion, **n = 0 players**.
- **Decision:** whoever won is behind the results card, `2.4` seconds of them alone and then with the camera drawn back (`WinnerScene`). These are each device's own copies, made in the last `0.8` seconds of the finale, because the server clears the round and sends everybody to the lobby as before. Nothing about the round, the timer or the lobby has changed.
- **Decision, which picture:** a kaiju that won, in the ruin and with a roar; commanders in front of the one they brought down; commanders in front of the core that held, if time ran out; and a beaten kaiju by itself if no commander was there.
- **Decision, it gets out of the way:** walking for `0.3` seconds, or any button on the card, ends it. Reduced effects has no moving camera and no wait before the card.
- **Decision, how it finds its place:** of sixteen ways round and up to three distances, the one with level dry ground, nothing in front of the camera and the kaiju's head and body in view. If there is none, or a body cannot be copied, the results come over the lobby as they used to.
- **Fewer lines of news:** SPOTTED and LOST SIGHT at most every `20` seconds, provisional. The rest of the critic's "about ninety lines" was left: they are ranked already, one shows at a time, and most of them teach something once.
- **Hypothesis, and how to tell:** more players press PLAY AGAIN than before. Measure: rounds in a row in one visit, from the analytics that are there. Provisional.

## 2026-12-28 — What the seventh critic found, and driving

- **Basis:** a fresh critic (Claude Opus 5.6, not told what others had said) read the rules and the pictures of commit `e3d8230` and gave **7 out of 10**: playing the commander `8`, looks `8`, playing the kaiju `7.5`, the first five minutes `7.5`, clarity `6`, and reasons to play again `5`. Expert opinion from a reader: **n = 0 players**. A second reader went through the code and found five faults, all mended.
- **Observation, from the owner playing:** looking behind a vehicle and pushing forwards made it drive off backwards, "like there is an inflection point halfway". The reverse went by the angle between the nose and the wish alone: past `128` degrees it backed up.
- **Decision:** only a stick pulled back (`-0.3`) reverses. Pushed any other way a vehicle turns round first: a buggy spins at its full rate even standing still, a tank turns on its tracks, a helicopter keeps a fifth of its push while it comes round. On a keyboard W still goes where the bonnet points.
- **Decision, I'VE PLAYED BEFORE:** nothing is kept between visits, so everybody was a beginner at every visit. One press in the lobby starts them at the first surprise round and with a computer that has moved on one step. It is their word and costs nobody anything, so nothing checks it.
- **Decision, the outline through the kaiju's back is stronger** and shows how near the thing is to breaking by its colour.
- **Decision, the first young come up where the commander looks,** within `90` degrees, so that the first thing to shoot at is on the screen.
- **Not taken now:** fewer buttons on a touch screen, one order at a time, and an attack for each kaiju's last form that nobody forgets. All three are fair. They follow after planes that can be flown.
- **For the owner, again:** saved progress, and a second city run by the computer in one against one. Two critics have asked for the second by now.

## 2026-12-28 — Planes to fly, an airbase to take, a nest to wake

- **Basis:** the owner asked for all three: planes that are bought and flown with some skill, "a bit like the Ace Combat advanced mode" but not overcomplicated; the airbase as a place on the map that is captured, with its guns; and for the kaiju a nest that it captures and that sends out its own flyers. The plan and the controls are in `AIRBASES.md`.
- **Decision, how a plane flies:** lean over, then pull. Hard turns cost speed, boost runs out, and too slow means the nose drops. Whoever lets go comes level, and is helped up from the ground. So a beginner stays in the air, and a good pilot turns inside a bad one.
- **Decision, what it does:** a gun of `8` a round with a reach of about `620` studs, and two missiles every `6` seconds after a lock of `0.8`. Measured with `tools/balance/jet_pilot.luau`, where a made-up pilot flies the real flight model at a walking kaiju: about `5` a second for a beginner and `13` for somebody very good. A tank with somebody in it does `30` when every shot hits, about a third of that in practice. A plane is not a stronger tank. It is safer, quicker, and a different thing to be good at. All of it provisional. **n = 0 players.**
- **Decision, the airbase starts closed** in a city with commanders and pays `200` points (`250` since the change below). This takes the computer's two aircraft away from them until somebody goes there, so it does not make the kaiju weaker.
- **Changed the same day, after playing it on paper** (`tools/balance/air.luau`, paper rounds, seeded; what people do in it is guessed). A plane was the worst thing a commander could spend points on: about as much harm as on foot, for `120` points and the time to get there. And half a minute on the way to the airbase, early on, was half a minute without new guns. Both made the kaiju win `10` to `30` points more often.
  - A plane's bullets do `20` to a kaiju (`10` to its young) and its missiles `140` each: about `13` a second for a beginner and `33` for somebody very good. That is what somebody at a good gun does.
  - The computer's pilots carry missiles of `28`, from `17`, and the airbase pays `250` points.
  - The card sends a commander to the airbase when there is nothing they can afford, and else after shopping.
  - The computer's kaiju has `6` to `11%` less health than in version 37, because it wakes nests as well.

  How often the kaiju wins, in percent, before airbases, planes and nests and with them (Brontide, Tecton, Maelgrim, Perigon):

  | | Version 37 | Now |
  | --- | --- | --- |
  | One against one | 48, 61, 51, 69 | 59, 72, 63, 80 |
  | One against two | 50, 66, 53, 76 | 59, 71, 58, 81 |
  | One against four | 59, 70, 56, 76 | 60, 71, 61, 79 |
  | Computer's kaiju against two | 21, 55, 25, 62 | 24, 60, 28, 70 |
  | Computer's kaiju against four | 27, 54, 36, 29 | 27, 61, 37, 31 |
  | Computer's kaiju against one | 41, 57, 41, 62 | 47, 65, 46, 65 |

  Good to about `3` points either way. The kaiju that people play gains, which is what the owner asked for. All of it provisional. **n = 0 players.**
- **Decision, no more than two of a city's aircraft are up at a time,** whoever flies them. Whoever buys one takes the place of one of the computer's, which goes home if it was up.
- **Decision, the nest answers planes and not people:** razorwings follow what flies at the kaiju first. At a gunship about `12` passes a minute, at a circling plane `8`, at somebody on foot `5`, in the tests. A nest that is broken pays commanders and is back after `75` seconds.
- **Hypothesis, and how to tell:** a second place worth going to, for each side, makes rounds differ and gets played again. Measure: how often each is taken and by whom, how long a plane stays up, and whether PLAY AGAIN follows. To be written down with the first playtest.

## 2026-12-28 — What the owner found playing version 37 on a PlayStation 5

**Basis:** one adult, one PlayStation 5, one afternoon, commit `851df57`, everything said in their own words. **n = 1**, and the first person to play version 37. Where a person and one of our guesses disagree, the person wins. All of what follows is in version 38 and **nobody has played it yet: n = 0.**

- **Reversed: the next round starts by itself** (above, "One more round", and G48). "I just finished the game and then it just took me straight into another game, which is weird." Nobody goes into a round without pressing something. PLAY AGAIN is still the first button.
- **Reversed: somebody new is not asked for a map** (above, "Sooner to the first shot"). "When I first started, I couldn't vote on the map." The map is asked every time. How to play is still asked from the second game on.
- **Reversed: a commander starts in a tank.** "I don't like it how you start off in a tank." A helicopter, a buggy and a tank stand in a marked row outside the hub, and each factory has a sign that can be seen across the city.
- **Decision, the first minutes are for getting ready.** "At the start, the players should be trying to prepare the city as much as they can." The card goes through it: pick a ride, take the city's guns, build, order vehicles, fetch the airbase. It says how long there is, and that the kaiju is still small. *Hypothesis:* a commander who has built three things before the first attack plays again more often. Measure: things built before the first blow on a station, against PLAY AGAIN.
- **Changed: how many guns.** "I can just spawn loads of turrets, because I eventually have like 1000s of points, and I can always kill the kaiju that way." The limit was `8` for each commander in each city, and the guns that fire by themselves earned full points for it, so guns paid for guns. Now it is `5` at any one time, `10` in a city for all commanders together, any of them can be taken down for part of its price, and guns left behind in another city do not count. A gun that fires by itself earns its owner `12%` of what a hit by hand does. On paper (`tools/balance/guns.luau`) that leaves an average commander with `2,300` to `3,900` points at the end instead of `5,000` to `7,500`, and a good one alone against the computer wins `90%` as before.
- **Decision, the computer can hold a city as well** (`FillRules`). "The player should be able to select whether to fill empty spots with AI commanders, because on a map with just one player on one kaiju, the kaiju comes pretty quickly." One city more than there are commanders, on unless most vote it off, with a switch beside the last question on the PLAY pad. One more and not all four: with every city filled a round of two would last a quarter of an hour, and on paper the kaiju won `96%` of them or `9%`, depending on whose side the numbers were put. It adds a quarter of what a player's city adds to the kaiju's health, and no city is built more solidly than in a game of two. On paper (`tools/balance/fill.luau`, `300` rounds a number, good to about `3` points), kaiju's wins and length for average players:

  | | Without | With the computer's city |
  | --- | --- | --- |
  | One against one | 71%, 4:41 | 68%, 7:08 |
  | One against two | 75%, 6:20 | 59%, 9:33 |
  | One against three | 80%, 7:41 | 77%, 10:11 |
  | Lone commander, computer's kaiju | 46%, 8:20 | 33%, 10:28 |
  | Computer's kaiju against two | 41%, 9:59 | 28%, 12:31 |
  | Computer's kaiju against three | 51%, 12:21 | 44%, 13:50 |

  Total Destruction moves the same way. Two critics had asked for a second city in one against one too. *Measure:* how often it is switched off, how long rounds take, and whether PLAY AGAIN follows.
- **Fixed: planes that jumped back and forth.** Another player's plane was drawn from whichever message had come last, and messages do not come evenly. Every message now carries the time it was sent, and the picture is played back a moment behind (`Playback`). In Studio: no step backwards in `775` pictures of a plane. Not measured on a PlayStation.
- **Fixed: the computer's kaiju got stuck on bridges.** It walks past them, at every size.
- **Higher ceilings.** "Can we allow the planes and the helicopters to go a bit higher as well?" Planes reach `820` studs over the island, `640` in The Deep and `860` on The Moon, helicopters `160`. The kaiju's attacks on the air reach higher by as much, so that nobody is safe up there.
- **The Moon looks like the Moon.** "I'm sure I could see the land map far off in the distance." They could: the cities on the horizon used the island's tower blocks. There are drums, domes, greenhouses and a rocket now, and the sky is a real valley, where Apollo 17 landed, worked out from NASA's height map, under a real Milky Way.
- **The airbase and the nest are signposted** for both sides, with a beam, a marker and a line that says what each is worth.
- **Open: it is slow on a PlayStation 5.** No numbers from the console itself. On a PC shadows cost most by far, so walls, far cars and far trees no longer cast one, scenery goes a little at a time, and `QualityRules` draws less from 55 pictures a second down ([PLAYTESTS.md](PLAYTESTS.md)). *Provisional thresholds, ours:* below 40 it drops quickly, up to 55 slowly and never past a floor, and shadows go only under 45 and only if that helps. *Measure:* whether the owner still calls it slow, and Roblox's own frame-rate figures for consoles.
- **Decision, a drawn icon.** "The Roblox icon … it just looks a bit naff", and of the next try "what is that cloud cow?" The icon is now a poster: Maelgrim over a street at night, a bus in its jaws, two jets coming in. It is made from the game's own model by our own scripts and shows only what the game has. *Hypothesis:* at 64 pixels a monster eating a bus says more than a screenshot. *Measure:* the share of people who open the game after seeing its icon, before and after, once there are enough of them.

## 2026-12-28 — What the owner's family found playing version 38

**Basis:** one report from the owner after an afternoon on a PlayStation 5, commit `e601589`, in their own words. All of what follows is in version 39 and **nobody has played it yet: n = 0.**

- **Closed: slow on a PlayStation 5.** "The performance on the PS5 is fine." Not measured there.
- **Kept: how planes fly.** "Planes are good, actually."
- **Decision, a stand at every airbase.** "I think we should have a little podium like we do with yours where you can drive or something [at] the air bases." Until now the button simply appeared in the ring. The yellow stand of the factory yard now stands beside the ring too, with the plane's name, its price, and why there is none. Yellow means the same in both places: something you drive or fly yourself.
- **Changed: how many guns, and where.** "When you're helping out a commander, you can't put your own turrets down and you should be able to." Everybody has their five in any city that is in the round and still stands, on top of what its own commander has. `15` in one city, of which helpers may fill `10`, so nobody can crowd out the city's own commander. *Provisional.*
- **Changed: a fallen city takes its guns with it.** "All [the turrets] in the city that's fallen should be destroyed, so you can add them somewhere else." They burst outwards from the last blow while the city comes down. No points for the kaiju, and nobody can repair them.
- **Changed: 10% less health for the kaiju,** `9,450` and `2,700` for each city more. "I think you should drop the hit points of the kaiju by maybe 10%." On paper (`tools/balance/health.luau`, 500 rounds a line), how often the kaiju wins:

  | | Version 38 | 10% less health | and 10 guns in the city | and 15 guns |
  | --- | --- | --- | --- | --- |
  | One against one | 67% | 55% | 50% | 49% |
  | One against two | 58% | 47% | 38% | 33% |
  | One against four | 79% | 70% | 63% | 56% |
  | Lone commander, computer's kaiju | 27% | 19% | 18% | 17% |
  | Computer's kaiju against two | 44% | 29% | 23% | 28% |
  | Computer's kaiju against four | 50% | 42% | 34% | 33% |

  The columns with more guns give one commander that many, so they are the worst case for the kaiju: helpers also have to travel and pay. The computer's kaiju adapts to who wins after each round, which these numbers leave out. **Risk:** a person as the kaiju against several who help each other. *Measure:* who wins with two commanders and more, and whether whoever was the kaiju plays again.
- **Changed: planes that players fly are 10% faster and hit 10% harder.** "Can you make the jets go 10% faster and hit 10% harder?" Cruise `145`, top `216`, slowest `92` studs a second; `11` for a round of the gun, `154` for a missile on the kaiju, `88` on a unit. How they turn is the same, so a turn is a little wider. The computer's planes are not changed: nobody asked, and the kaiju has just lost health. On paper (`tools/balance/jet_pilot.luau`) a pilot does about 5 to 10% more in all, as each pass is over sooner. Together with less health and more guns this is the third change in a row against the kaiju. *Measure:* as above.
- **Changed: the vote about the computer's city is a question of its own.** "I could not see a way to vote on the AI filling slots." It was there, as a small switch under another question, and that is the same as not being there. Now it is asked after the side is picked, for everybody it makes a difference to. It is not asked of somebody alone as the kaiju, as the computer has all the cities then anyway.
- **Rule: whatever can be pressed has its button on the screen, on every device.** "Ensure we can see and control everything we need to." One agent went through every screen on a simulated PlayStation 5 and an iPad, on both sides. Found and mended: no button named at the settings cog, where the volume, the flashes and leaving the battle are; an X for closing, which on a PlayStation is a different button; five kinds of marks missing from the key of the big map; a commander's own airbase gone from the small map as soon as it could be used; orders covering the cities on an iPad; the names on a phone's big map running into each other. *Not looked at:* watching others play, which needs a second player.

## 2026-12-28 — Nothing is saved but having been here

**Basis:** the owner, asked whether the game should save progress between visits, on version 39. **n = 1.** "I don't know if it should save progress. I see that you've done a first game wizard for people who are fresh. I don't think we should do that. The only reason we should save between visits is to skip that, is my opinion. You can create 10 free badges, whatever, that's fine."

- **Decision, no saved progress.** No levels, points, unlocks or titles from one visit to the next. Everybody starts a round with the same, however often they have played. This closes "waiting for the owner" in the entry about replaying the game.
- **Read as:** the first game with its lessons stays for those who are new, and is skipped by those who are not. If the owner meant that nobody should get it, that is `FirstRoundStage.IsNewcomer`.
- **Decision, a badge does the remembering.** The first badge is given for a round played to its end, and whoever has it when they join is treated as if they had pressed I'VE PLAYED BEFORE (`BadgeKeeper`, `RoundService:Recognise`). Roblox keeps badges with what a player owns, so there is no data store, nothing about anybody is stored by us, and nothing has to be deleted when somebody asks. The button stays for those who played before there were badges, or who took the badge off their profile.
- **It does not take a round from anybody.** If somebody new is in the middle of their first round when a player with the badge arrives, that round still counts as the first of the run.
- **Decision, ten badges** (`BadgeBook`, the list is in [STORE_LISTING.md](STORE_LISTING.md)). Three for each side and four for anybody, each something to do in a round or two and possible alone. None is worth anything in the game, and none asks for playing often or long, inviting anybody or paying. *Hypothesis:* a list of things to try brings people to the airbase, the nests and the other two maps who would not have gone. *Measure:* how many have each, on the badges page of the Creator Dashboard, and `PlaneFlown` and `NestWoken` before and after.
- **Roblox gives away five badges a day for a game** ([Badges](https://create.roblox.com/docs/production/publishing/badges)) and asks 100 Robux for the sixth, so they are made on two days. Each is sent with an expected price of 0, and Roblox refuses it if that is wrong.
