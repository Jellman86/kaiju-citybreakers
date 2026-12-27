# Documentation index

This folder holds current policy and design references alongside append-only history logs and earlier milestone specifications. Where an older design document disagrees with the code, `src/shared/` and [../README.md](../README.md) are authoritative.

## Current guides and policy

| Document | Purpose | Status |
| --- | --- | --- |
| [PROJECT_STANDARDS.md](PROJECT_STANDARDS.md) | Normative rules on the £0 budget, original IP, security, Git workflow, and releases. | Current |
| [GAME_DESIGN.md](GAME_DESIGN.md) | Core rules, lobby flow, maps, kaiju, commanders, vehicles, and win conditions. | Current |
| [TECHNICAL_DESIGN.md](TECHNICAL_DESIGN.md) | Server-authoritative architecture, Rojo layout, services, controllers, and budgets. | Current |
| [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md) | How to run the multi-client `StudioTestService` regression harness and what it checks. | Current |
| [RELEASE.md](RELEASE.md) | Clean Rojo artifact build, publishing workflow, smoke checks, and Roblox age-access steps. | Current |
| [CONTENT_RATING.md](CONTENT_RATING.md) | Drafted answers for Roblox's Content Ratings Questionnaire (not yet submitted). | Current |
| [FREE_TOOLCHAIN.md](FREE_TOOLCHAIN.md) | Pinned £0 development tools, GitHub Free CI, Git LFS limits, and asset rules. | Current |
| [DEPENDENCIES.md](DEPENDENCIES.md) | Register of pinned dev tools and optional skills; confirms zero runtime Luau dependencies. | Current |
| [ART_DIRECTION.md](ART_DIRECTION.md) | Visual thesis, shape language, lighting, and readability principles. | Current |
| [REUSE_AUDIT.md](REUSE_AUDIT.md) | Reuse-before-custom acceptance checklist and audit log of evaluated candidates. | Current |
| [RESEARCH.md](RESEARCH.md) | Evidence ledger linking design decisions to Roblox platform facts, hypotheses, and thresholds. | Current (living ledger) |
| [MOON.md](MOON.md) | The Moon, the third level: its places, its kaiju, its vehicles, and what would show that it works. | Current |
| [MARKETING.md](MARKETING.md) | How to get the game seen: what matters, who does what, and what to watch for two weeks. | Current |
| [MONETIZATION.md](MONETIZATION.md) | Ethical post-slice monetization rules (zero pay-to-win, cosmetics and private servers only). | Current reference (deferred) |

## Ongoing history and playtest logs

These files are chronological records. Older entries are preserved rather than rewritten.

| Document | Purpose | Status |
| --- | --- | --- |
| [DECISIONS.md](DECISIONS.md) | Chronological log of design and engineering decisions, evidence, and review conditions. | History record (ongoing) |
| [PLAYTESTS.md](PLAYTESTS.md) | Chronological log of Studio checks, multi-client regressions, publications, and family playtests. | History record (ongoing) |
| [HIT_LIST.md](HIT_LIST.md) | Action checklist from the second family playtest (version 27), with Studio verification ticks. | History record (mostly complete) |

## Older plans, specifications, and historical records

These documents capture earlier phases or superseded designs. Each notes where current facts live.

| Document | Purpose | Status |
| --- | --- | --- |
| [ROADMAP.md](ROADMAP.md) | Original sixteen-week phased roadmap through vertical slice and alpha/beta gates. | Older plan (annotated) |
| [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) | Milestone M0 to M8 build blueprint written before the living-island and two-map implementation. | Older design plan |
| [MAP_AUTHORING.md](MAP_AUTHORING.md) | Hand-authored Studio map capture workflow for `KaijuFeelLab` and `Terrain`; live maps now generate from `WorldPlan.luau`. | Older workflow (annotated) |
| [ENEMY_SYSTEM.md](ENEMY_SYSTEM.md) | Original rogue-kaiju AI plan, with a top note pointing to current `KaijuMind` and `UnitTactics`. | Older design |
| [FACTORY_OBJECTIVES.md](FACTORY_OBJECTIVES.md) | Original automatic factory reinforcement spec, with a top note pointing to the current factory shop. | Older design |
| [TURRET_SYSTEM.md](TURRET_SYSTEM.md) | Capturable turret, placement, upgrade, and possession spec from milestones M2 and M3. | Older design |
| [DESTRUCTION_SYSTEM.md](DESTRUCTION_SYSTEM.md) | Phase 2 staged destruction and M6 modular skyscraper specification. | Older design |
| [MIXED_SCALE_PLAYERS.md](MIXED_SCALE_PLAYERS.md) | Feasibility study for 10:1 mixed-scale human and kaiju characters. | Historical record |
| [DISTRICT_BLOCKOUT.md](DISTRICT_BLOCKOUT.md) | Phase 2C greybox scale and first three destructible archetypes. | Historical record |
| [MIXED_DISTRICT.md](MIXED_DISTRICT.md) | Phase 2D west park and plaza greybox layout. | Historical record |
| [MEGA_DISTRICTS.md](MEGA_DISTRICTS.md) | Early five-zone free-roam blockout before the generated island. | Historical record |
| [HANDOFF_OPUS_5_6.md](HANDOFF_OPUS_5_6.md) | Point-in-time engineering handoff note from M5 and M6 work. | Historical record |
