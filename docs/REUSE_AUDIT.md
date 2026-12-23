# Reuse audit

Before implementing a material system or producing a substantial asset, check whether a vetted free platform feature, package, or asset already solves it better. Reuse is a means to reduce risk and work, not a goal by itself.

## Acceptance checklist

A candidate must pass all applicable checks:

- Solves the current requirement without imposing a larger framework or content scope.
- Free to acquire and commercially use in a monetised Roblox experience, with no royalty, revenue share, subscription, usage fee, trial expiry, or payment triggered by future earnings; also compatible with the repository's eventual code/asset licensing decision.
- Actively maintained, or stable and small enough to vendor safely.
- Has inspectable source and no unnecessary scripts, remotes, analytics, monetization, or network access.
- Keeps authoritative gameplay on the server and supports mobile performance targets.
- Does not contain protected entertainment IP or an imitation likely to create publishing risk.
- Can be pinned, attributed, replaced, and reviewed in Git.
- Is measurably cheaper or safer than the purpose-built alternative.

## 2026-08-01 — Phase 1 audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Character locomotion | Roblox R15 `Humanoid` character and default controls | **Use now** | Already cross-device, replicated, and integrated with Roblox camera and spawning. The prototype only scales and tunes it. |
| Camera | Roblox default character camera | **Use now** | Retains tested orbit, zoom, touch, mouse, and gamepad behaviour. The prototype adjusts zoom, offset, and field of view rather than replacing it. |
| Cross-device attack input | `ContextActionService` | **Use now** | One binding supports mouse, keyboard, gamepad, and an automatic touch action. |
| World contracts | `CollectionService` tags and instance attributes | **Use now** | Native, inspectable, and sufficient for the first destructible contract. |
| Attack overlap | `Workspace:GetPartBoundsInBox()` and `OverlapParams` | **Use now** | Native broad-phase query; the server controls the hitbox and result. |
| Cosmetic cleanup | Roblox `Debris` service | **Use now** | Bounded cleanup without adding a utility dependency. Pooling remains a later optimization if profiling justifies it. |
| Remote abstraction | RbxUtil `Comm`, `Net`, or `TypedRemote` | **Defer** | The slice has four simple remotes. A wrapper would currently add more API surface than it removes. Reassess when contracts multiply. |
| Cleanup utility | RbxUtil `Trove` | **Defer** | Current services own only a few connections and cleanup is explicit. Reassess if lifecycle bugs or nested resources appear. |
| UI framework | Roblox React-Luau | **Defer** | A three-label prototype HUD does not justify a component runtime and dependency tree. Reassess for the production hub/loadout UI. |
| Entity component system | Matter | **Reject current candidate** | The original repository is archived and the slice has too few dynamic entities to benefit. Research maintained alternatives only if enemy/destruction scale makes data-oriented iteration valuable. |
| Greybox city art | Roblox primitives | **Use now** | Fastest, safest, source-controlled way to test scale, collision, and destruction without prejudging the art direction. |
| Production modular city | Roblox's free `Modular Building Kit - Modern City`, asset `13168370735` | **Candidate for Phase 2** | It is published by Roblox and includes a documented modular workflow. Inspect scripts, instance count, collisions, textures, and modification rights in a disposable place before adopting it. Do not insert it into the game place until that review passes. |
| Destructible marketplace buildings | Community Creator Store results | **Do not use now** | Unknown scripts, structural-physics cost, inconsistent state contracts, and unclear fit. Our authored three-state requirement is small and game-specific. |
| Kaiju marketplace rigs | Creator Store results | **Reject** | Search results are dominated by Godzilla, MonsterVerse, and other protected properties, conflicting with original-IP requirements. |
| Original monster rig search | Free Creator Store models from verified-only search on 2026-08-01 | **Reject** | The results were unrelated or low-context community uploads and did not provide a clearly original, inspectable, mobile-ready rig. A lightweight original shell on the native R15 controller is lower risk for the comprehension prototype. |
| First city readability pass | Roblox primitives and materials | **Use now** | Roads, windows, rooftops, vehicles, lights, and the breakable gate are small game-specific compositions. They remain reviewable in Git, match the staged-destruction contract, and avoid importing a large unknown scene before the layout is validated. |

## Sources reviewed

- [Roblox asset system](https://create.roblox.com/docs/projects/assets)
- [Roblox packages](https://create.roblox.com/docs/projects/assets/packages)
- [Roblox Creator Store](https://create.roblox.com/docs/production/creator-store)
- [Roblox RbxUtil repository](https://github.com/Sleitnick/RbxUtil)
- [Roblox React-Luau repository](https://github.com/Roblox/react-luau)
- [Archived Matter repository](https://github.com/evaera/matter)
- [Official Modular Building Kit - Modern City](https://create.roblox.com/store/asset/13168370735)

Roblox warns that unfamiliar packages can contain malicious scripts and recommends saving and inspecting them before use. Accordingly, third-party models are reviewed in a disposable place and never inserted directly into the source place as an experiment.

The 2026-08-01 Creator Store re-check used free, verified-creator-only searches for an original monster rig and a low-poly city. No character result passed the originality, provenance, relevance, and inspection threshold. Community city packs were not adopted because the source-controlled primitive city solves the current readability test with less security and performance risk. The official Roblox modular kit remains the strongest later candidate.

## 2026-08-02 — Capturable-turret audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Capture discovery and state | Native `CollectionService` tags and attributes | **Use** | Already established in the destructible contract; saved, replicated, inspectable, and sufficient for a small map-authored objective. |
| Target obstruction and bullets | Native `Workspace:Raycast()` with server-owned filtering | **Use** | Roblox documents raycasts for instantaneous weapon hit checks. The server can exclude the turret shell and require the result to belong to the chosen character. |
| Cannon and rocket collision | Bounded logical projectiles with fixed-rate swept raycasts | **Use provisionally** | Roblox distinguishes physically simulated and instantaneous hit checks. Segment casts prevent tunnelling without granting physics/network ownership to a moving damaging part. |
| Projectile presentation | Fixed-cap client-local native parts, trails, and impact rings | **Use provisionally** | Effects cannot change outcomes, and pooling places a measurable ceiling on instances. Physical phone profiling remains mandatory. |
| Full Roblox weapons kit | Roblox-published prefab system | **Reference; do not adopt** | It documents moving shot effects and explosions, but its player-weapon/input/configuration surface is substantially larger than four server-controlled stationary attacks. |
| Imported turret gameplay scripts | Scripts embedded in four community Creator Store models | **Reject and remove** | The scripts use legacy seat/remotes and unknown gameplay assumptions. Roblox explicitly warns that Toolbox models are a common backdoor source and moderation is not guaranteed. |
| Imported turret geometry | Four free public-domain Creator Store model listings | **Provisional sanitized candidates** | The user selected their placement and silhouettes. Every script, remote, sound, effect, mover, value, and seat behaviour was stripped. The actual shells now use validated anchored-root `Motor6D` assemblies, while original gameplay contracts own all outcomes. Provenance and counts are in `assets/ASSET_REGISTER.md`; mobile/profile gates remain open. |

No runtime package, paid service, telemetry, or external code is adopted. Replacement plan: keep the small tag/attribute contract and replace any rejected community shell with an original Blender model without changing capture or attack code.

## 2026-08-02 — First rogue-kaiju AI audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Ground navigation | Native `PathfindingService` with bounded recomputation | **Use provisionally** | Native paths avoid a custom navmesh/A* implementation. One actor senses at `5 Hz`; path recomputation is throttled and must be profiled on phone before adding actors. |
| AI/combat framework | General NPC frameworks and Creator Store scripts | **Reject** | One bounded actor with patrol, sight/hearing, target memory, investigation, two attacks, stagger and enrage remains smaller and safer as a strict server service. Imported scripts, remotes, analytics, and client-owned damage are prohibited. |
| Initial visual | Original source-controlled primitive proxy | **Use as replaceable test stand-in** | It is free, inspectable, original, low-cost, visible in Edit mode, and explicitly labelled non-final. It lets the complete contract run while the map owner imports a preferred reviewed model. |
| `Majasaurus Kaiju For attack on Kaiju`, asset `287567981`, creator `Cryolophysis` | Free public-domain Creator Store candidate whose description says it is the creator's custom kaiju | **Candidate only; not adopted** | The silhouette appeared suitable and original-looking, but automated insertion was unauthorized and the contents have not been inspected. The map owner may place it in the sandboxed `AuthoringInbox`; it cannot enter gameplay or the asset register until the full audit passes. |

No external enemy asset or runtime dependency is adopted. The visual replacement contract retains `RogueKaijuTemplate` and `EnemyRoot`; AI, health, targeting, and damage remain independent of imported art.

## 2026-08-02 — Articulation and richer-AI audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Rotate the placed turret shells themselves | Native anchored-root assemblies with `Motor6D` yaw and pitch joints | **Use** | Roblox joints form one assembly, an anchored root makes the assembly implicitly anchored, and `Motor6D.Transform` provides non-authoritative visual articulation. The server validates the chain and continues to own target selection and damage. |
| Edit turret geometry in Blender | Re-export or rebuild the four community shells | **Defer** | The accepted Studio shell parts can be grouped and jointed without modifying mesh source. Use Blender when an original production mesh needs bone weighting, topology changes, UV work, or authored animation—not merely to add two mechanical pivots. |
| Ground navigation and obstruction recovery | Native `PathfindingService`, `Path.Blocked`, throttled recomputation and stuck sampling | **Use** | The native path lifecycle already exposes waypoints and forward blockage. It avoids reimplementing navigation while keeping the one-enemy decision budget explicit. |
| Perception and combat behaviour | Small server-owned hierarchical state machine | **Use provisionally** | Patrol, FOV/line-of-sight vision, hearing, target memory, investigation, hysteresis, swipe/lunge choice, stagger, and enrage add observable decisions without a general AI framework. Timing and readability remain playtest hypotheses. |
| Imported `Mire Godzilla` rig | Free Creator Store fan model | **Reject and remove** | The model was quarantined and inspected, but its protected Godzilla identity cannot satisfy the original-IP rule regardless of price or claimed reuse permission. Its 119 meshes, four scripts/modules, and effects also exceed the current unprofiled enemy budget. |

No new runtime dependency, paid service, royalty-bearing asset, or revenue-share obligation is introduced. The retained enemy is the original `Riftback` proxy, now articulated through native joints; an imported replacement must be original or duly licensed by the underlying IP owner and pass the same commercial-use, security, and mobile gates.

## 2026-08-02 — Factory and reinforcement audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Objective discovery/configuration | Native `CollectionService` tag plus replicated attributes | **Use** | Saved, Edit-visible, server-readable, and already the repository standard for destructibles, turrets, and enemies. |
| Ground/air routes | Ordered authored marker parts; native pathfinding only when terrain/obstacle recovery proves necessary | **Use for first slice** | The map owner can see and move the intended lane. A tiny bounded wave following a designed road does not justify a navigation framework; native pathfinding remains the next step for dynamic obstruction. |
| Factory/vehicle gameplay framework | General MOBA, NPC, spawner, and vehicle kits | **Reject for first slice** | The needed contract is small and tightly coupled to this game's mixed scale, destruction states, turret registry, team ownership, mobile caps, and authoring handoff. Imported frameworks add scripts, remotes, economy assumptions, and licence/security surface. |
| Tank visual `10634014` | Free Creator Store model listing; no scripts; 1,168 triangles; two decals | **Candidate only; not adopted** | Promising lightweight shell, but uploader rights, decal provenance, hierarchy, pivots, collision, and current listing terms still require disposable-place inspection. |
| Helicopter pair `15157854316` | Free Creator Store model listing described as military/mobile-support helicopters | **Candidate only; not adopted** | Contents, scripts, mesh/texture complexity, underlying design rights, assembly suitability, and commercial-use terms have not been fully inspected. |
| Helicopter `3671684319` | Creator Store model with 34,916 triangles, 21 scripts, and six audio objects | **Reject** | Excessive unreviewed code/content and an unjustified mobile cost for the feasibility slice. |
| Tank `8381621293` and army helicopter `56241437` | Creator Store models containing eight and eleven scripts respectively | **Reject** | Embedded behaviour and reported fragility duplicate authoritative systems and enlarge the attack, maintenance, and performance surface. |
| Vehicle proxy visuals | Original native primitives with stable gameplay roots | **Use provisionally** | Free, inspectable, script-free, and sufficient to test routes, attacks, caps, and objective causality. Replace visuals only after H14 proves the system worth production art. |

No external asset, dependency, paid service, royalty, revenue share, subscription, or earnings-triggered fee is adopted by this slice. Candidate listings remain research leads and therefore do not enter `assets/ASSET_REGISTER.md`.

## 2026-08-01 — Game-development skill audit

| Candidate | Decision | Reason |
| --- | --- | --- |
| Official OpenAI curated and experimental catalogues | **No game-design skill available** | The curated catalogue contained general development/design tools but no dedicated game-design or Roblox package; the former experimental path was unavailable. |
| `gamedev-skills/awesome-gamedev-agent-skills` | **Adopt six pinned skills** | Active Apache-2.0 repository with portable Codex support. The selected packages are concise Markdown plus references, contain no executable scripts, and directly cover current gaps: Roblox Luau, feel, UI/UX, levels, performance, and audio. |
| `brockmartin/roblox-game-skill` | **Reject** | Broad and potentially useful, but no repository licence was declared and the package includes a large amount of monetisation material outside current scope. |
| `rhino-ty/game-architect` | **Reject** | MIT licensed but strongly Steam/console/marketing oriented, with broad automatic triggering and unsourced persona assumptions that conflict with this project's evidence discipline and Roblox audience focus. |

The adopted skills are development guidance, not proof. Numerical recommendations remain provisional until supported by Roblox documentation, research, profiling, or project playtests. They add no runtime code or player data collection.

## 2026-08-01 — Phase 2A destruction audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Structure discovery and configuration | Native `CollectionService` tags and attributes | **Use** | Saved, replicated, inspectable, and already used by the prototype. Added/removed signals support packages without a framework. |
| Damage candidate filtering | Native collision groups plus `OverlapParams` | **Use** | One queryable hitbox per structure removes decorative geometry from authoritative overlaps and provides a bounded native query. |
| Durable late-join state | Replicated server-owned attributes | **Use** | Avoids a bespoke snapshot service for the current state count; live events remain cosmetic triggers only. |
| Complete streamed package | Native atomic model streaming | **Use provisionally** | Ensures the variant hierarchy arrives as a unit. Reassess memory after the twenty-structure stress scene; do not use persistent streaming as a shortcut. |
| State-machine/destruction framework | Creator Store and open-source destruction packages | **Reject for Phase 2A** | The required forward-only three-state machine is small and game-specific. General frameworks add unknown remotes, scripts, physics, or lifecycle surface. |
| Cosmetic object pool | Public PartCache copies and generic pools | **Defer** | No current candidate offered a clearly maintained canonical source and a better fit than a small fixed-cap local pool. Native timed cleanup remains until Phase 2B measures the stress path. |
| City content | Roblox Modern City kit `13168370735` | **Reference; do not import wholesale** | Roblox publishes it and its pivot workflow is reusable, but the listing reports 3,025 MeshParts, 796,055 triangles, and eight scripts. Inspect selected pieces only after the contract and blockout pass. |

No dependency or external asset was added by Phase 2A. Replacement plan: the shared contract is intentionally small; remove it if a future measured native or vetted package solves the same requirement with less code and equivalent security.

## 2026-08-01 — Phase 2B bounded-effects audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Repeated cosmetic fragments | Purpose-built client pool using native `Part` and `task.delay` | **Use** | The requirement is one small fixed-shape lifecycle: prewarm, acquire, deactivate, recycle oldest at the cap, and destroy with the controller. It remains local, inspectable, and dependency-free. |
| Generic pool or PartCache copy | Public Creator Store and open-source variants | **Reject for current scope** | No canonical candidate is needed for one effect type; importing a package would add licence, update, API, and security surface without reducing this game-specific code. |
| Timed destruction through native `Debris` | Existing Phase 2A path | **Replace for fragments** | It guarantees cleanup but still creates and destroys every fragment. The fixed pool measures created instances directly and keeps a hard live-object ceiling. |
| Dust burst | Native `ParticleEmitter:Emit()` | **Defer pending archetype profiling** | Native manual bursts are the preferred candidate, but Roblox warns that particles add draw calls and emitter property changes can have a dramatic performance impact. Establish Phase 2C render headroom before adding them. |

No dependency, external asset, texture, or paid service is added. Replacement plan: keep the pool only if the recorded stress run reduces created instances and respects cleanup/cap invariants; otherwise return to the simpler native cleanup path.

## 2026-08-01 — Phase 2C archetype audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Modular greybox archetypes | Roblox primitives, built-in materials, and one contract builder | **Use** | Directly tests footprint, silhouette, routing, state alignment, and budgets with reviewable source and no import pipeline. |
| Production city modules | Roblox Modern City kit `13168370735` | **Reference only** | Its consistent-pivot and modular-composition workflow informs the builder, but importing thousands of mesh parts and scripts cannot answer the current blockout questions more safely or cheaply. |
| Community warehouse, tower, or substation models | Creator Store results | **Do not use** | Unknown scripts, provenance, collision, pivots, and state variants would require more audit and conversion than the small metric-driven placeholders. |
| Original Blender buildings | Custom low-poly meshes | **Defer to art replacement** | Blender becomes valuable after footprints and state readability pass. The builder fixes pivots and gameplay proxies so visuals can later be replaced without rewriting systems. |

No dependency or external asset is adopted. Replacement plan: preserve structure IDs, pivots, attributes, hierarchy, proxies, and profiles while replacing only visual descendants with original optimized meshes after the blockout gate.

## 2026-08-01 — Phase 2D park/plaza audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Park/plaza greybox | Existing source-controlled primitive helpers and built-in materials | **Use** | The current question is route, scale, density, and camera clearance; native parts remain the smallest reviewable test. |
| Foliage and civic props | Small reusable primitive kit | **Use provisionally** | A trunk/canopy pair, planter, paving ring, and landmark provide scale cues without scripts, textures, imports, or gameplay physics. |
| Roblox Modern City kit `13168370735` | Selected road/park modules | **Reference only** | The kit's modular workflow is relevant, but importing production meshes cannot improve this greybox decision and would obscure the measured part delta. |
| Creator Store park packs | Community assets | **Do not use** | Unknown scripts, collisions, textures, provenance, and inconsistent scale cost more to audit than the bounded primitive composition. |
| Blender park assets | Original meshes | **Defer** | Replace the approved blockout kit only after route comprehension and target-device evidence justify production art. |

No dependency, external asset, texture, or paid service is added. Replacement plan: keep the layout coordinates and gameplay surfaces stable while later replacing only decorative descendants with original optimized assets.

## 2026-08-01 — Mixed-scale player audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Two physical character scales | Existing R15 `Humanoid`, `Model:ScaleTo()`, manual character loading and Brontide shell | **Use for feasibility** | Preserves native cross-device locomotion and tests actual replicated bounds without importing a rig or framework. |
| Per-role camera | Existing camera controller plus Roblox's local `Camera` and player zoom properties | **Extend** | The client already owns camera presentation; selecting metrics by replicated server role is smaller than introducing another controller package. |
| Contact filtering | Native `PhysicsService` collision groups | **Use** | Prevents human/kaiju flinging while leaving server spatial queries responsible for combat. |
| Human/kaiju framework or marketplace character | Creator Store and general character frameworks | **Do not use** | The feasibility question needs two roles, native characters and one original shell. External models add provenance, IP, scripts and performance risk without answering it better. |
| Character health, death and respawn | Native `Humanoid`, `Humanoid.Died`, and existing manual loading | **Use** | Already replicated and integrated with both character roles; a combat framework would add unnecessary state and remotes. |
| Human ranged weapon | Native `ContextActionService`, `RemoteEvent`, and server `Workspace:Raycast()` | **Use** | The first weapon has one firing mode. Roblox's native path supports every target device and the required server validation without an inventory or weapon framework. |
| Human/kaiju physical contact | One native smooth welded contact proxy plus collision groups and a throttled server overlap | **Use provisionally** | Full-rig collision is unstable at the measured scale difference. One inspectable proxy provides physical blocking while explicit server logic owns damage and bounded knockback. |

No dependency, external asset, paid service or new production art is adopted. Replace the enlarged R15 proxy with an original Blender custom humanoid only after actual bounds, role fun, camera comfort and mobile performance pass.

## 2026-08-01 — Localized authored-damage audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Durable impact-local damage | Native attributes plus a shared fixed-zone codec | **Use** | A compact server-owned string reconstructs hit location and attack type for late joiners without replicating arbitrary geometry or trusting client coordinates. |
| Persistent rupture presentation | Layered client-authored primitive cavity and displaced rim | **Iterate provisionally** | The first five-part mark passed location and late-join gates but failed a physical-phone scale/depth check. Enlarge it with built-in parts while retaining the two-mark and eight-parts-per-mark ceilings; replace it with original optimized meshes if the second comparison still reads flat. |
| Smash animation | Dedicated native `Motor6D` shell pivots, `BindToRenderStep`, and the existing Brontide shell | **Use provisionally** | Tweening avatar-owned transforms advanced internally but Roblox's animation pass overwrote the visible pose. Persistent visual-shell `C0` offsets need no uploaded animation, external rig, licence, cost, or additional remote; the server still validates and applies the hit. Replace with an original authored animation asset when the final rig exists. |
| City terrain | Native `Terrain:FillBlock()`/`FillBall()` and built-in materials | **Use for the blockout** | Smooth terrain adds large-scale relief and water without multiplying renderable Part instances or importing a heightmap/terrain plugin. Keep the operation list bounded, preserve flat traversal metrics, and profile the published place on phone. |
| Power-station dressing | Source-controlled primitives informed by official functional layouts | **Use for the blockout** | Transformer bays, busbars, pipe runs, fences and gantries are small repeated forms. Native parts answer the recognition/layout question more safely than importing a real facility model, protected branding, or an unreviewed industrial pack. |
| Runtime `SubtractAsync`/CSG | Native CSG operation | **Reject for this slice** | It yields and would create changing complex geometry on the authoritative path; the current hypothesis does not require arbitrary topology. |
| Runtime `EditableMesh` cutting | Native mesh API | **Defer** | Published use requires the Mesh/Image API setting and eligible account verification, and creation can fail against device-specific editable-memory budgets. Reassess only if authored zones cannot meet the visual gate. |
| Marketplace destruction framework | Creator Store/community packages | **Reject** | The existing strict registry, state machine, queries, late-join attributes, and debris pool already cover the requirement with less security, licence, and performance surface. |

No dependency, external asset, texture, paid service, or new permission is added. Replacement plan: preserve the impact metadata and replace only the primitive client renderer with original archetype-specific Blender breakaway meshes if H10 passes.

## 2026-08-02 — Hand-authored map workflow audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Visual terrain and district composition | Roblox Studio Terrain Editor and native object tools | **Use** | The human designer receives continuous spatial feedback in the same editor used for playtesting; no external terrain plugin, asset pack, licence, or paid tool is required. |
| Reviewable map ownership | Two focused `.rbxmx` model sources through Rojo and existing Git LFS | **Use** | Rojo natively maps model files into Workspace. Capturing only Terrain and the map root avoids committing generated places or accepting Studio scripts as a second source of truth. |
| Procedural city generation | Existing builders | **Retain as fallback only** | Useful for empty-place recovery and measured scaffolding, but code-generated coordinates cannot establish visual quality. It must not overwrite authored work. |
| Third-party terrain/city plugin | Creator Store and external editor plugins | **Do not add** | Native tools already solve the authoring requirement with less security, maintenance, provenance, and cost surface. |

No dependency, external asset, paid service, or new runtime permission is added. Replacement plan: split the map into additional district model sources only if file size, merge contention, or streaming ownership makes the two-source layout measurably inadequate.

## 2026-08-02 — Beam presentation and drivable-tank audit

| Need | Candidate | Decision | Reason |
| --- | --- | --- | --- |
| Continuous beam body | Native layered `Beam` objects between two attachments | **Use** | Directly follows moving mouth/impact endpoints, supports animated textures and widths, creates no collidable beam geometry, and replaces the existing rectangular Parts without a dependency. |
| Beam turbulence and impact | Native bounded `ParticleEmitter` and `PointLight` instances | **Use** | One reusable client-local effect stack provides motion, mouth charge, sparks, smoke, and light while authoritative casts remain unchanged. Built-in Roblox textures avoid a new asset/licence dependency. |
| Human tank input | Native `VehicleSeat`, `ProximityPrompt`, and `ContextActionService` | **Use** | Reuses Roblox's occupant, contextual interaction, keyboard/gamepad, and touch pathways while the existing service continues to own motion and attacks. |
| Physics vehicle/chassis package | Creator Store vehicle kits and general chassis frameworks | **Reject for this slice** | They would replace the already-proven route/AI/projectile contract, add unknown scripts and physics/network ownership, and require asset/licence/security review without answering the control-handoff hypothesis better. |
| Custom unanchored chassis | Original constraints and client network ownership | **Defer** | A full physics vehicle is materially larger and creates latency, collision, exploit, and mobile-tuning work. Consider it only if the bounded anchored prototype fails the driving-feel gate. |

No external asset, runtime dependency, paid service, royalty, revenue share, or new permission is added. Replacement plan: retain the driver/AI state and validated input contract if later profiling justifies an original constrained chassis; replace only motion presentation and visual descendants.

## 2026-12-23 — Living island audit

- **Native first:** terrain, streaming, plain parts, `AudioPlayer` graphs, `ProximityPrompt`, `StudioTestService` and the Device Simulator cover the island, vehicles, sound and testing. No package was added.
- **Custom, because nothing suitable exists:** the seeded city plan and the distance-based city drawing. Generic city kits would have replicated every building to every client.
- **Assets:** meshes were made with Studio's own generator and audio comes only from Roblox-distributed libraries. Both are listed in `assets/ASSET_REGISTER.md`.
