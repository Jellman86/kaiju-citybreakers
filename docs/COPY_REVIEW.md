# Copy review

Audit of every player-facing English string in `src/client`, `src/shared`, and `src/server` against the live gameplay rules (`Config.luau`, `MapRoster.luau`, `KaijuRoster.luau`, `CityCoreContract.luau`, `UnitContract.luau`, `WeaponContract.luau`, `TransportService.luau`, `CityCoreService.luau`). No `.luau` files under `src/` were edited.

## Summary

- **Audience fit (ages 9–15):** Most copy is short, friendly, and clear. The main friction comes from inconsistent labels for the same object (for example calling the first turret "Gun" in the build tray while calling every turret a "gun" everywhere else), a few PlayStation/phone layout overflows, and lines written before The Deep map was added.
- **Content maturity (Minimal / Mild):** Clean across all player-facing strings. No gore, blood, killing, death, swearing, or references to civilians inside buildings. (`docs/CONTENT_RATING.md` remains accurate.)
- **Spelling:** Consistent British English in player-facing nouns (`Azure Harbour`, `Rock armour`). No spelling errors found.

## Recommended glossary

Use one consistent player-facing word for each thing across HUD, prompts, shop, guide, and tutorial.

| Concept | Use this word | Avoid / currently mixed with |
| --- | --- | --- |
| Automated city emplacements (general) | **gun** (plural: **guns**) | turret (keep internal), "Gun" as the name of one specific type |
| First turret archetype (`MachineGun`) | **Machine gun** (`MACHINE GUN` / `MG` on tiny buttons) | `Gun` (collides with the generic word) |
| Fourth turret archetype (`Rocket`) | **Rockets** | `Rocket` (singular in prompt) |
| Free hub flying vehicle (Storm Island) | **Helicopter** | `Scout helicopter` (blurs with `Scout drone`) |
| Free hub diving vehicle (The Deep) | **Submarine** (or **sub** in tight space) | `Scout submarine` |
| Tier 1 factory recon unit | **Scout drone** (Island) / **Sea drone** (Deep) | `Scout` (only in tight map legend) |
| Tier 2 factory combat craft | **Gunship** (Island) / **Attack sub** (Deep) | calling both "gunship" in tutorial |
| Currency earned by commanders | **points** in sentences, **PTS** on compact badges | mixing lowercase `pts`, `PTS`, and `POINTS` randomly |
| Upgrade level (`1–3`) | **Tier 1 / Tier 2 / Tier 3** | `T2` / `T3` (unclear to younger players) |
| Kaiju weak spots | **glowing spots** | `weak spots` (in Longshot rifle note) |
| Kaiju summoned minions | **pack** (or `Storm Pack` / `Rock Pack` / `Reef Pack`) | hatchlings / brood (keep internal) |
| Aiming indicator | **sights** | `crosshair` (kaiju uses a ring; Roblox thumbnail rules also flag crosshairs) |
| One match from draw to results | **round** (or **battle**) | `game` (in "This game is full" / "next game", which sounds like the whole Roblox server) |
| Defend unit order | **Guard** (`GUARDING` / `GUARD`) | mixing `GUARDING`, `CALL BACK`, and `GO HOME` for one order |

## Findings

Priority levels:

- **must fix:** wrong fact, wrong device control, broken grammar, misleading rule, or text that clips on phone/PlayStation.
- **should fix:** inconsistent name for the same object, unclear phrasing for a 9-year-old, awkward ALL CAPS sentences, or tight fit that breaks on small screens.
- **nice:** minor polish that improves clarity or consistency without fixing a broken experience.

### Must fix

| Priority | Location | Current text | Replacement | Reason |
| --- | --- | --- | --- | --- |
| must fix | `src/shared/GuideRules.luau:122` | `Push the left stick` | `Drag the left thumbstick` | Touch controls table uses gamepad wording; phones and iPads have an on-screen thumbstick, not a physical stick. |
| must fix | `src/shared/GuideRules.luau:555` | `Beat the kaiju, or hold {place} until time runs out.` | When `cities == 1`: keep current. When `cities > 1`: `Beat the kaiju, or keep a city standing until time runs out.` | Factually wrong in multi-city rounds: commanders still win if another city survives after `{place}` falls. |
| must fix | `src/shared/TutorialRules.luau:75-78` | `Put the crosshair on it, then {if input == "Touch" then "tap BEAM or ROCKS" else string.lower(controls.special)} for your big attack. {controls.charge} to charge through a street.` | `Put the sights on a target, then {if input == "Touch" then "tap BEAM or ROCKS" else lowerFirst(controls.special)} for your big attack. {controls.charge} to charge through a street.` | `string.lower(controls.special)` lowercases key/button names (`press r`, `press x`, `press square`); "on it" has no noun before it. |
| must fix | `src/shared/TutorialRules.luau:104` | `Walk up to a stand at your factory. {controls.board} to buy units and weapons, or to jump in a tank or gunship.` | `Walk up to a stand at your factory. {controls.board} to buy units and weapons, or jump in a tank, gunship or sub.` | Omits The Deep's Attack sub (`UnitContract.luau:131`), making the tutorial inaccurate on half the maps. |
| must fix | `src/client/Controllers/TitleController.luau:20` | `Commanders: a buggy and a helicopter wait where you start.` | `Commanders: a buggy and a helicopter or sub wait where you start.` | Factually wrong on The Deep, where a submarine spawns instead of a helicopter (`TransportService.luau:147`). |
| must fix | `src/shared/CityCoreContract.luau:43` | `All cores heal when hit` | `All cores recharge a shield` (or `Cores recover 15% health on hits`) | Reads to a 9-year-old as if hitting a core heals it unconditionally; in `CityCoreService.luau:46-47` it restores 15% once every 25 seconds. |
| must fix | `src/client/Controllers/UnitShopController.luau:305` | `{free} of yours is ready. Jump straight in.` | If `free == 1`: `1 of yours is ready. Jump straight in.` Else: `{free} of yours are ready. Jump straight in.` | Broken subject-verb agreement ("2 of yours is ready") whenever a commander has two or more idle tanks or gunships. |
| must fix | `src/client/Controllers/BuildController.luau:33` | `Gun` | `Machine gun` (or `MG` if width is kept at 70 px) | Calls the `MachineGun` archetype "Gun" in the build tray while every other screen uses "gun" for all four turret types. |
| must fix | `src/client/Controllers/BuildController.luau:346` | `{cancel}: CANCEL` (becomes `CIRCLE: CANCEL` on PlayStation) | Widen button or shorten to `{cancel}: BACK` / use `Buttons.CreateCap` icon + `CANCEL` | `CIRCLE: CANCEL` (14 chars, 12 px GothamBlack) overflows the fixed 100 px `cancelBtn` width on PlayStation. |
| must fix | `src/client/Controllers/EvacuationController.luau:147` | `{key}REPAIR CORE\n{repair.Cost} POINTS` (becomes `D-PAD LEFT: REPAIR CORE\n180 POINTS` on gamepad) | `{key}REPAIR\n{repair.Cost} PTS` (or show a small key cap) | `D-PAD LEFT: REPAIR CORE` (23 chars, 11 px GothamBlack) clips inside the fixed 172 px `RepairCoreButton` on Xbox and PlayStation. |
| must fix | `src/client/Controllers/TutorialController.luau:248` | `{name(ButtonA)}: next   {name(ButtonB)}: close   {name(ButtonR1)}: other side` | `{name(ButtonA)}: next  {name(ButtonB)}: close  {name(ButtonR1)}: switch` | On PlayStation (`CROSS: next   CIRCLE: close   R1: other side`, 44 chars at 14 px) overflows the 328 × 20 px single-line box and clips. |
| must fix | `src/client/Controllers/ChooserController.luau:530` | `{words}\nLEFT STICK: move   {name(ButtonA)}: choose   {name(ButtonB)}: back` | Use a 1-line City hint or increase `hint` height above 46 px | On the City step, `HINT.City` already has 2 lines; appending the gamepad line makes 3 lines at 16 px inside a 46 px box, clipping the bottom line. |
| must fix | `src/server/Services/TurretService.luau:703` | `displayName` produces `Rocket` (displayed as `ROCKET`) | Map archetype IDs to `Machine gun`, `Minigun`, `Cannon`, `Rockets` | Calls the Rocket turret singular `Rocket` in prompts while every other UI (`BuildController`, `CaptureMarkerController`, `TurretStatusController`, `VitalsController`) calls it `Rockets`. |

### Should fix

| Priority | Location | Current text | Replacement | Reason |
| --- | --- | --- | --- | --- |
| should fix | `src/shared/MapRoster.luau:29,39` | `STORM ISLAND`, `THE DEEP` | `Storm Island`, `The Deep` (and `string.upper(map.name)` on the map card) | Storing map names in ALL CAPS makes them shout mid-sentence (`Jump into the battle on STORM ISLAND right now!`, `Your vote: STORM ISLAND.`). |
| should fix | `src/shared/CityCoreContract.luau:35` | `While it stands, cores heal a bit when hit` | `While it stands, cores recover some health every 25s when hit` | Clearer and matches `CityCoreService.luau:46-47` (`AEGIS_COOLDOWN_SECONDS = 25`). |
| should fix | `src/shared/KaijuRoster.luau:79` | `Burns with a cold beam and drags whole squads into its whirlpool.` | `Blasts with a cold beam and drags whole squads into its whirlpool.` | "Burns with a cold beam" is contradictory for a 9-year-old; Maelgrim fires an icy beam. |
| should fix | `src/shared/WeaponContract.luau:49` | `One heavy shot from far away. Great on weak spots.` | `One heavy shot from far away. Great on glowing spots.` | Uses "weak spots" instead of "glowing spots", which the guide and tutorial use everywhere else. |
| should fix | `src/shared/UnitContract.luau:132,153` | `Slows the kaiju. You can drive it` (Gunship); `Slow, tough and hits hard. Drive it` (Siege tank) | `Slows the kaiju. You can pilot it` (or `Jump in and pilot it`); `Slow, tough and hits hard. You can drive it` | Gunship is flown (`Fly gunship` prompt), not driven; Siege tank drops "You can" and reads abruptly compared with Tank. |
| should fix | `src/shared/GuideRules.luau:227,255,305` | `{controls.board} by the gun to aim it.` / `{controls.board} beside a vehicle for a fast ride.` | For Touch, phrase as `Walk up to a gun and tap the button.` / `Walk up to a vehicle and tap the button for a fast ride.` | On Touch, `Tap the button beside a vehicle` sounds as if the button is on the vehicle itself rather than on the bottom HUD once nearby. |
| should fix | `src/client/Controllers/HudController.luau:638,656,642` | `{string.upper(hit.displayName)}: {pct}%`, `YOUR CORE: DESTROYED`, `CORES BROKEN: {broken}/{#cores}` | Shorten gauge labels to `{city}: {pct}%` (or give wider gauge), `CORE LOST`, `CORES: {broken}/{#cores}` | On compact phones the top-bar gauges are ~130 px wide; `ARC POWER PLANT: 100%` and `YOUR CORE: DESTROYED` truncate with `...`, hiding the health % or state. |
| should fix | `src/client/Controllers/HudController.luau:311-410` | Mix of `Reduced Effects: OFF`, `Show me what to do: ON`, `HOW TO PLAY`, `LEAVE THE BATTLE`, `SURE? PRESS AGAIN TO LEAVE`, `You are in the lobby` | Use one casing style across the five Settings buttons and device-neutral `Are you sure? Confirm to leave` | Four different casing styles in one menu, ALL CAPS confirmation sentence, and `PRESS AGAIN` does not fit touchscreens. |
| should fix | `src/client/Controllers/HudController.luau:341-351` | `controlsLabel` (`Size = 1,-28, 0,60`, `TextSize = 11`) showing `getControlsSummary()` | Increase drawer/label height or cap listed controls | With 6–8 active commander controls on keyboard or gamepad, the summary wraps past 60 px and spills past the bottom of the Settings drawer. |
| should fix | `src/client/Controllers/AirstrikeController.luau:402,414,418,444` | `LASER SLIPPED. BOMBERS GONE`, `BOMBERS IN {n}. HOLD IT THERE`, `NEXT BOMBERS IN {n}`, `BOMBERS IN {n}. HIDE FROM THE LASER` | `LASER LOST — BOMBERS GONE`, `BOMBERS IN {n}s — HOLD AIM`, `NEXT BOMBERS IN {n}s`, `BOMBERS IN {n}s — HIDE!` | Missing `s` unit on countdowns, clipped/shouting ALL CAPS sentences, and long unwrapped single-line pills on phones. |
| should fix | `src/client/Controllers/PresenceController.luau:140` | `{how} to keep playing.\nBack to the lobby in {left}.` | `{how} to keep playing.\nBack to the lobby in {left}s.` | Missing time unit (`s`) after `{left}`. |
| should fix | `src/client/Controllers/KaijuIntelController.luau:233` | `{name} IS UNDER ATTACK! GO AND HELP` | `{name} UNDER ATTACK! HELP OUT` | 44 characters in ALL CAPS on one unwrapped 14 px GothamBlack line (`ARC POWER PLANT IS UNDER ATTACK! GO AND HELP`); spans almost the entire phone width. |
| should fix | `src/client/Controllers/QueueController.luau:85` | `{wish} So {does/do} {listOf(rivals)}: one of you is drawn.` | `{wish} {listOf(rivals)} also want to be the kaiju — one of you is picked.` | If you picked Brontide and a rival picked Tecton, "You want to be Brontide. So does Alex" implies they also picked Brontide. |
| should fix | `src/client/Controllers/QueueController.luau:174` | `This game is full. You go first in the next one.` | `This round is full. You're first up in the next one.` | "This game is full" sounds like the Roblox server is full rather than the current round. |
| should fix | `src/client/Controllers/QueueController.luau:186` | `Step on the glowing pad and choose COMMANDER to jump in now!` | `Step on the glowing pad and choose BE A COMMANDER to jump in now!` | Card label in `ChooserController.luau:196` is `BE A COMMANDER`, not `COMMANDER`. |
| should fix | `src/client/Controllers/UnitShopController.luau:363,373-376` | Chip: `ATTACKING`/`GUARDING`, `SEND TO ATTACK`/`CALL BACK`; control hint: `UNITS: ATTACK`/`UNITS: GO HOME` | Use `GUARD` / `ATTACK` everywhere (e.g. `D-PAD DOWN: ATTACK` / `D-PAD DOWN: GUARD`) | Three different words (`GUARDING`, `CALL BACK`, `GO HOME`) for one order, and `D-PAD DOWN: SEND TO ATTACK` (26 chars) makes the top-right chip very wide on PlayStation/Xbox. |
| should fix | `src/client/Controllers/UnitShopController.luau:438` | `{L1} or {R1} to turn the page, {B} to leave.` | `{L1} or {R1} to switch tabs, {B} to close.` | "Turn the page" sounds like a book rather than shop tabs, and "to leave" can sound like leaving the battle. |
| should fix | `src/client/Controllers/VitalsController.luau:35,79` | `SCOUT HELICOPTER`, `SCOUT SUBMARINE` | `HELICOPTER`, `SUBMARINE` | `TransportService.luau:182` calls these `Helicopter` and `Submarine`; adding "Scout" blurs them with the factory's `Scout drone`. |
| should fix | `src/server/Services/TurretService.luau:372,708` | `Upgrade T{nextTier} ({cost} pts)` | `Upgrade Tier {nextTier} ({cost} PTS)` (and allow slightly wider prompt or smaller text on phones) | `T2` is jargon for a 9-year-old when every other screen writes `Tier 2`; also 20 chars at 15 px clips on 188 px compact phone interact buttons (`InteractController.luau:53`). |

### Nice

| Priority | Location | Current text | Replacement | Reason |
| --- | --- | --- | --- | --- |
| nice | `src/client/Controllers/HudController.luau:72` | `Left thumb: move. Drag with the right: look.\nTap the round buttons to attack.` | `Left thumb: move. Drag on the right: look.\nTap the round buttons for actions.` | Round touch buttons also cover non-attack actions (`UP`, `DOWN`, `GET OUT`, `SWAP`). |
| nice | `src/client/Controllers/TacticalMapController.luau:374` | `◆ Core    X Lost\n● Gun     ▲ Player\n■ Tank  ✚ {flyer}  ○ Scout  ⌂ Factory` | Note `▲ Player / Kaiju` and `■ Tank / Supplies`, and use `Sea drone` on The Deep | Supply crates also use `■` (amber) and the AI kaiju also uses `▲` (red), neither of which is mentioned in the legend. |
| nice | `src/server/Services/RoundService.luau:107` | `{name} ({math.round(topDamage)} dmg)` | `{name} ({math.round(topDamage)} damage)` | Avoids `dmg` abbreviation on a wide results card where `damage` fits cleanly for younger players. |
| nice | `src/shared/BroodContract.luau:222` | `ENOUGH OUT` | `PACK FULL` | Clearer and more natural game wording for a 9-year-old when max hatchlings are already active. |
| nice | `src/client/Controllers/ChooserController.luau:63-64` | `...one of them is drawn.` / `...it is drawn.` | `...one of you is picked at random.` / `...it is picked at random.` | "Drawn" (as in drawing lots) is less familiar to 9-year-olds outside formal British English. |
| nice | `src/client/Controllers/UnitShopController.luau:310` | `Buy one and drive it out yourself` | `Buy one and pilot it yourself` (or branch on flying vs ground) | Also shown on the Gunship row, which is flown rather than driven. |
| nice | `src/client/Controllers/HudController.luau:707` | `Or step on the glowing pad to change sides.` | `Or step on the glowing pad to change your pick.` | Stepping on the pad lets players change map, kaiju, or city as well as side. |
| nice | `src/client/Controllers/AirstrikeController.luau:402-444` | Refers to `BOMBERS` on both maps | Consider `SEA RAYS` / `STRIKE` on The Deep | On The Deep the aircraft models are underwater metal rays (`SeaManta`, line 236), though keeping `BOMBERS` for consistency is acceptable. |
