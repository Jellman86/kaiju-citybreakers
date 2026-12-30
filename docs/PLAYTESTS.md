# Playtest log

Automated Studio runs validate integration and instrumentation; they do not count as human playtest evidence. Human sessions record age band only when freely volunteered and necessary, never names, account IDs, or chat.

## 2026-12-30 — The first numbers on who wins

- **Where from:** Roblox's Analytics Query API, read on 30 December for 28 and 29 December. The 30th was not in yet. At most two people a day, none of them new, so this is a handful of rounds by the same few players and not a measure of balance.
- **Who wins:** 28 results came in, one for each player in each finished round. The 12 oldest carry no side or outcome. The other 16 are about 12 rounds (two players in one round give two results, and which belong together is worked out from the hour and the map). The kaiju's side won about 9 of them and the commanders about 3.
- **Before or after the kaiju lost 10% of its health:** nearly all before. Only one finished round is from version 39 or later, and the kaiju won it. The worry that the kaiju is now too weak has nothing for it or against it yet.
- **Tablets:** on 28 December, 12 visits of 12 minutes on average with 14 finished rounds, so little more than one round a visit. On consoles, 3 visits of 35 minutes with 13 finished rounds, so about four. **Hypothesis:** the game closes itself on the tablet around the change from one round to the next. It fits as well with somebody who stops after a round. Measure: ask the person with the tablet, or watch one go from the results into the next round.
- **Planes** were flown 8 times on 28 December, 7 of them on Storm Island.
- **Nothing was changed** on these numbers.

## 2026-12-29 — Version 41 is published, with all ten badges

- **Published:** place version 41 at 01:21, built from commit `e75847b`. The only change since version 40 is the numbers of `Climber`, `Nest`, `Treasure`, `Deep` and `Moon`. Roblox's own server reports version 41 with 475 scripts, none of the test tools, and all ten badges by name, all enabled. **Nobody has played it yet: n = 0.**
- **What was run:** all the checks on the code. The badges themselves were tried in Studio for version 40, see below.
- **Still not tried:** a badge really being given by Roblox, somebody coming back with one, and the suites with several players.
- **Numbers from Roblox can now be read** (Analytics Query API). Before version 37: between 1 and 4 players a day, 42 visits up to 27 December, on average 9 minutes on a tablet and 29 on a console. Whether tablets close the game by themselves is not known. Who wins the rounds is counted from version 37 on and shows up to a day later. Frame rate and crashes are only shown from 100 players a day.

## 2026-12-28 — Version 40 is published, with the first five badges

- **Published:** place version 40 at 18:47, built from commit `da469d0`. Roblox's own server reports version 40 with 475 scripts, none of the test tools, and the five badges by name, all enabled. The call that asks which badges somebody has was run there too, and answered with an empty list, which is right. **Nobody has played it yet: n = 0.**
- **What was run:** all the checks on the code, and one agent in Studio on one Mac, one player, on three maps and both sides. All ten were earned by doing what they ask for, except that rounds were ended by hand: `First`, `Saved`, `Smashed`, `Grown`, `Pilot` (with the gun alone, and that found that only missiles counted, which is mended), `Climber`, `Nest`, `Treasure` on both sides, `Deep` and `Moon`. No script errors of ours. Losing a round gave no badge for winning it.
- **Someone who has played before:** made up in Studio, as there are no badges there. The lobby says WELCOME BACK, the button I'VE PLAYED BEFORE is gone and the next round is one with a surprise.
- **Not tried:** a badge really being given by Roblox, and somebody coming back with one. That needs the published game and a player.
- **Not run: the suites with several players**, as with versions 38 and 39.
- **Still to come:** `Climber`, `Nest`, `Treasure`, `Deep` and `Moon` were not on Roblox yet, as it gives away five badges a day. They came with version 41.

## 2026-12-28 — Version 39 is published, and every screen was looked at

- **Published:** place version 39 at 16:50, built from commit `4f3a7ed`. Roblox's own server reports version 39 with 472 scripts, and none of the test tools. **Nobody has played it yet: n = 0.**
- **Every screen, by one agent in Studio on one Mac**, one player, with the PS5, iPad and small phone presets, on the code that was published: the PLAY questions, choosing a city, the briefing, on foot, building, the big map on both sides, the shop, tank, gunship and jet, a young and a grown kaiju, evolving, and the results. Not every screen on every device. No script errors of ours. What was missing or covered is listed under version 39 in the [changelog](../CHANGELOG.md).
- **Not run: the suites with several players.** They have not been run on version 38 either. Never tried with two people: guns in somebody else's city, two commanders at one airbase stand, and the vote about the computer's city with more than one voter.
- **Not looked at:** the screen for watching others, which needs a second player, and the screen in a jet on a phone.
- **To watch:** the kaiju has a tenth less health, commanders have more guns between them and faster planes. On paper that takes a kaiju against two commanders from 58% of rounds won to between 38 and 47%. If the family finds it weak against a team, that is where to look first.

## 2026-12-28 — The owner's family plays version 38

- **Who and how:** the owner and family on a PlayStation 5, the published version 38 (commit `e601589`), the same afternoon. How many played, and how many rounds, was not said, so this counts as **one report**. Nothing was measured; this is what they said.
- **Good:** "Pretty good." "The performance on the PS5 is fine." "Planes are good, actually."
- **Asked for:** a stand at the airbase like the one at the factory to climb into a vehicle at; your own guns in the city of a commander you are helping; every gun in a fallen city destroyed; about 10% less health for the kaiju. Later the same day: planes 10% faster and 10% harder, and a look at every screen, because the vote about the computer's city could not be found.
- **What was done:** all of it, in version 39 ([DECISIONS.md](DECISIONS.md)). The slowness reported for version 37 is closed on their word; there is still no number from the console.

## 2026-12-28 — Version 38 is published, without the several-player suites

- **Published:** place version 38 at 15:14, built from commit `e601589`. Roblox's own server reports version 38 with 471 scripts, and none of the test tools.
- **Not run: the suites with several players.** The PC they need was in use, and the owner said to publish and that they would test it themselves. The start of a round, the gun limit, the computer's city, the airbase, the planes and the nests have **never been tried with two or more people.**
- **What was run:** all the checks on the code, and one agent in Studio on one Mac: a round begun on each of the three maps, on both sides, in Core Attack and Total Destruction, without a script error of ours; a mine laid with five guns standing; the keys of a gun next to you resting while one is being placed; a helicopter thrown at a hotel, which burst on the wall, slid down it and lay in the street after a second.
- **Reviews:** two fresh bug reviews before the last changes and one of them. That one found seven faults, all mended before publishing: a mine near your own gun took the gun down; hidden prompts still answered to their keys; one hitch every few seconds kept the picture at half detail for minutes; holes sank into round towers. A mine, a hitch and a map that loads slowly now have tests or were tried.
- **No game critic has scored version 38.** The last mark is 7 out of 10, for version 37.

## 2026-12-28 — What makes the game slow, measured on a PC

- **Who and how:** one agent on a Windows PC (RTX 4070), Studio with the PlayStation 5 preset at 1080p and graphics level 21, commit `ffede90`, standing still at fixed places and in a fight. **These are not numbers from a PlayStation**; they show what costs most, not how fast it runs there.
- **Shadows cost most.** Without them the graphics work fell by 40 to 45% on Storm Island (`5.60` to `3.07` ms from 150 studs up), by 31% in The Deep and 32% on The Moon. In an island street `1.41` million triangles cast one: wall panels `570,000`, 281 cars `320,000`, roof edges `175,000`, trees `100,000`.
- **The hitches** came from more than 2,000 trees removed in one picture; the worst took `39` ms.
- **The old quality control slept** between 38 and 54 pictures a second.
- **Not the problem:** our own scripts, `3.3` ms a picture for the player and `0.66` ms on the server in a fight.
- **What was done:** shadows only from cores and house roofs, near cars and trees; scenery removed for at most 1 ms a picture; `QualityRules`, with its own tests. On paper `1,383,000` shadow triangles become `377,000`. **Not measured again since.**

## 2026-12-28 — The first person plays version 37

- **Who and how:** one adult, on a PlayStation 5, the published version 37 (commit `851df57`), a few rounds over an afternoon. **n = 1**, and it is the owner. Nothing was measured; this is what they said.
- **Good:** the fighter jets "seemed good".
- **Not good:** it is "pretty slow". Other planes flew "back and forward a little bit". After a game the next one began by itself. The first game did not ask for a map. Starting in a tank. The computer's kaiju got stuck on the island's bridges. In one against one the kaiju arrives "pretty quickly". Thousands of points buy so many guns that the kaiju always loses. On The Moon the island's cities stood on the horizon. The game's icon "looks a bit naff".
- **Asked for:** time to get the city ready, signs to the factory, the airbase and the nest, higher ceilings for planes and helicopters, a computer to fill the empty places.
- **What was done:** all of it is in version 38, in [DECISIONS.md](DECISIONS.md), except that how slow it is still has no numbers from the console. What costs most was measured on a PC (above).

## 2026-12-28 — Version 37 is published

- **Published:** place version 37, built from commit `851df57`, 2026-12-28. Roblox's own server reports version 37 with 455 scripts, and none of the test tools. **No person has played it yet, and nobody has listened to it.**
- **Several players, one fresh Studio each, on a Windows PC, on the published commit:** Siege with three clients passed 52 of 52 and Rounds with two passed 59 of 59, on Storm Island, in The Deep and on The Moon. No script errors of ours.
- **Found on the way:** the same suites failed at first at the strike warning. The PC's monitor had gone to sleep and the game drew no pictures at all, so nothing that waits for a picture ever came. It was the test and not the game; how to avoid it is in [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md).
- **Not explained:** the check that a factory builds for a commander with points to spend failed once on `7e54dea`, and passed in all seven runs after that.
- **Reviews:** the last game critic, told nothing of the earlier marks, gave 7 out of 10 (the first five minutes 7.5, the kaiju 7.5, the commander 8, looks 8, clarity 6, playing again 5).

## 2026-12-28 — Driving with the view behind, and the button for those who know the game

- **Who and how:** one agent in Studio on one Mac, commit `55a86cc`. The way it goes was found by the owner on a console; **nobody has tried the mended one on a device.** WASD was read as a stick (`StudioInputKind` on `Touch`), the view was turned `178` degrees away from the nose, and W was held.
- **Buggy:** came round in `1.3` seconds in the space of about `25` studs and drove off where the view pointed at `78` studs a second. From `130` degrees, just past the old turning point, the same in `1.2`. With S it backed up in a straight line, as it should.
- **Tank:** round on the spot in `2.5` seconds. **Transport helicopter:** `1.7`, climbing all the while. **Gunship:** `0.9`; it moves where it is sent at once and its nose follows.
- **I'VE PLAYED BEFORE:** pressed with Enter on the first card, which then says WELCOME BACK. The round that followed was a surprise round, and the marks of the run start with an empty one.
- **The winner's picture:** on the island LOBBY gave the camera back. On The Moon the lamp and the sun together left no face in the helmet. The lamp keeps a quarter of its strength where the sun shines now, and the face can be seen. Not looked at again in the shade.
- **Not tried:** a real thumbstick or a finger.

## 2026-12-28 — The winner behind the results

- **Who and how:** one agent in Studio on one Mac, no person has played it. Rounds were ended with the Studio hooks (`StudioTry "last"`, `RunTest "finish"` and `"clock"`).
- **A kaiju won:** Brontide on the island (large screen), Maelgrim in The Deep and Perigon on The Moon (iPad). It roars, the camera draws back, and all of it is under the card.
- **Commanders won with the kaiju down:** three cities on the island (large screen, iPad, PS5 size). The first version stood too close to tell that it was a kaiju, the second had buildings in front of it, and the third had a post at the edge of the picture. The place is chosen by what can be seen from it now.
- **Commanders won in The Deep, with reduced effects on:** the card is there at once and nothing moves.
- **Commanders won on time:** The Moon, iPad: in front of the rocket they saved.
- **A kaiju lost to cities nobody commands:** Maelgrim at Storm Peak and Tecton in the quarry, large screen and phone.
- **Afterwards:** walking, LOBBY and PLAY AGAIN each give the lobby back with the camera as it was, no copies are left behind, and the next round starts as usual. No script errors of ours.
- **Four commanders:** seen with four copies of one avatar in a throwaway build. The first try had the camera inside a parked car: cars are only drawn, so nothing could find them. They are taken off the street round the picture now (`TakeCar`).
- **Not seen:** two or more real players in one picture.

## 2026-12-28 — The commander's start, the outline and the cards

- Environment: Roblox Studio on macOS, one player, by hand and by script, on all three maps. **Zero human testers.** Uncommitted work on top of `7d264d1`.
- **A newcomer's start:** on the island, in The Deep and on The Moon they stood at the vehicle stand with the card "Your factory is building it. Stay here and you will be in it!" and sat in the tank after `4.6` to `6.8` seconds.
- **The first young:** they came at `21` to `25` seconds. An idle commander lost the whole tank to them by about `60`. After the change it stood still for `70` seconds and the tank never went below half.
- **A tank in a gun's ring** took the gun in `5` seconds, so the card no longer says to get out.
- **A wider camera at a power station** was tried and dropped: the station was as hidden as before and the kaiju looked smaller. The outline was tried in its place. Roblox draws only the nearer of two outlines on one spot of the screen, so the kaiju goes without its own thin one for as long. Seen at a station and at a core as Tecton, gone again once the station was down and while the evolution cards are up.
- No script errors in any of them.
- **Not judged:** whether the outline helps or distracts, and whether anybody minds being put in a tank.

## 2026-12-28 — Torpedoes, hitting back, the bomb and the first half minute

- Environment: Roblox Studio on macOS, one player, by hand and by script. **Zero human testers.** Uncommitted work on top of `2c12af1`.
- **Torpedoes on the computer's kaiju:** three fired, one knocked back by it, two hits of `200`, the last one threw it about `200` studs.
- **Torpedoes on a player's Maelgrim:** with a smash every `0.7` seconds three of three went back and the submarine sank. Without any, all three hit, the kaiju was pushed `20` studs against the wall of its rift, and the bubble and the wakes can be seen well.
- **A bomb on Tecton's back:** set after `4` seconds, off after `2.4`. The computer's kaiju threw the climber off in other tries.
- **A throw** of the same strength went `26` studs before the fix to landing and `97` after.
- **First half minute as Brontide:** first wall down `10` seconds after setting off, chain at x5 and `40` of `140` energy two seconds later.
- No script errors in any of them. The capture tool does not show signs that are always on top, so the numbers over the kaiju's head were checked by reading them from the running game.
- **Not judged:** whether hitting back is too easy, whether the push is fun or a nuisance to the commander's own tanks, frame rate on a device.

## 2026-08-02 — Dormant factory, asymmetric turrets, sustained Beam, and vehicle-AI smoke

- Static gate: repository standards, StyLua, Selene, parse validation, Rojo build, and `git diff --check` passed with zero errors or warnings.
- A single freshly restarted Studio process loaded the rebuilt `build/KaijuCitybreakers.rbxlx`; server and client reached `Active`, registered four turrets, spawned the bounded rogue kaiju, and emitted no gameplay-script runtime error.
- An earlier in-memory run was rejected as evidence: Studio reused an already-open place containing three saved runtime vehicle proxies. Startup now deletes a stale `RuntimeReinforcements` folder and resets `SpawnSequence` before registration, preventing an Edit-time artifact from impersonating neutral production.
- After several active minutes the neutral factory still reported `Operational`, spawn sequence `0`, and zero runtime vehicles. A stable server-side human hold then changed it to `Human/Captured` and produced exactly one first vehicle.
- A human hold captured a neutral turret as `Human/Owned`; the same-duration kaiju hold left another turret `Neutral`, with progress `0`.
- One normal client-to-server Beam request kept exactly two reusable local beam segments active, ran for the configured four-second session, and changed the selected turret from `300/Neutral` to `0/Destroyed`.
- The captured factory reached its bounded `2` tank/`1` helicopter cap. When a hostile kaiju was placed at a visible 95-stud test position, a tank entered `Engaging`, replicated a stable `player:` target ID and aim point, fired twice, and applied `180` total damage through normal projectiles.
- The desktop reticle measured `0.555` of viewport width and `0.500` of viewport height after the GUI-inset correction.

This is an engineering smoke, not a human gameplay result. Physical-device and two-player tests must still judge capture readability, Beam steering/comfort, turret destruction feedback, vehicle fairness, and fun after publication.

## 2026-08-01 — Kaiju Feel Lab integration

- Build commit: `3583660`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP synthetic navigation and input; **zero human testers**.
- Systems: generated greybox, scaled R15 placeholder, camera, round state, charge, server-authoritative smash, three-state wall, local debris, H1 timestamps.

### Run A — first vertical path

- Character scale reported `4` and wall began `Intact` with health `2`.
- Synthetic navigation approached the target; two `E` inputs changed the wall to `Collapsed`, health `0`.
- Instrumentation: first hit `39.59s`; first collapse `40.66s`.
- No runtime errors appeared in server or client output.
- Issue found: the template baseplate spawn competed with the lab spawn.

### Run B — charge path after corrections

- Disabled the template spawn and removed the overlapping runtime baseplate.
- Replaced a one-frame velocity assignment with a short native `LinearVelocity` constraint because the Humanoid controller immediately neutralized the former.
- Spawn position was near the intended `z=38` start.
- First charge moved the root from approximately `z=32.20` to `z=11.50`; the constraint self-removed after its `0.45s` budget.
- A second charge followed by two validated smash inputs collapsed the wall.
- Instrumentation: first hit `32.76s`; first collapse `33.69s`.
- No runtime errors appeared in server or client output.

### Decision

The engineering path passes: the full action-to-server-to-destruction-to-client-effect loop works. H1 does **not** pass yet because synthetic input cannot establish usability or enjoyment. The next evidence step is an uncoached human test measuring time to first collapse, confusion points, control comprehension, and voluntary replay.

## 2026-08-01 — Brontide city readability integration

- Build commit: `98ab84f`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP inspection, navigation, and direct client ability requests; **zero human testers**.
- Systems: original primitive Brontide shell, late-loading avatar concealment, low-poly city dressing, existing charge/smash/destruction loop.

### Results

- Brontide spawned with `32` visible shell parts and `0` visible avatar parts, including after the character appearance load path.
- The generated city contained `197` descendants; the gate began `Intact` with health `2`.
- Two client ability requests passed the real server validation and hitbox path, changing the gate to `Collapsed` with health `0`.
- Charge moved the root from approximately `(0.58, 12.53, -7.26)` to `(-9.70, 16.38, -25.20)` while facing the gate.
- No runtime errors appeared in server or client output.
- Studio's synthetic keyboard tool did not activate the `ContextActionService` bindings in this session, despite reporting success. This is a test-harness limitation; keyboard, touch, and gamepad input still require the planned human test.

### Decision

The visual integration and existing server-authoritative loop pass automated regression. The ten-second kaiju/city recognition target remains unproven until an uncoached player sees the build. Do not treat primitive detail or synthetic traversal as evidence of art appeal, control comprehension, or fun.

## 2026-08-01 — Cross-device input integration

- Build commit: `2080617`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP binding inspection and synthetic gamepad input; **zero human testers**.
- Systems: shared action bindings, gamepad triggers, generated touch actions, preferred-input prompts, and safe-area HUD.

### Results

- The live charge action exposed `Q`, left Shift, left trigger, and `B`; the smash action exposed mouse click, `E`, and right trigger.
- Both actions reported `createTouchButton = true` with the expected `CHARGE` and `SMASH` labels and descriptions.
- A synthetic left-trigger press moved Brontide approximately `20` studs through the real validated charge path.
- After navigation into range, two synthetic right-trigger presses changed the gate from `Intact` to `Collapsed` through the real server hitbox and destruction path.
- The HUD reported `CoreUISafeInsets`, clipping to the device safe area, and the keyboard/mouse prompt for the desktop session.
- No runtime errors appeared in server or client output.

### Unverified

The desktop Studio session reported no touch hardware, so button appearance, thumb reach, camera drag coexistence, and touch prompt switching were not physically tested. These require Studio phone/tablet emulation and then at least one representative touchscreen device. A controller user must also verify comfort and glyph comprehension; synthetic input proves routing, not usability.

## 2026-08-01 — Cursor-facing desktop movement integration

- Build commit: `78604c2`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP synthetic mouse, held keyboard movement, and gamepad attack input; **zero human testers**.
- Systems: cursor-to-world raycasting, yaw-only character facing, camera-relative movement, preferred-input auto-rotation, and the existing authoritative smash path.

### Results

- Keyboard/mouse mode reported `Humanoid.AutoRotate = false` and loaded the new `AimController` without runtime errors.
- Moving the cursor to the right changed the root look vector to approximately `(0.93, 0, -0.38)`; moving it left changed the vector to approximately `(-0.94, 0, -0.35)`. Root position remained fixed during both observations.
- Holding `W` for about `1.5` seconds moved Brontide approximately `37` studs camera-forward while the creature continued facing diagonally toward the right-side cursor, confirming that movement and facing are independent.
- From attack range, two synthetic right-trigger smashes followed the real remote, server hitbox, and destruction path, changing the gate from `Intact` with health `2` to `Collapsed` with health `0`.

### Unverified

Studio's mouse-click automation intersected CoreGui rather than the game viewport, so the click binding itself was not re-proven in this run. The cursor-facing behaviour, independent movement, and downstream authoritative attack direction passed; natural mouse feel and preferred-input transitions still require a human desktop playtest. Gamepad and touch retain native auto-facing by code and still require the representative-device checks recorded above.

## 2026-08-01 — Behind-kaiju mouse camera integration

- Build commit: `7431b64`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP synthetic relative mouse movement, wheel input, obstruction probe, keyboard movement, and gamepad attack input; **zero human testers**.
- Systems: locked-center mouse input, scriptable orbit camera, camera-forward creature facing, zoom, camera collision, and the existing authoritative smash path.

### Results

- Desktop mode reported a `Scriptable` camera, `LockCenter` mouse behaviour, hidden cursor, and `Humanoid.AutoRotate = false`.
- Repeated rightward mouse movement rotated the camera and Brontide from straight ahead to a horizontal direction of approximately `(-0.67, 0, -0.74)`. Their normalized horizontal look vectors maintained a dot product of exactly `1`, confirming that the creature's back remained toward the camera.
- Two wheel-up inputs reduced the camera arm from `42` to `36` studs.
- A temporary client-only obstruction placed behind Brontide shortened the visible camera arm from the configured `36` studs to approximately `9.25` studs, confirming that the collision ray prevents wall clipping. The probe was destroyed immediately after measurement.
- From attack range, two synthetic right-trigger smashes followed the real remote, server hitbox, and destruction path, changing the gate from `Intact` with health `2` to `Collapsed` with health `0`.
- No gameplay runtime errors appeared in client or server output.

### Unverified

Synthetic pointer movement proves camera routing and alignment, not comfort. A human desktop player must still judge sensitivity, pitch limits, zoom range, motion comfort, and whether locked-center smash clicking feels natural. Studio's automation cannot send Escape because Roblox reserves it for CoreGui, so the coded menu-open cursor release also needs a manual check. Gamepad and touchscreen keep Roblox's native camera/facing path and retain the representative-device checks recorded above.

## 2026-08-01 — Responsive iPad action controls

- Build commit: `8a11eb3`
- Environment: Roblox Studio device simulator, one local client and server.
- Operator: Studio MCP device configuration, runtime rectangle inspection, and screenshots; **zero human testers**.
- Systems: ContextActionService touch buttons, resolution-aware sizing, orientation reflow, native Jump avoidance, and screen-bound checks.

### Reproduction

- On iPad A16 landscape (`1179×819` runtime viewport), the former 96 px `CHARGE` rectangle ended at x=`951` while `SMASH` began at x=`948`, producing a three-pixel overlap.
- After separating the pair, both still intersected the lower edge of Roblox's native 120 px Jump button because that control is created later than `ContextActionGui`.

### Results

- iPad A16 landscape (`1179×819`): 95×95 px action targets, 15 px gaps, no action/action or action/Jump overlap, and both rectangles fully inside the viewport.
- iPad A16 portrait (`819×1179`): 96×96 px targets stacked left of Jump, 15 px horizontal and vertical separation, no overlaps, and both rectangles fully inside the viewport even though their positions extend beyond the narrower action frame.
- iPad 6th Generation landscape (`1023×768`): 89×89 px targets, 14 px gaps, no action/action or action/Jump overlap, and both rectangles fully inside the viewport.
- Screenshots confirmed circular outlines, readable labels, and clear separation from the native movement and Jump controls.
- No runtime errors appeared in client or server output.

### Unverified

Simulator geometry validates layout but not thumb comfort. A person using a physical iPad should still judge reach, accidental presses, camera-drag coexistence, and whether the vertical action order feels natural. Studio was reset to its default desktop viewport after testing.

## 2026-08-01 — Touch charge legibility regression

- Build commit: `00808ff`
- Environment: Roblox Studio iPad A16 landscape simulation, one local client and server.
- Operator: Studio MCP touch-button input, remote-result instrumentation, transform measurement, and cosmetic-event observation; **zero human testers**.
- Systems: touch charge binding, server-authoritative LinearVelocity, charge tuning, cooldown UI, FOV feedback, particles, and highlight.

### Reproduction

- The original touch button sent a valid charge request and received `accepted = true`, so input routing was not broken.
- It moved Brontide approximately `20.7` studs, matching the former 44 studs/second × 0.45 second budget. At four-times character scale with a distant camera, this read too similarly to ordinary movement.
- Repeated taps during the 2.5-second cooldown were silently ignored by the local cooldown guard.

### Results

- The updated touch charge received `accepted = true` and moved the root from approximately z=`73.82` to z=`23.89`: `49.93` studs through the real server constraint path.
- Client observation recorded both `ChargeEnergyBurst` and `ChargeEnergyHighlight` being created after acceptance.
- Camera FieldOfView peaked at `75`, an 8-degree kick from the configured resting value of `67`, then returned to rest.
- The touch title progressed from `2.5` through `0.1` while the button was dimmed, then restored `CHARGE` and full opacity at cooldown completion.
- No gameplay runtime errors appeared in client or server output.

### Unverified

The engineering and feedback paths pass, but a physical-device player must confirm that the revised distance, effect strength, cooldown communication, and repeat-use rhythm feel satisfying rather than excessive. Studio was reset to its default desktop viewport after testing.

## 2026-08-01 — Reusable destruction contract integration

- Build commit: `6704fbc`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP contract inspection and direct client ability requests; **zero human testers**.
- Systems: tagged structure validation, atomic streaming, state sequencing, dedicated damage queries, collision proxies, client-local variants, and collapse debris.

### Results

- The feel-lab gate registered as exactly one valid destructible with health `2`, state `Intact`, sequence `0`, and atomic model streaming.
- Every visual part had collision, touch, and query disabled. The dedicated `DamageHitbox` was queryable in `DestructibleQuery`; `KaijuAttackQuery` collided with that group and not `Default`.
- Two basic attacks followed the real client remote, server cooldown, bounded hitbox, and authoritative damage path. The server ended at health `0`, state `Collapsed`, sequence `2`.
- Authoritative collision changed from the intact proxy to the collapsed proxy. The client showed `7` collapsed-variant parts and hid every intact and damaged part.
- The collapse event emitted exactly `10` non-colliding client-local debris fragments.
- Instrumentation recorded first hit at `26.70s` and first collapse at `28.06s`; no gameplay runtime errors appeared in client or server output.

### Unverified

This one-client regression does not prove late-join or stream-out/stream-in reconciliation. Those require a two-client streaming test before the city contains enough destructible structures for ordering failures to become difficult to isolate. Performance budgets also need re-measurement after the first representative warehouse, tower, and utility structure set is added.

## 2026-08-01 — Bounded client debris integration

- Build commit: `d21eaae`
- Environment: Roblox Studio desktop, macOS, one local client and server.
- Operator: Studio MCP synthetic stress, lifecycle inspection, microbenchmark, and direct client ability requests; **zero human testers**.
- Systems: prewarmed fixed-cap fragment pool, oldest-active overflow, generation-safe delayed release, material profiles, authoritative collapse, and effect cleanup.

### Results

- A 200-spawn overlapping stress run created exactly `100` parts, peaked at `100` active, recycled `100`, then settled to `0` active and `100` available. Pool destruction left zero test parts in the world.
- The 200-request scheduling block took approximately `3.71 ms` in this Studio session. This is an editor observation, not a target-device frame-time result.
- Across 50 ten-fragment trials, the prewarmed path averaged approximately `0.101 ms`; fresh part creation plus native timed cleanup averaged `0.113 ms`. The observed hot-path reduction was `10.8%` in this session.
- A one-slot adversarial test immediately recycled a part, then allowed the old timer to fire. The newer generation remained active and parented until its own lifetime expired.
- Two real basic attacks left the server gate at health `0`, state `Collapsed`, sequence `2`, with the collapsed collision proxy active.
- The client displayed exactly `10` concrete fragments. Every fragment had collision, touch, query, and shadows disabled; all were unparented after the configured five-second lifetime.
- No gameplay runtime errors appeared in client or server output.

### Decision

Retain the pool because it reduces the representative collapse hot path in this Studio test and, more importantly, makes allocation, active count, overflow, and cleanup explicitly bounded. Do not generalize the microbenchmark to physical mobile performance. Dust particles remain deferred until the Phase 2C archetype scene can be profiled for draw calls and frame time on a representative lower-end device.

## 2026-08-01 — Destructible city archetype integration

- Build commit: `ff95af4`
- Environment: Roblox Studio iPad A16 landscape simulation, one local client and server.
- Operator: Studio MCP inspection, direct client ability requests, and synthetic navigation; **zero human testers**.
- Systems: reusable structure builder, warehouse, signal tower, substation, authored state variants, simple collision proxies, material profiles, and existing server-authoritative combat.

### Results

- Exactly four destructibles registered with unique IDs and atomic streaming: the existing gate plus `north_warehouse`, `north_tower`, and `harbour_substation`.
- The full world changed from the pre-Phase-2C baseline of `203` descendants, `160` `BasePart` instances, and `26` models to `274`, `213`, and `41` respectively. The corresponding SceneAnalysis capture changed from `845` to `916` total instances and from `241` to `309` 3D objects. The triangle/render-pass query returned no valid pass data in this view, so no render-cost claim is made.
- The warehouse, tower, and substation used `28`, `31`, and `27` authored `BasePart` instances respectively, below the provisional ceiling of `35`. All decorative parts were anchored and excluded from collision, touch, and queries.
- Each structure began `Intact` at its configured health. Client ability requests passed the real remote, cooldown, spatial hitbox, and authoritative damage path; one request immediately after a synthetic relocation missed spatially and a normal retry landed. The structures ended at health `0`, state `Collapsed`, and sequence `2` after `3`, `4`, and `3` landed hits.
- Client and server state agreed. Only the collapsed variant was visible; the intact proxy was disabled, the low collapsed proxy was enabled, and the dedicated damage hitbox remained queryable in `DestructibleQuery`.
- Synthetic navigation crossed the collapsed substation from west to east and ended near `(83.2, 12.0, -68.7)` with health `1000` and concrete floor contact.
- No gameplay warnings or runtime errors appeared in client or server output.

### Decision

Retain the builder and all three footprints for the next test slice. They meet the automated contract, budget, authority, and traversal gates without increasing the world bounds or adding an external asset or dependency. Before multiplying them into the mixed district, run a two-client state/late-stream regression. Human target choice, silhouette readability, route comprehension, and representative-device frame and memory cost remain unproven.

## 2026-08-01 — Destruction late-join reconstruction

- Build commit: `eeaf523`
- Environment: Roblox Studio native multiplayer test, one server process, one initial client, then one late client.
- Operator: `StudioTestService` automated orchestration and client observations; **zero human testers**.
- Systems: normal round activation, server-positioned attack setup, client ability requests, authoritative warehouse destruction, replicated attributes, local variant selection, collision proxies, and collapse debris.

### Discovery

The first working-tree run added the second client successfully, but the client did not report within an assumed `350 ms` after joining. The model and its `CollectionService` tag had not necessarily streamed by that deadline. The harness was corrected to wait for the tagged atomic model and its collapsed attributes with bounded 15-second timeouts, matching the production streaming contract rather than assuming instant replication.

### Exact-commit results

- The initial client issued three cooldown-respecting requests through the normal ability remote and spatial hitbox path.
- Server state ended at health `0`, `Collapsed`, sequence `2`; the intact proxy was disabled, collapsed proxy enabled, and damage hitbox remained queryable.
- Both clients independently reported health `0`, `Collapsed`, sequence `2`, no intact or damaged visual parts, and a visible collapsed variant.
- The initial client observed exactly `10` active collapse fragments. The client added after collapse observed `0`, confirming that durable state reconstructed without replaying the historical cosmetic event.
- The harness returned `{ passed = true, players = 2, structureId = "north_warehouse" }` and ended both clients automatically.
- A separate ordinary one-client Play session created no test remote, left the warehouse at its normal health `3`/`Intact` state, and produced no gameplay warnings or runtime errors.

### Decision

The Phase 2 late-join state gate passes for one representative destructible. The corrected bounded wait becomes the regression contract for streamed client observations. District multiplication may proceed, but the later twenty-collapse sequence, stream-out/stream-in movement test, representative-device profiling, and human readability test remain open.

## 2026-08-01 — West park/plaza layout integration

- Build commit: `ea02de3`
- Environment: Roblox Studio iPad A16 landscape simulation, one local client and server.
- Operator: Studio MCP inspection, synthetic navigation, direct client ability requests, camera-clearance probes, SceneAnalysis, and screenshots; **zero human testers**.
- Systems: expanded foundation/crossing, repositioned market shells, park/plaza primitive kit, north connector, district cordons, existing camera, and authoritative gate destruction.

### Results

- The world changed from `274` to `323` descendants, `213` to `251` parts, and `41` to `52` models. Lights remained at `10`. SceneAnalysis changed from `921` to `970` total instances and `309` to `358` 3D objects.
- The `88 × 52` stud plaza and `36` stud warehouse-side turn met their provisional metrics. All decorative geometry was anchored with collision, touch, query, and shadows disabled.
- Synthetic navigation completed crossing → plaza → north connector → spawn and the complete reverse route without jumping or losing health.
- From the plaza centre, all eight radial probes were clear at both 24 and 42 studs, the configured camera-distance range.
- Overhead and player-scale captures showed an open paved centre, green perimeter, trees, entry signals, and west amber/cyan landmark. Four initial parallel paving strips read like parking bays and were replaced with three concentric civic rings before the exact-commit run.
- An explicit working-tree probe found that the old map allowed Brontide to walk around the west gate tower at `x=-90` while the gate remained intact. Two joined district cordons closed both foundation-edge routes. The exact commit stopped the same probe near `z=-23.3` with the gate intact.
- Two normal client attack requests then passed cooldown, spatial hitbox, and server-authoritative damage validation. The gate ended health `0`, `Collapsed`, sequence `2`, and Brontide traversed the central opening to approximately `z=-58.8`.
- The final triangle/draw query returned zero passes and is recorded as unavailable, not as a zero-cost result. No gameplay warnings or runtime errors appeared.

### Decision

Retain the park/plaza, market positions, north loop, and gate cordons. The layout passes automated route, objective-integrity, physics, camera-clearance, and instance-budget gates. Do not add the dense avenue yet until an uncoached player tests branch recognition, route return, perceived scale, and whether the plaza is an enjoyable combat space. Representative-device frame time and memory also remain open.

## 2026-08-01 — Production artifact publishing regression

- Build commit: `9ccbd01`
- Reported environment: physical iPad, one production client; one observed player report.
- Reproduction environment: isolated Rojo-built `.rbxlx` in Roblox Studio, macOS, one local client and server.
- Systems: production publishing boundary, server/client bootstrap, generated world, Brontide character, and HUD.

### Incident

Studio reported production version 6 successfully published from the live Rojo-synced editing session. A fresh iPad session instead showed the template baseplate and default avatar with no city, Brontide shell, round HUD, or gameplay controls. Those simultaneous absences identify a missing production bootstrap rather than an individual world-builder or UI failure.

### Corrective verification

- `rojo build default.project.json` produced an isolated place artifact containing the server and client script trees.
- Playing that artifact printed the world, server, and client startup markers with no gameplay error.
- The server generated `KaijuFeelLab` with exactly `323` descendants and replaced the test player with a Brontide character model containing `371` descendants.
- The exact artifact was published to existing place `137103245194702` in universe `10609698937`; Studio entered `PublishSuccessful` and logged the destination IDs.

### Decision

Production releases now use the clean, exact-commit artifact workflow in `docs/RELEASE.md`, not direct publishing from a live-synced session. The corrective upload is complete, but the physical-iPad production smoke test remains pending until the reporter leaves the old server and joins a fresh one.

### Spawn-lifecycle follow-up

- Implementation commit: `61eaea0`
- Environment: isolated Rojo-built `.rbxlx`, Studio iPad A16 landscape simulation, one local client and server; **zero human testers**.
- Trigger: the next physical-iPad production report showed the player falling through the sky. The built artifact intentionally contains no authored Workspace spawn before the server generates the city, leaving automatic character loading vulnerable to join/bootstrap timing.
- `Players.CharacterAutoLoads` was disabled in both the built DataModel and the first server bootstrap statements. `KaijuService` now loads a character only after `PrototypeWorldService` creates `KaijuSpawn`, computes clearance from the scaled Brontide bounds, places the root over that spawn, and clears linear and angular velocity.
- The initial character settled at approximately `(0, 12.22, 69)` with near-zero velocity and `FloorMaterial = Asphalt`. An iPad-simulator capture showed Brontide, the city, HUD, and touch controls together.
- Two server-side deaths produced distinct replacement character instances after the configured respawn delay. The final replacement settled at approximately `(0, 12.22, 69)` with zero velocity and `FloorMaterial = Asphalt`.
- The world, server, and client bootstrap markers appeared without a gameplay error.

The artifact-level initial-spawn and respawn regressions pass. A fresh physical-iPad production server remains the required final smoke test after publishing this commit.

## 2026-08-01 — Live bootstrap failure and Studio-only boundary fix

- Implementation commit: `cdf9695`
- Reported environment: physical phone in landscape, one production client; one guided human report.
- Reproduction evidence: Creator Hub Error Report for production place `137103245194702`, published versions V6 and V8.
- Corrective environment: clean Rojo-built `.rbxlx`, Roblox Studio iPad A16 landscape emulation, one local client and server; **zero human testers**.

### Incident evidence

- The phone showed Roblox CoreGui and sky, but no character, city, gameplay HUD, or action controls.
- Creator Hub recorded four server and two client occurrences of `'StudioTestService' is not a valid Service name` on V6, followed by server and client module-load failures. V8 recorded the resulting server module-load failure at 1:46 PM.
- Both production entrypoints loaded the Studio-only multiplayer regression at module scope. The server failed before runtime world and character startup; the client failed before HUD and controller startup.

### Corrective verification

- Server and client entrypoints now require the regression only within `RunService:IsStudio()`. The test modules also guard their own service acquisition.
- Repository checks now reject module-scope test imports from either production entrypoint and unguarded `StudioTestService` acquisition.
- `./scripts/check.sh` passed with zero Selene or StyLua errors and produced the place artifact.
- A clean iPad-emulated Play session showed Brontide grounded in the generated city with the objective HUD and touch controls visible together.
- The Studio log contained both `[Kaiju Citybreakers] Kaiju Feel Lab server started` and `[Kaiju Citybreakers] Kaiju Feel Lab client started`; no gameplay bootstrap error appeared.

### Decision

Retain automated `StudioTestService` coverage, but keep it outside the live dependency graph. Add Creator Hub Error Report inspection to every production smoke test. The fix passes isolated artifact testing; a fresh physical-device session remains the final gate after publishing the exact commit-labelled artifact.

### Production publication

- Published source commit: `7c6a100dc2a1667f7662eecf113dec50518bc346`
- Artifact: `KaijuCitybreakers-7c6a100dc2a1.rbxlx`
- SHA-256: `90ac6c5d6cbeb4e9f90f3de2190e8ffde2f0e20ae6d2421f41b5e3307c0e4570`
- Studio returned `PublishSuccessful` for existing place `137103245194702` in universe `10609698937` at 2:03 PM.
- Creator Hub showed one active public V9 server, started at 2:03 PM with one connected player and 60 FPS.
- The Error Report total remained at 12 historical V6/V8 events and contained no V9 bootstrap error immediately after the fresh server started. Analytics may be delayed, so this does not replace the pending physical-device visual smoke test.

## 2026-08-01 — Expanded smashable city, Charge impact, Beam, and iPhone layout

- Implementation: local working tree; deliberately uncommitted, unpushed, and unpublished at stakeholder request.
- Environment: clean Rojo-built `.rbxlx`, Roblox Studio iPhone 16 landscape emulation at `852 × 393`, one local client and server; **zero human testers**.
- Systems: runtime city builder, destructible contract, authoritative CombatService, three touch actions plus native Jump, client-local feedback, and HUD prompts.

### Results

- The city foundation grew from `350 × 260` to `500 × 380` studs, more than doubling its blockout area. The runtime world contained `723` descendants, `565` parts, `72` direct children, zero unanchored world parts, and the existing ten lights.
- All `17` tagged structures had unique IDs and complete Visuals, Collision, and DamageHitbox packages; the audit found zero invalid structures. This includes the gate, the three earlier archetypes, all five former static shells, and eight new east/south district buildings.
- The generated iPhone controls measured Beam `(386.1, 228, 72 × 72)`, Charge `(470.1, 228, 72 × 72)`, Smash `(554.1, 228, 72 × 72)`, and Jump `(638, 222, 70 × 70)`. The rectangle check reported zero overlaps and a 12-pixel Smash-to-Jump gap.
- A normal Beam request passed the server cooldown, character, round, collision-filter, and raycast path, returned one confirmed hit, and reduced NorthSignalTower health from `4` to `2` with state `Damaged`.
- A normal Charge request returned acceptance followed by a separate confirmed `chargeImpact`, reducing GateTowerEast health from `3` to `1` with state `Damaged`.
- The fresh artifact printed world, server, and client startup markers. No project script error or stack trace appeared; unrelated Studio asset/chat service warnings were excluded from gameplay evidence.

### Decision

Retain the staged city expansion, three-action layout, Charge impact, and Beam for a physical-device playtest. The structural, input-spacing, and authoritative-damage regressions pass in Studio. This does not prove physical-phone comfort, representative-device frame time/memory, Beam balance, or that the larger layout is fun and understandable; those remain human/hardware gates before publication.

### Production publication

- Published source commit: `01b48abbe3ea42f72732f4d874122e866626baaf`
- Artifact: `KaijuCitybreakers-01b48abbe3ea.rbxlx`
- SHA-256: `a9973d8b53571d807a1b1f769829441bf15a46bb8fa0a4bd026002b5023d75ad`
- The exact commit-labelled artifact was opened without Rojo and smoke-tested in Studio's iPhone 16 landscape profile. Brontide, the expanded city, objective HUD, Beam, Charge, Smash, and native Jump rendered together with no action-button overlap.
- The runtime audit found `17` unique tagged destructibles and `0` invalid contracts. Server and client startup markers appeared without a project script error.
- Studio entered `PublishSuccessful` and logged `Published "Kaiju Citybreakers" to Roblox.` for existing place `137103245194702` in universe `10609698937` at 3:03 PM.
- A fresh production-client visual smoke test remains pending because this Mac has Roblox Studio but no Roblox player, and the available browser session is not signed in. Creator Hub Error Report review is also pending authenticated access. Neither pending gate is represented as passed.

## 2026-08-01 — Mega-district structural audit and Beam redesign trigger

- Implementation: local working tree on `agent/beam-and-mega-districts`; not yet published.
- Environment: clean Rojo-built `.rbxlx`, Roblox Studio iPhone 16 landscape emulation at `852 × 393`, one local client and server; **zero human testers in Studio**.
- Human evidence: a physical-device player reported that the published Beam appeared to do nothing and requested cursor-following mouth fire with a lagging head turn.

### Results

- The runtime generated `33` unique valid destructibles across Central City, Titan Park, Arc Power Plant, Mount Brontide, and Azure Lake.
- The generated world contained `1,271` descendants and `962` `BasePart` instances, with `0` invalid destruction contracts, `0` unanchored world parts, and the existing `10` lights.
- The temporary gameplay title, instructions, and timer were absent in the updated phone build. The test then identified and removed a separate gate instruction billboard before release.
- Phone controls remained visible inside the landscape safe area. Short-range zone labels replaced the first oversized labels that obscured the spawn view.
- Static checks passed with zero Selene errors, warnings, or parse errors and produced the place artifact.
- A normal aimed Beam hit the low Titan Park pavilion once and changed health `2 → 0`, `Intact → Collapsed`.
- A normal aimed Beam hit the tall CentralNorthWestTower once and changed health `5 → 3`, `Intact → Damaged`.
- The same request geometry left the deliberately off-axis CentralNorthEastTower at health `5`, `Intact`, with zero confirmed hits.
- Tapping the actual generated iPhone `BEAM` action collapsed the Titan Park conservatory, proving the touch action rather than only a direct remote request.
- Player-scale captures showed the intended open park, cyan-channel power plant, angular mountain ridge, broad lake and marina, and dense central skyline as distinct silhouettes.
- In the final rebuilt artifact, a touch camera drag produced `-76.00°` raw camera-relative yaw; the dedicated `HeadAimMotor` retained `-38.05°` through its `C0` offset after the animation pass, matching the authored head-turn limit.
- The final audit remained at `962` generated-world parts, `33` valid destructibles, `0` invalid contracts, `0` unanchored world parts, and `10` lights. The head pivot is a single character part outside the generated-world count.

### Pending human/device gates

- Complete a physical-phone performance, comfort, and comprehension test across all five districts.
- Judge the `0.18` second Beam tracking response and `38°` head limit during natural play; Studio proves routing and bounds, not subjective feel.

### Decision

Retain the map scale, structure count, lean visual variants, server Beam correction, and dedicated head pivot. The exact-build engineering gate passes. Publish for the requested physical-device iteration while keeping performance, comfort, comprehension, and subjective Beam feel explicitly unverified.

### Production publication

- Published source commit: `252faec2405f399184bc6afb6819e46fa3cc6c12`
- Artifact: `KaijuCitybreakers-252faec2405f.rbxlx`
- SHA-256: `30860464a2154f9a159d4a265db65a6eb15c063427c39d5d44b21cb33afacd06`
- The exact commit-labelled artifact was opened without Rojo and smoke-tested in Studio's iPhone 16 landscape profile. Brontide spawned at y=`12.22`, settled on Asphalt with approximately zero vertical velocity, and rendered with the expanded city and three safe-area action controls but no temporary title, instructions, or timer.
- Tapping the exact artifact's `BEAM` control returned `accepted=true`, `hits=1`, and collapsed a registered structure. The generated `CHARGE` and `SMASH` controls separately returned accepted `charge` and `basic` results through the normal client/server path.
- World, server, and client startup markers appeared without a project script error. Studio displayed `Successfully published!` and logged `Published "Kaiju Citybreakers" to Roblox.` for existing place `137103245194702` in universe `10609698937` at 4:41 PM BST.
- A fresh physical-phone production join and Creator Hub Error Report review remain pending. This Mac has Roblox Studio but no Roblox player, so neither production-side gate is represented as passed.

## 2026-08-01 — Genuine mixed-scale player foundation

- Implementation commit: `641e84d6ac27409ded201362759df8dbddb0423e`
- Environment: the existing Roblox Studio editor, one iPhone 16 landscape simulation run, then a native `StudioTestService` server with one initial and one late client; **zero human testers**.
- Systems: server-owned roles, actual character scale, role-specific spawns/metrics/cameras/actions, collision groups, human-scale doorway reference, human combat rejection, late-join destruction reconstruction, and disconnect promotion.

### One-client integration

- The first player received the replicated `Kaiju` role and spawned as the real scaled Brontide in the generated city.
- Measured character bounds were approximately `39.12 × 61.93 × 70.06` studs. The root spawned at approximately y=`30.36` in collision group `KaijuCharacters`.
- The kaiju camera range was `58–105` studs. Brontide and the surrounding city rendered together in the iPhone 16 simulator, and no project runtime error appeared.

### Native two-client regression

- The original player was `Kaiju`; the late player was `Human`. Measured standing heights were `61.37` and `5.50` studs, an actual `11.17:1` model-bounds ratio rather than a camera-only illusion.
- The human client retained `CameraType.Custom` with a `6–18` stud zoom range and had no Smash touch action.
- A direct human basic-attack request left the intact target's health unchanged, exercising the server's role rejection rather than relying on the hidden client button.
- The initial kaiju collapsed `north_warehouse` through normal cooldown and spatial validation. The existing client observed `10` live fragments; the late human reconstructed `Collapsed` state and observed `0` historical fragments.
- The kaiju client then left through the native Studio test lifecycle. The remaining human was promoted and reloaded as `Kaiju`, measuring `61.71` studs tall. The regression returned `passed = true` with one player remaining.

### Decision

Retain scale `10` as the feasibility baseline: it produced a measured ratio above the provisional `10:1` gate while preserving the existing server-authoritative destruction path. This is not evidence that either role is fun, that touch controls are comfortable on hardware, or that two differently scaled moving characters meet the phone performance budget. Do not rebuild the city around this scale until a fresh physical-phone check and an uncoached two-person test validate scale readability, contact stability, navigation, and one useful human contribution.

## 2026-08-01 — Asymmetric mixed-scale combat regression

- Implementation commit: `7073cbc10f137afd7ec0c6f238f6ba95f388595c`
- Environment: existing Roblox Studio editor with native `StudioTestService`, one server, one initial client and one late client; **zero human testers**.
- Systems: human blaster, role-specific combat actions, Humanoid health/death, disabled passive regeneration, role-preserving respawn, kaiju-to-human damage, smooth contact hull, capped contact knockback, late-join destruction reconstruction and disconnect promotion.

### Exact-commit results

- The measured Brontide/human standing heights were `61.37` and `5.51` studs, an actual `11.15:1` ratio.
- The human client had `FIRE`, the centre aim reticle and native `6–18` camera, but no Smash action. The kaiju client had no human Fire action or reticle.
- A normal human request originated at the server-known character, raycast Brontide and reduced kaiju health `1000 → 960`. Continued cooldown-respecting fire defeated Brontide; the same player respawned at `1000` health with the `Kaiju` role and rebuilt contact hull.
- The full character groups remained non-colliding while the smooth contact hull was physically collidable with humans. The authoritative proximity check damaged the human, and the sampled post-contact velocity remained below the configured `28` stud/second cap.
- A human request for the kaiju-only basic attack left the structure unchanged. A normal kaiju Smash defeated the human; the same player respawned at `100` health with the `Human` role.
- The initial client retained `10` live collapse fragments while the late client reconstructed the collapsed warehouse with `0` historical fragments.
- After the original kaiju client left, the remaining human was promoted and rebuilt as a `61.59`-stud kaiju. The structured result returned `passed = true` with one player remaining.

### Harness discovery

One exact-commit attempt stalled inside Studio before adding its late client and returned `null` only after the editor's native **End Session** command. No project-script error appeared, and the temporary test processes were closed. A clean retry from the same single editor completed with the pass above. Treat a `null` native result as no evidence and always confirm that only the editor process remains after an interrupted run.

### Decision

Retain the asymmetric combat foundation for a physical two-device test. The engineering path proves authoritative damage, death, respawn, actions and configured contact filtering; it does not prove that `40` blaster damage, `25` contact damage, instant Smash/Charge/Beam human damage, the collision feel or either role's balance is enjoyable. Do not expand the weapon roster or rebuild the city around combat until two people test natural aiming, collision stability, deaths, rematches and role preference on representative hardware.

### Production publication

- Published source commit: `fe005119e0e803d56f0a4adba7638ad8513a9565`
- Artifact: `build/KaijuCitybreakers.rbxlx`
- SHA-256: `8950083b7bfc7f4aab1392dd6aa541c50198f0b830dc6bb90d25b7ed9252fea5`
- The exact generated artifact was opened in the sole Studio editor and used to overwrite the existing `Kaiju Citybreakers` place. Studio displayed `Successfully published!` and logged `Published "Kaiju Citybreakers" to Roblox.` at 18:06 BST.
- No additional local play session was run after publication because the Mac may be locked. A fresh owner-device join and a physical two-device combat test remain the release validation gates.

## 2026-08-01 — Localized rupture and late-join reconstruction

- Implementation commit: `9e6cf7ebba40fa03d303c7f49c05febd92dd24b4` (localized-damage implementation `defbcb4`).
- Environment: the sole existing Roblox Studio editor, native `StudioTestService`, one server, one initial client and one late client; **zero human testers**.
- Systems: server-owned surface zones, attack-specific rupture marks, bounded client-local impact fragments, durable late-join reconstruction, non-emissive damaged variants, and all existing asymmetric combat/lifecycle gates.

### Exact-commit results

- A normal client Smash damaged `arc_cooling_tower_west` to health `4`, advanced its impact sequence to `1`, and persisted exactly one `Smash` surface zone.
- The original client rendered exactly one dark rupture with four torn-rim pieces (`5` visible localized parts total). The damaged cooling-tower variant contained `0` visible Neon parts.
- The late human client reconstructed the same single rupture from replicated attributes and observed `0` historical impact fragments.
- The warehouse collapse, role-specific controls, `11.16:1` kaiju/human height ratio, human fire, kaiju and human death/respawn, contact-damage velocity cap, and disconnect promotion gates all passed.
- The first run reached and passed both localized-damage observations, then exposed a physics-dependent legacy test placement before the kaiju-to-human Smash. Anchoring both test characters and placing the human at the configured server hitbox centre removed that nondeterminism; the clean rerun returned `passed = true`.

### Decision

Retain the localized rupture system and its two-mark-per-structure budget. This engineering gate proves authoritative placement, bounded rendering, non-emissive state art and late-join durability; it does not yet prove the rupture silhouette or debris spectacle is convincing on a physical phone. Publish for the requested owner-device visual test and keep that human/device judgement explicitly pending.

### Production publication

- Published source commit: `9e6cf7ebba40fa03d303c7f49c05febd92dd24b4`.
- Generated artifact: `build/KaijuCitybreakers.rbxlx`.
- SHA-256: `958a1f64777fb79b82c5956864c562b8f389b3c3681866680d574c220ace2620`.
- The synchronized sole Studio editor published the exact project source to existing place `137103245194702` in universe `10609698937` at 19:45 BST. Studio logged `Published new changes in "Kaiju Citybreakers" to Roblox.` and identified the release as `v13`.
- A fresh physical-phone visual test remains pending; this release is intended for that owner-device check and the subjective rupture quality is not represented as passed.

## 2026-08-01 — Smash animation, rupture scale, and functional power-plant pass

- Implementation commit: `ae7a061d532a2d71ffef0b143595b0850836efdd`.
- Environment: the sole existing Roblox Studio editor with native `StudioTestService`, one server, one initial client and one late client; **zero human testers**.
- Systems: procedural Smash pose, current and legacy avatar-joint compatibility, larger layered surface rupture, Arc Power Plant functional dressing, asymmetric combat/lifecycle coverage, and late-join destruction reconstruction.

### Exact-commit results

- A normal client Smash reached the authoritative server path, damaged `arc_cooling_tower_west`, and rendered one eight-part non-emissive rupture. Its measured client bounding span was `36.11` studs, above the provisional `22`-stud phone-readability gate.
- The client played the Smash windup/strike/recovery sequence and returned `ClientSmashAnimationPhase` to `Idle`. The initial Motor6D-only attempt exposed current `AnimationConstraint` avatar joints; the retained implementation supports both joint types and filters out Brontide shell parts that share shoulder names.
- Arc Power Plant contained `33` dressing parts and the required cooling-water header, steam-service header, transformer/switchgear yard, high-voltage busbar, and transmission gantry. No decorative `EnergyChannel` floor strips remained.
- Human fire, kaiju and human death/respawn, controlled contact damage, role-specific controls, an actual `11.16:1` character height ratio, warehouse collapse, late-join reconstruction, and disconnect promotion all passed in the same structured run.
- The final structured result returned `passed = true`, `localizedExistingHoles = 1`, `localizedLateHoles = 1`, `localizedDamagedNeon = 0`, and `smashAnimationPhase = "Idle"`.

### Decision

Retain the joint-compatible Smash pose, eight-part rupture, and functional plant silhouette for the next physical-phone judgement. The engineering gate proves bounded construction, recovery, replication, and regression compatibility; it does not prove the animation timing feels powerful or that an unprompted player identifies the district as a power station. Those remain human/device gates.

### Production publication

- Published source commit: `64e77e4241c5ccf81e4576f821ea08403dae6c9b` (gameplay implementation `ae7a061d532a2d71ffef0b143595b0850836efdd`).
- Generated artifact: `build/KaijuCitybreakers.rbxlx`.
- SHA-256: `70c945d00038e46e379cf25830131dc6ed442e74391088b48038930076306333`.
- The sole Studio editor discarded its synchronized in-memory place, reopened the committed build from disk, and overwrote the existing `Kaiju Citybreakers` place at 20:39 BST. Studio displayed `Successfully published!` and logged `Published "Kaiju Citybreakers" to Roblox.`
- A fresh physical-phone check of Smash feel, rupture readability, and unprompted power-station recognition remains pending.

## 2026-08-01 — Visible Smash and native-terrain city pass

- Implementation commit: `06fd0629ba0b369fafc09c249f40a2fcff982bb8`.
- Environment: the sole existing Roblox Studio editor in iPhone 16 simulation, plus native `StudioTestService` with one server, one initial client and one late client; **zero human testers**.
- Systems: dedicated Brontide visual-shell pivots, measured Smash displacement, native smooth terrain, true terrain water, park/mountain relief, separated urban pads, stepped skyline buildings, four additional destructible infill buildings, and the complete asymmetric-combat/lifecycle regression.

### Results

- The first run correctly failed because the lake fill competed with the grass base. Carving the lake voxel volume before filling Water made the Azure Lake ray report `Enum.Material.Water`.
- The next run correctly rejected the previous post-animation body-joint pose: internal phases completed, but visible shell displacement was only `0.85` studs. Dedicated shell motors increased the exact final measurement to `14.01` studs and restored every pivot to `Idle`, above the provisional six-stud gate.
- Terrain-only rays measured Mount Brontide's Rock surface at `161.98` studs and the Titan Park Grass mound at `12.86` studs. The generated terrain occupied `1,142,194` cells through a bounded operation list and added no Part instances.
- The expanded blockout registered `37` destructible structures and `1,064` world Parts, below its provisional `1,250`-Part ceiling. Arc Power Plant retained its `33`-Part dressing budget.
- The same final structured run passed warehouse collapse, localized eight-part rupture, late-join reconstruction, human fire, kaiju and human death/respawn, capped contact damage, role-specific controls, an `11.15:1` character-height ratio, and disconnect promotion.
- One intervening exact-source run reported `late client did not join` before reaching its two-client assertions. Clearing the native Studio session and retrying the unchanged source produced the complete pass above; the failed harness launch is recorded as no gameplay evidence.

### Decision

Retain the dedicated shell pivots, terrain profile, skyline hierarchy and four infill buildings for publication. The engineering gate now measures what is displayed rather than merely counting animation phases. Simulator inspection shows stronger height contrast, native ground and perimeter relief, but neither synthetic tests nor the editor simulator prove that the city looks convincing, Smash feels powerful, district routes remain clear, or the published phone stays above the provisional frame-rate floor. Those remain owner-device and uncoached-child tests.

### Production publication

- Published source commit: `06fd0629ba0b369fafc09c249f40a2fcff982bb8`.
- Generated artifact: `build/KaijuCitybreakers.rbxlx`.
- SHA-256: `c70a7969e3514c1756ba542b4f5d8a1da5119df6bc5d8e9844ba7e40b883d64e`.
- The exact artifact was opened in the sole existing Studio editor and used to overwrite the existing `Kaiju Citybreakers` place. Studio displayed `Successfully published!` and logged `Published new changes in "Kaiju Citybreakers" to Roblox.` at 21:26 BST.
- A fresh owner-phone check of the terrain, skyline, Smash motion, lake, traversal and frame rate remains the release-validation gate; automated Studio evidence does not replace that physical-device judgement.

## 2026-08-02 — Articulated-turret and richer-enemy boot smoke

- Implementation commit: `1c29eaae080b74d2bd87cae9c702ca2db0affee1`.
- Environment: the sole Roblox Studio editor, one local server and one client; **zero human testers**.
- Scope: exact-commit Rojo artifact startup, authored-world preservation, four articulated turret registrations, original articulated rogue-kaiju spawn, server/client initialization, and active-round transition.

### Exact-commit results

- The authored city and terrain remained present; runtime bootstrap logged `Preserved hand-authored Brontide world`.
- `EnemyService` spawned one articulated rogue kaiju at initial startup and again at countdown reset.
- `TurretService` registered all four capturable turrets with the anchored-root assembly validation enabled.
- Server and client initialized, the round reached `Active`, and Studio Output contained no project-script error during the smoke window.
- A separate synthetic motor probe on the same captured authored world measured visible-shell displacement on all four models (`2.319`, `3.693`, `0.984`, and `3.613` studs). That probe establishes moving geometry, not correct art direction, aim alignment, feel, multiplayer behaviour, or mobile performance.

### Decision

The build is safe to publish for owner-device testing. Retain the four rig contracts and richer single-enemy state machine, but do not multiply either system yet. A human must confirm that each complete turret visibly turns and elevates toward its target, its projectile starts at the barrel, and `Riftback` visibly patrols, investigates, telegraphs swipe versus lunge, staggers, and enrages without getting stuck or rapidly switching targets.

### Production publication

- Published source commit: `d9ecd457dc0007c539fe23e0b6fb4301645b1eab` (implementation commit `1c29eaae080b74d2bd87cae9c702ca2db0affee1`).
- Exact artifact: `build/KaijuCitybreakers-d9ecd457dc00.rbxlx`.
- SHA-256: `00167ce99e9ff26ac92324b29245a4c5842894da591c39fdf91ad2c2619cc76d`.
- The commit-labelled artifact was opened in the sole Studio process, passed a fresh one-server/one-client boot smoke, and overwrote the existing `Kaiju Citybreakers` place. Studio displayed `Successfully published!` and logged `Published "Kaiju Citybreakers" to Roblox.` at 11:44 BST.
- Roblox granted the destination experience access to the nine referenced asset IDs reported by Studio (`5590111085`, `5590111156`, `5590111209`, `5590112509`, `5590111661`, `5590112408`, `5590111714`, `5590112161`, and `5590112319`) before the upload completed.
- A fresh owner-phone session remains required for visual aim alignment, enemy-state readability, live-server bootstrap, and representative-device performance; no human or production-client result is inferred from the Studio pass.

## 2026-08-02 — Temporary factory objective boot smoke

- Implementation commit: `596ed87` (factory foundation `41498f7`).
- Environment: one clean Roblox Studio process, one local server and one client; **zero human testers**.
- Scope: exact Rojo artifact startup, source-captured Edit-visible factory contract, route markers, bounded mixed wave, vehicle attributes, projectile presence, and project-script error inspection.

### Results

- The rebuilt place contained one tagged `TEMP_ArcFactoryObjective`, the production `FactoryService`, five ground-route nodes, and five air-route nodes.
- The authored objective linked Arc Power Plant's destructible `arc_turbine_hall`, retained movable Edit-mode markers, and hid spawn/route authoring markers when runtime registration began.
- The round reached `Active`; the factory's replicated `SpawnSequence` reached `3` and `RuntimeReinforcements` contained `Tank_1`, `Tank_2`, and `Helicopter_3`.
- Both tanks replicated `VehicleArchetype = Tank`, health `180`, and state `Engaging`. The helicopter replicated `VehicleArchetype = Helicopter`, health `120`, and state `Engaging`.
- A separate `HelicopterBullet` travelling projectile was present during inspection, establishing a distinct projectile instance from the combat vehicle. This does not yet prove visual clarity, collision fairness, or damage balance.
- Studio Output contained no factory or project-script error during the smoke window. The test was stopped normally, and only one Studio process remained.

### Decision

Retain the temporary Arc factory as the first integration fixture. It proves registration, caps, spawning, replicated combat state, and basic projectile activity—not route quality, capture/destruction shutdown, linked-turret transfer, vehicle model quality, mobile performance, or fun. The map owner may move the complete objective and its markers while expanding the generated terrain; the next evidence gate is an owner playtest followed by the two-client capture/destruction regression.

### Production publication

- Published source commit: `941ccb6c65aa8efa737f1fdf34448c92f1d68cc1` (factory implementation `596ed87`, factory foundation `41498f7`).
- Exact artifact: `build/KaijuCitybreakers-941ccb6c65aa.rbxlx`.
- SHA-256: `84a99fa5ee3fe3e1f8e8b1a188f69f83c09a8ba55678e96cc9f0fb0f295be079`.
- The commit-labelled artifact passed a fresh one-server/one-client smoke in the sole Studio process. Its factory reached `SpawnSequence = 3` with two tanks and one helicopter, and Studio Output contained no project-script errors.
- The owner confirmed publication to Roblox at 12:54 BST. One Studio process remained open; no second editor was launched.
- A fresh owner-device session remains required for factory visibility, spawn pacing, vehicle movement, projectile readability, combat balance, and representative-device performance; no production playtest result is inferred from publication.

## 2026-08-02 — Asymmetric factory capture and shared-aim smoke

- Implementation commit: `26a0a7898718519c07ec52c837d76282c773fe2e`.
- Environment: one clean Roblox Studio process, one local server and one client; **zero human testers**.
- Scope: neutral startup, bounded wave, synthetic human-only capture, active-vehicle allegiance transfer, shared reticle presence, human desktop camera mode, and client-streaming objective feedback registration.

### Results

- The exact Rojo artifact reached `Active` with no project-script error. The authored factory reported `Neutral / Operational`, `SpawnSequence = 3`, and three live vehicles plus one transient projectile in `RuntimeReinforcements`.
- The kaiju client visibly rendered the shared reticle. After a server-side test changed the sole test player's role to `Human` and held its root five studs from `CaptureZone`, the eight-second authoritative capture completed as `Human / Captured`; all three active vehicles reported `OwnerTeam = Human`.
- The human client reported `Enum.CameraType.Scriptable` and a live `AimReticle`, establishing role rebinding and the shared desktop camera/reticle path. This synthetic role swap retained the kaiju body and therefore does not prove natural human-avatar aiming, animation, or comfort.
- The first objective-feedback query correctly exposed a streaming-order defect: the factory tag could replicate before `CaptureZone`, leaving no billboard or ring. The committed controller now waits for the streamed zone, closes the lookup/connection race, and re-registers after zone stream-out. The rebuilt corrected artifact passes repository, StyLua, Selene, parse, and Rojo checks, but the Mac locked before a second Studio visual run; the corrected billboard/ring is therefore **not yet runtime-verified**.
- One initial synthetic capture attempt returned the player to its spawn because the client still owned and simulated the test character root. Anchoring the root for the server-only objective probe isolated capture logic and produced the successful result; this is harness behavior, not evidence about ordinary walking capture.

### Decision

Retain the neutral factory, human-only capture, three-of-three allegiance transfer, human custom camera, and shared reticle for owner-device testing. The exact merged artifact passed a fresh one-server/one-client boot smoke before publication, but that smoke did not close the remaining human gates: observe the streaming-safe factory ring/billboard, complete capture with a natural human avatar, confirm kaiju presence does not advance capture, and confirm human/kaiju shots land at the visible reticle on representative controls. Physical-device feel and performance remain owner tests.

### Production publication

- Published source commit: `368653074de279aaa618e9f39f6503ece7bf6a79` (implementation commit `26a0a7898718519c07ec52c837d76282c773fe2e`).
- Exact artifact: `build/KaijuCitybreakers-368653074de2.rbxlx`.
- SHA-256: `9afa14a55c75b43726457fe8e9d6db03cac95c741b3c3b69eaaae709f96a5dc9`.
- The commit-labelled artifact was opened in the sole Studio process and passed a fresh one-server/one-client boot smoke. Studio logged preservation of the hand-authored world, one articulated rogue-kaiju spawn, four capturable-turret registrations, server/client startup, and transition to `Active` with no project-script error.
- The destination experience was granted access to the nine asset IDs requested by Studio (`5590111085`, `5590111156`, `5590111209`, `5590112509`, `5590111661`, `5590112408`, `5590111714`, `5590112161`, and `5590112319`) with the owner's explicit confirmation.
- The exact artifact overwrote the existing `Kaiju Citybreakers` place at 14:01 BST. Studio displayed `Successfully published!`; one Studio process remained open and no second editor was launched.
- A fresh owner-device session remains required for the factory capture split, transferred-unit allegiance, objective feedback, human crosshair aiming, kaiju beam aiming, touch/gamepad behavior, and representative-device performance.

## 2026-08-02 — Neutral-factory, combat-targeting, and vehicle-AI release smoke

- Published source commit: `9a10630e73b545444bb06b56b8e9558f2b5f30e1`.
- Exact artifact: `build/KaijuCitybreakers-9a10630e73b5.rbxlx`.
- SHA-256: `07251361edb268a2e3945267948acc8430d3f4f9cded66c2c08cd8cf5dca4275`.
- Environment: the sole Roblox Studio editor, one local server and one client; **zero human testers**.

### Results

- The exact commit-labelled artifact preserved the hand-authored world, spawned one articulated rogue kaiju, registered all four turrets, started server and client, and reached `Active` without a project-script error.
- The factory remained `Neutral / Operational` with `SpawnSequence = 0` and zero children in `RuntimeReinforcements`, confirming that neutral factories are dormant until a human capture.
- The client loaded a four-second beam and placed the desktop reticle at approximately `(0.5550, 0.4995)` of the viewport, just right of centre with the top inset accounted for.
- Earlier same-source system probes completed human-only factory capture and vehicle spawning, human-only turret capture, kaiju turret destruction, a complete server-owned beam session that destroyed its target, and tank target acquisition/damage with a replicated aim point. The rejected harness attempts and their operator causes remain documented in the preceding implementation record; no rejected attempt is counted as gameplay evidence.

### Production publication

- The exact artifact overwrote the existing `Kaiju Citybreakers` place (`137103245194702`) at 15:17 BST. Studio displayed `Successfully published!`.
- Studio granted the destination experience access to the nine requested asset IDs (`5590111085`, `5590111156`, `5590111209`, `5590112509`, `5590111661`, `5590112408`, `5590111714`, `5590112161`, and `5590112319`) before completing the upload.
- The experience remains private. An unauthenticated production-page check therefore returned `Content not accessible`, and the Mac locked before an authenticated Roblox-client smoke could begin. A fresh owner-device session remains required for live-server bootstrap, aim feel, capture interaction, vehicle behavior, beam impact, and representative-device performance.

## 2026-12-23 — M0 tank possession & particle-beam initial Studio probe

- Branch: `feat/m0-tank-and-beam` (restored code from preservation snapshot `cbbc444`).
- Environment: Roblox Studio `0.751.0.7511598`, single-server/single-client Play on local `build/KaijuCitybreakers.rbxlx`; **zero human testers**.

### Results (pre-fix probe)

- Booted cleanly to `Active` with `0` project-script errors (`1` articulated rogue kaiju, `4` capturable turrets, `1` dormant factory `Neutral/Operational/seq=0`, `VehicleControl` remote present, Brontide bounds `44.8 × 66.6 × 75.0`).
- Particle-stream Beam fired cleanly via `R`, collapsed `7` destructible structures across its sweep (`north_tower`, `feel_lab_wall`, `market_east`, `gate_tower_east`, `canal_east_block`, `south_tower`, `harbour_substation`), and kept `0` leftover beam Parts in `Workspace` (`1` `BrontideBeamOrigin`, `1` `BrontideBeamImpact`, `3` `Beam` instances, `4` `ParticleEmitter` instances, all cleanly faded/disabled after completion).
- Factory captured under `Human` role (`Neutral -> Human/Captured`, `SpawnSequence = 1`) and spawned `Tank_1` (`OwnerTeam = Human`, `VehicleState = Advancing`, anchored `DriverSeat`, enabled `DrivePrompt`).
- **Defects caught and fixed in `feat/m0-tank-and-beam`:**
  1. `VehicleSeat.Disabled` defaulted to `false`, allowing direct seating to bypass `DrivePrompt` and leave `DriverUserId = 0` / `VehicleState = Advancing`. Fixed in `FactoryService.luau` (`Disabled = true` whenever unoccupied; unauthorized occupants unseated cleanly).
  2. `_releaseDriver(..., true)` placed exiting drivers at a fixed side offset without checking walls. Fixed with multi-direction raycast clearance (`Right`, `-Right`, `-Look`, fallback roof).
  3. `DrivePrompt` `HoldDuration = 0.2` and `MaxActivationDistance = 16` made boarding a moving AI tank difficult. Tuned to `HoldDuration = 0` and `TankDriverEntryDistance = 20`.
  4. `CombatController:_finishBeamVisual()` did not cancel active fade tweens when a new Beam started. Fixed by tracking and cancelling `self._beamFadeTweens`.

### Still pending

- Reload freshly rebuilt `build/KaijuCitybreakers.rbxlx` to confirm the four M0 fixes live, measure tank movement latency, run the native two-client regression, and complete the uncoached `1v1` `H9` physical-device playtest before starting `M2` progression.

## 2026-12-23 — M1 core loop, Command Overlook, Shuffle Bag, solo AI city, and M0 verification

- Branch: `feat/m1-core-loop-and-lobby` (`87c3dc5` + post-run polish commit).
- Environment: Roblox Studio `0.751.0.7511598`, single-server/single-client Play on rebuilt `build/KaijuCitybreakers.rbxlx`; **zero human testers**.

### Results

- Booted cleanly with `0` project-script errors. `CommandOverlook` deck (`20` parts) and `CityCoreBeacons` (`1` skybeam over `arc_turbine_hall`) created cleanly at runtime with zero `src/world/` edits.
- **Dice-Roll Reveal (`Countdown`):** Top bar (`DICE ROLL | 0:01 | CORE: 3/3`), Settings gear, and reveal card (`KAIJU: the owner / YOU ARE THE KAIJU! / Destroy the City Core`) rendered crisply inside safe areas.
- **Settings Drawer (`M` key):** Toggled cleanly with `Reduced Effects`, `Kaiju Opt-Out`, `SFX Volume`, and `PreferredInput` controls summary.
- **Solo AI city (`Active`):** Automatically activated all `4` turrets (`Human/Owned`) and `factory_alpha_temp` (`Human/Captured/seq=1`), spawned AI tank and helicopter, and actively fought the Kaiju (`1200 -> 256 -> 0 HP`).
- **Both Win Conditions & Auto-Rematch:**
  - Kaiju defeated by AI city → `DEFENDERS VICTORY` Results card (`Top Wrecker: 3 buildings`), no mid-round Kaiju respawn, clean return to `CommandOverlook` as `Spectator`.
  - Round #2 rematch reset **100%** of collapsed buildings back to `Intact` (`notIntactAfterRematch = []`), then collapsing `arc_turbine_hall` triggered `KAIJU VICTORY` (`All City Cores destroyed!`, `Core Breaker: 1 core`) and returned cleanly to `CommandOverlook`.
- **M0 live checks & polish caught:**
  - Verified `seat.Disabled = true`, `HoldDuration = 0`, and `MaxActivationDistance = 20` live on `Tank_1`.
  - Caught that script-forced `seat:Sit` needed `SeatWeld` destruction + deferred `occupant.Sit = false` to eject unauthorized occupants reliably; fixed in `FactoryService.luau`.
  - Caught `RoundController` logging every 1s snapshot while in `Active`; fixed to log only on actual phase transitions.
  - Tuned `Config.Round.KaijuHealthBase` from `1200` to `2400` after the solo AI city melted Brontide in ~30s, lowered `OverlookPosition.Y` from `220` to `145` for stronger skyline framing, and fixed `1 building` singularization in `RoundService.luau`.

### Still pending

- Native multi-client Studio regression across `M0` + `M1` (verifying `ShuffleBag` alternation, `Spectator` late join, defender respawn `ForceField`, and real `DrivePrompt` tank boarding/driving/fire/exit).
- Uncoached `1v1` `H9` physical-iPad/phone playtest and tank server-movement latency measurement (required before public rollout).

## 2026-12-23 — M4–M6 live Studio verification & progressive-collapse fix

- Branch: `feat/m5-m6-vehicles-and-modular-destruction` (stacked on `M0–M4`).
- Environment: Roblox Studio `0.751.0.7511598`, single-server/single-client Play on rebuilt `build/KaijuCitybreakers.rbxlx`; **zero human testers**.

### Results

- Booted cleanly with `0` project-script errors and zero 1 Hz `RoundController` log spam. All `11` remotes registered (`AbilityRequest`, `AbilityResult`, `DestructionState`, `EvolutionSelect`, `MobilityVehicleControl`, `ModularChunkEvent`, `PlayerSettings`, `RoundState`, `TurretAction`, `TurretFired`, `VehicleControl`).
- Runtime systems verified: `CommandOverlook`, `CityCoreBeacons`, `ModularHeroTower_Alpha` (`12` anchored chunks), `MobilityVehicles` (`FastReconTransport` `hp=120`, `ArcadeHelicopter` `hp=140`), `4` registered turrets with `4` `UpgradeTurretPrompt` and `4` `PilotTurretPrompt`.
- Pure module checks passed `5/5` (`ShuffleBag` fair full cycle + opt-out skip; `ModularDestructibleContract` bitmask collapse threshold).
- Bio-Energy & Evolution: Smashing `ModularHeroTower_Alpha` filled `BIO-ENERGY 45/60 -> 100/60`, popped the 3-card Evolution Quick Picker (`[1] Seismic Smash`, `[2] Mineral Hide`, `[3] Titanic Stride`), and auto-picked `siege_shockwave` (`EvolutionLevel = 1`) after timeout.
- **Defect caught & fixed:** In `ModularDestructionService`, destroying `Upper_W`/`Upper_E` while `2/4` base chunks survived left `CrownCore` and `RoofSlab` floating visually in mid-air. Fixed with **tier-based progressive collapse** (`StructuralTier` `1..5`): any tier losing `>50%` of its chunks collapses itself and every tier above it sequentially (and drops mounted rooftop turrets).
- Added reversible `AtmosphereService` (`Atmosphere` haze, golden-hour `ClockTime`, subtle `Bloom`, and `ColorCorrection` with zero extra dynamic lights).

### Still pending (handed off to Opus 5.6 in `docs/HANDOFF_OPUS_5_6.md`)

- **Re-verified live on `066d7f2`:** `AtmosphereService` (`ClockTime = 16.4`, `Atmosphere`, `Bloom`, `ColorCorrection`) rendered cleanly with warmer horizon depth; smashing `ModularHeroTower_Alpha` cascaded `Upper_E`, `Upper_W`, `CrownCore`, and `RoofSlab` cleanly (`mask: 3891`), leaving `Base_SE/SW` + `Mid_SE/SW` standing solid with **zero floating roof or crown**, while filling `BIO-ENERGY 165/60` and opening the 3-card Evolution Quick Picker (`0` script errors).
- **Verified live on `ae4f2e0` (M7):** `OuterHorizonScenery` (`80` ridge & distant-skyline parts), `CityAction` remote, Client Audio API chain (`CitybreakersAudioOutput`, `CitybreakersMasterFader`, `CitybreakersListener`), and real `TurretRig` target tracking (`machine_gun_turret`: `State = Tracking`, `AimActive = true`, `yawDeg: 0.0 -> 90.0`, `pitchDeg: 15.9`, `shotSeq: 57`) with `0` project-script errors.
- **Verified live on Opus 5.5 hardening pass (`feat/m7-multi-city-and-evacuation`):**
  - Static gate `./scripts/check.sh` passed (`0` errors, `0` warnings, `0` parse errors) after adding `MathValidation`, `RateLimiter`, `HorizonController`, and fixing all nine must-fix Opus 5.5 review items.
  - Pure unit checks passed (`MathValidation`, `RateLimiter`, `ShuffleBag`, `ModularDestructibleContract`).
  - Exploit rejection: `14/14` pre-fix fuzz payloads and post-fix `5×` `Evacuate` spam + `NaN` vectors (`TurretAction`/`VehicleControl`/`MobilityVehicleControl`) rejected silently (`Moved=0`, `ForceFields=0`, `0` errors).
  - Single control mode & `E` conflict fix: `ServerHumanFireWhilePilotingReason=piloting`, `PromptsEnabledWhilePiloting=false`.
  - Collision groups & rooftop turret link: `FastReconTransport` and `ArcadeHelicopter` registered on `DestructibleQuery` (`DamageHitbox`); `ModularHeroTower_Alpha` `RoofSlab` registered on `ModularChunk` (`RoofHitsAttack=true`, `RoofHitsDefault=true`), `RoofRaycastHit=RoofSlab`, `NormalY=1`, `LinkedModularId=modular_hero_tower_alpha`.
  - `TransportService` hijack fix: forced `Seat:Sit(hum)` while unoccupied ejected cleanly (`SeatHijackBlocked=true`, `occAfter=nil`, `hum.Sit=false`, `DriverUserId=0`).
  - Client-only `HorizonController`: `ServerOuterHorizon=false`, `BloomGate=true` (`ReducedEffects` disables `BloomEffect` live). Pre-wedge build measured `251` parts; final `WedgePart` coastal-ridge build creates `283` anchored shadowless non-colliding `BasePart`s (`1` bay water + `72` coastal ridges + `4` headlands + `200` skyline parts + `6` bridge parts). Visual capture (`M7_Ridge_Skyline_Final`) confirmed sweeping angular `WedgePart` coastal mountain ridges, bay water rim, stepped satellite-city skylines with warm/cyan window strips, and distant suspension bridge pylons with `0` project-script errors.
  - Gemini Neon final review follow-up (`feat/m7-multi-city-and-evacuation`): fixed `CombatService` overflow-magnitude vector validation via `MathValidation.NormalizeFiniteDirection`; reordered `DestructionService:Damage` to emit payloads before `_onStateChanged` and allowed `AegisShield` recharge on `Damaged` hits while `TitanFortress` stands; fixed `nil == nil` occupant release guards in `TransportService`/`FactoryService`, added `TransportService` deferred sit verify, `_step` alive/seated check, separate `mobilityExit` rate-limit bucket, and `FactoryService` driver release outside `Active`; unlocked desktop cursor during `NeedsEvacuation` in `CameraController` and `AimController`.
  - Minor engine note: `SoundService.DefaultListenerLocation` cannot be overridden from a client LocalScript (returned `Enum.ListenerLocation.Default`); zero legacy `Sound` instances exist, so double-listening does not occur today. `rbxassetid://203785492` confirmed absent from `src/` and `build/KaijuCitybreakers.rbxlx`.
- **Still pending before merging into `main`:** import the 9 original Blender `.glb` assets into the Studio place and expand the inner organic multi-city districts, add `M8` Audio API SFX assets, verify Arcade Helicopter flight/ceiling/landing and real `DrivePrompt` tank boarding in Studio, run a native two-client Studio regression, and complete physical-iPad (`H9`, `H15–H21`) playtests.

## 2026-12-23 — M8 living island, scripted Studio checks

- Branch: `feat/m8-living-cities`. Environment: Roblox Studio on one Mac. **Zero human testers and zero physical devices.** Everything below was driven by scripts and judged from screenshots.

### Two-player regression

- `KaijuLivingIslandV6` passed all 25 checks on `a87e9b5` and again on `f0d9daf`.

### Seen working in single-player Play

- Helicopter, buggy and factory tank: board, drive or fly, leave. Tank fires.
- Manned guns: aim, fire, upgrade to tier 2. A manned cannon hit took Brontide from 2,400 to 2,320.
- A captured factory sent out two tanks that advanced on their own.
- Undefended, the city core fell about 3m35s after the round started.
- The end-of-round camera, results card and side picker.

### Touch layout (Device Simulator)

- iPad 9th generation (1080×810) and Galaxy A06 (705×338 usable): lobby, on foot, kaiju, helicopter, gun placement and tactical map; manned gun on the iPad only.
- Found and fixed: crosshair offset, touch camera starting too close, overlapping helicopter buttons, Bio-Energy bar under the thumbstick, attack buttons in the lobby, map column too narrow.
- Studio held 60 FPS during this, which says nothing about an iPad: the simulator changes the screen, not the hardware.

### Not tested

- Any physical iPad or phone, any human, any poor connection, and the sound mix, which nobody has listened to.
- Evacuation, core repair and sitting at a gun the player has placed. (Tested in the next entry.)

## 2026-12-23 — Tecton, new animation and commander tools, scripted Studio checks

- Branch: `feat/m8-living-cities`, on the commit that adds this entry. Environment: Roblox Studio on one Mac. **Zero human testers and zero physical devices.**

### Three-player regression

- `KaijuLivingIslandV7` passed all 40 checks. Two earlier runs failed on the harness itself: too little time for the siege step, and an assertion that ignored the kaiju still attacking.

### Seen working in single-player Play

- Tecton as a player: quake collapsed nine buildings around it; health 3,363 and the expected walk speed. Brontide's smash and roar poses.
- Tecton run by the computer: over 45 seconds in towns and a city it used roar, charge, quake (every 12 to 16 seconds) and smash, and collapsed 37 buildings.
- Undefended, the core fell to it about 2m50s into the round.
- Building a gun by click, manning it and firing, and leaving it on the ground without gaining a shield. The preview refused a spot beside a parked helicopter and said why.
- Bailing out of a helicopter at about 150 studs: shield for three seconds, parachute all the way down, no damage. The descent was then made faster, from 14 to 24 studs a second, and not flown again.
- This is where the tipped-over minigun was found and fixed.
- Simulated Galaxy A06: the three-way picker, Tecton and the QUAKE button.

### Rendering cost, simulated iPad (9th generation)

Measured on the Mac before Tecton was added. These are scene costs, not iPad frame rates.

| View | Triangles | Draw calls |
| --- | --- | --- |
| Central City street | 150,000 to 217,000 | 177 to 273 |
| Skyline from outside | 514,000 | 602 |
| From the air | 729,000 | 771 |

Shadows add 200,000 to 780,000 triangles at graphics quality 21. The client held about 19,000 instances; heartbeat took 0.58 ms and physics 0.34 ms. The view from the air is the most likely to struggle on a real iPad.

### Not tested

- Any physical iPad or phone, any human, any poor connection, and the sound mix.
- The other placement refusals (too steep, another city, too close, limit reached), and the gamepad controls for building.

## 2026-12-23 — Sculpted kaiju, city kit and unit tactics, scripted Studio checks

- Build: `68aa2b0`, plus the one-line harness fix described below. Environment: Roblox Studio on one Mac. **Zero human testers and zero physical devices.**

### Three-player regression

- `KaijuLivingIslandV9` passed all 57 checks in 298 seconds. This is its first full pass, including the core siege, evacuation, repair and leaving steps.
- Two runs before it failed. In the first, the second copy of the game was still opening when the 40-second limit ran out, on a busy Mac. In the second, the harness fired at a weak spot while the blaster was still cooling down from the step before; it now waits.

### Seen working in single-player Play

- Both kaiju as statues and run by the computer: walking, smash wind-up, beam from the mouth, glowing weak spots.
- Found and fixed: a folded chest plate that drew black, a chin plate covering the storm heart, tusks breaking up at a distance, and bare white bodies before the textures arrive. The last two were fixed after that session and have not been looked at again.
- Units defending Titan Fortress: tanks held junctions and fired every two to three seconds, and moved when the kaiju left their range. Tecton went from 2,832 to 1,395 health in about 40 seconds. The scout kept 320 to 535 studs away and was never hit.
- Left completely alone, the core fell to Brontide about 2m40s after the round began, with no damage taken.

### Not tested

- Any physical iPad or phone, any human, any poor connection, and the sound mix.
- Frame rate with the new kaiju and city kit together, at tablet graphics quality.
- The kaiju's later phases.

## 2026-12-23 — Balance and weak spots, scripted bots in Studio

- Build: working copies on the way to `3b48712`. Environment: single-player Play in Roblox Studio on one Mac. **Zero human testers and zero physical devices.**

| Bot | Setting | Result |
| --- | --- | --- |
| Commander, normal income | 4,800 health | Lost at 213 s; Brontide on 457 health; five tanks and a siege tank destroyed |
| Commander, normal income | 4,800 health, other city | Lost at 192 s; Brontide on about 1,100; it went for the core and mostly ignored the tanks |
| Brontide, alone | two cities, 0.65 damage | Won at 140 s with 4,643 of 5,000 health |
| Brontide, alone | three cities, 1.1 damage | Won at 221 s, never below 4,609 of 5,800 |
| Brontide, alone | three cities, more tanks, 1.5 damage | Lost at 235 s; two cores destroyed, the third at 89 of 170 |

- Weak spots on Tecton while it walked, firing from 70 studs: chest 14 of 15 shots and back 14 of 15 counted, and both broke on the 14th. Before the fix the chest took 23 counted hits out of 57 shots. A broken crack goes dark and lights again after its 20 seconds. From well above, the head covers the chest spot.
- Field depot: refused while the factory stood and while the commander was short of points, charged once, then built a scout. The collapse was set by script.

### Multi-client regression

- On the final numbers: `KaijuLivingIslandV10Rounds` passed 37 of 37 checks in 142 seconds and `KaijuLivingIslandV10Siege` passed 23 of 23 in 193 seconds.
- Before that, the single V9 test failed at two different siege steps. Both depended on which cities were drawn: Arc Power Plant lands its commander too far from the core to repair it, and Titan Fortress's shield gives back more than the few hits the test landed. The test now moves the commander into range and keeps hitting. The game was right both times.
- Two more attempts never got going: one client missed the 40-second start limit, and one test started from an already used window never launched its clients.

### Not tested

- 1.35 damage and 4,200 health were set after these runs. The next section covers both.
- Tecton played by a person or a bot, two or more commanders, and any human.

## 2026-12-23 — The computer's kaiju against tanks, scripted commander in Studio

- Build: working copies on top of `e92dbdc`. Environment: single-player Play in Roblox Studio on one Mac. **Zero human testers and zero physical devices.** The bot starts with the normal 150 points, takes the factory and five guns, buys tanks, and shoots at the kaiju on foot. Kaiju health was 4,200 for Brontide and 4,956 for Tecton.

| Kaiju behaviour | Kaiju | City | Result | Core left | Tanks lost |
| --- | --- | --- | --- | --- | --- |
| Before | not noted | not noted | Commander won at 130 s | 162 of 170 | 0 |
| Turns on tanks, walking | Tecton | Azure Harbour | Commander won at 187 s | 170 | not counted |
| Also runs at them | Brontide | Azure Harbour | Commander won at 203 s | 144 | 11 |
| Also runs at them | Tecton | Titan Fortress | Commander won at 174 s | 162 | 1 |
| Also runs at them | Brontide | Arc Power Plant | Kaiju won at 181 s with 2,121 health | 0 | 5 |
| Final: both run equally fast, no weaving | Tecton | Titan Fortress | Commander won at 235 s | 123 | 6 |
| Final | Brontide | Arc Power Plant | Commander won at 231 s | 13 | 12 |
| Final | Tecton | Central City | Kaiju won at 197 s with 501 health | 0 | 7 |

- Core and health figures come from the last reading, up to 10 seconds before the end. A fourth final round was cut off at 120 seconds by the time limit on the test.
- In an earlier attempt the click on Commander did not register, so the player became the kaiju. That round is left out. A lone player who chooses nothing is meant to be the kaiju.
- `KaijuLivingIslandV10Rounds` passed 37 of 37 checks in 118 seconds and `KaijuLivingIslandV10Siege` passed 23 of 23 in 138 seconds, on the final code.

### Tecton played alone, three cities, 1.35 damage

- Build `4e199d1`. A bot that walks at the nearest core pressing smash and quake won at 245 seconds. The last reading before the third core fell was 337 of 6,844 health, after fighting up to nine units at once.
- It does not dodge or evolve, so a person has room to do better.

### Rendering, same Mac, graphics level 8

| View | Triangles | Draw calls |
| --- | --- | --- |
| Street | 270,000 | 356 |
| Skyline | 139,000 | 251 |
| From the air | 668,000 | 712 |
| Beside the kaiju | 36,000 | 73 |

- All four held 60 frames a second. A MacBook M5 says little about an iPad, and the view from the air is the one to check first.

### Not tested

- Anybody driving a tank against the running kaiju, two or more commanders, and any human or physical device.

## 2026-12-24 — Unit AI, solo tuning and the guide, scripted bots in Studio

- Build: working copies up to `4272ace`. Environment: single-player Play in Roblox Studio on one Mac, with some rounds in the Device Simulator (iPad 9th generation, Galaxy A06). **Zero human testers and zero physical devices.** Kaiju health and city damage are at the first solo step unless noted.

| Side | Kaiju | City | Result | Notes |
| --- | --- | --- | --- | --- |
| Commander, idle for the first 100 s | Tecton | Titan Fortress | Kaiju won at about 170 s | A player who does nothing loses |
| Commander | Brontide | Arc Power Plant | Commander won at 221 s | Core 41 of 170, next step harder |
| Commander, with the head start | Brontide | Arc Power Plant | Commander won at 166 s | Core 41 of 170 |
| Commander, with the head start | Brontide | Central City | Commander won at 205 s | Core 108 of 170 |
| Kaiju, full-strength cities | Tecton | three cities | Cities won at 224 s | Two cores broken, third at about 100 of 170 |
| Kaiju, sleepy cities and rest | Tecton | three cities | Kaiju won at 249 s | About 2,600 of 6,844 health left |

- Units in the last commander round: a gunship lived 171 seconds and a tank 169. Two tanks got back 238 and 276 health at the factory. Units in range fired 52 to 70% of the time and stood idle 0 to 5%. Before, gunships came within 10 studs of the kaiju; now 13 at the closest and 85 for the second one.
- The siege tank spent 40 seconds of its 123 running away and was never repaired.
- Real key presses were used for the opening as Brontide: out of the volcano, to the city and a first smash. Everything else was scripted.

### Not tested

- Any human, any physical device, driving a tank against the running kaiju, two or more commanders over a full round for balance, a gamepad, sound, or a slow connection.

### After the second review and the wording pass

- Build: the commit that adds this section. Multi-client regression in fresh Studio sessions: **Rounds 37 of 37, Siege 23 of 23.** The Siege half had last run on `4272ace`, where it stopped at a check that compared the repair button's old label.
- Commander bot, Brontide, Arc Power Plant, first solo step: commander won at 138 s, core 129 of 170. Nine units, firing 37 to 90% of the time in range. The siege tank fired in 90% of it and ran for 8 seconds.
- Repair, set up by hand by moving the kaiju away once a tank was nearly destroyed: the tank went from 45 of 180 health and 339 studs away to the yard within 9 seconds, and had 126 health 9 seconds after that.
- Brontide's beam now completes its step on the goal card. Unit health bars exist during a round; before, they never did.
- Still no human and no physical device.

### Published for a family playtest

- Source commit: `528feda3b713e8ac398cfaea2b89e1e73f438c7b`, artifact `KaijuCitybreakers-528feda3b713.rbxlx`, SHA-256 `4c2522369222e3f7d38832736ac0d1c2e761cb4e8ab3241a1566c2ad0690492b`. Studio logged `Published "Kaiju Citybreakers" to Roblox.` for place `137103245194702` in universe `10609698937`. **Place version 25.**
- Published from `feat/m8-living-cities`, not `main`, at the owner's request, because `main` waits for exactly this test. This is an exception to `RELEASE.md`. Roll back from the place's version history.
- Checked on the published version through a cloud Luau session: 170 scripts, four cities, 952 buildings and the new wording. Checked in Studio with the published place open: a solo Brontide round started and all 331 meshes, textures and sounds loaded.
- **Not checked:** joining a live server from the Roblox app, because it was signed out on the test Mac. The first person to join is that check.

## 2026-12-24 — First human playtest, PlayStation, version 25

- One tester, the project owner, on a PlayStation, published build `528feda`. Uncoached, notes by voice afterwards. "Pretty good as a first attempt."
- Reported: vehicles in the small towns overlap; the beam comes out of the chest and cannot be aimed; missiles do not behave like missiles; driving is "a bit iffy"; nothing says what the D-pad does; the shop can be opened anywhere with no clue where; getting into a tank or helicopter is hard to discover; units stayed after the round and capture rings were missing in the second round.
- Asked for: creatures the kaiju can call, a jetpack, more weapons, a vehicle station, moves that differ between kaiju, a 15 to 30 second respawn, guns that can be destroyed (from somebody else, passed on by the owner), over-the-shoulder aiming, and instructions with pictures.
- Joining from the Roblox app works, which version 25 had not been checked for.

### What was checked afterwards, in Studio

- Single-player Play with Roblox's device simulator as a PlayStation 5, an iPad (9th generation) and a Galaxy A06. Controller actions were fired by script, not by a physical controller.
- PlayStation commander: start button, shop pages, rifle and launcher, tank and gunship (drive, fire, missiles, get out), careful aim. PlayStation kaiju, both: beam, thunderclap, boulder, packs, D-pad evolution picker, destroying a gun. iPad kaiju. Phone commander: tutorial, shop and tank.
- Tanks in a fight, all pairs, sampled twice a second for 56 seconds: closest 17.6 studs, never overlapping. Before the fix a pair sat 5.4 studs apart for 16 seconds.
- Glowing spots, computer-run kaiju walking 307 studs in 35 seconds, 2,062 rays from 90 studs aimed at where the spot was a moment before: 97% counted with no delay, 97% at 0.1 s, 95% at 0.2 s and 94% at 0.3 s. Late aim on a slow connection costs little.
- Multi-client regression in fresh Studio sessions: **Siege 23 of 23, Rounds 39 of 39.** Rounds failed twice first at the glowing-spot check. The harness holds the kaiju in mid-air, where the falling animation swings the spot 9 studs in a quarter of a second, and it aimed at where the spot had been; the ray hit the head. It now aims at the spot as the shooter's own client sees it. Only the test changed. Siege was not run again after that.

### Not tested

- The new version by any human or on any physical device, a real controller's stick feel, sound, two or more commanders for balance, or a slow connection.

### Published as version 26

- Source commit: `b5f85233c5bfac099e754a0666a966981e4e6c6f`, artifact `KaijuCitybreakers-b5f85233c5bf.rbxlx`, SHA-256 `28e358889d759a157683ada1e04db34ef174aa122ce91d0d2e8b4f4f03906a32`. Studio logged `Published "Kaiju Citybreakers" to Roblox.` for place `137103245194702`. **Place version 26.** From `feat/m8-living-cities`, at the owner's request, as for version 25.
- Before publishing, in that exact file: a solo Brontide round, the beam dragged across a wall with the softer burn marks, and no script errors.
- Checked on the published version: 197 scripts and the new modules through a cloud Luau session. In a fresh Studio with the published place open, all 368 meshes, textures and pictures loaded. The sound players were not part of that check.
- A first load check reported 278 failures. It passed asset IDs as text, which Roblox requests as pictures, and it left textures missing for that session. `PreloadAsync` has to be given the instances.
- Store page after publishing: icon, five pictures, four active home-page pictures, the new description and a server size of 6.
- **Not checked:** joining a live server from the Roblox app.
- **Audience:** Studio reported the game as "available to players ages 16+". See `RELEASE.md`.

## 2026-12-24 — Review and polish before the second family playtest

- Build: `37cbb0b`. Another model reviewed the whole branch and reported 13 findings. All were checked against the code; 12 were acted on (one as a precaution, because testing did not reproduce it, and one only for the capture rings). Not changed: prompts overlapping the gun status bar on small phones, because this test is on PlayStation and iPad.
- Studio, one copy, Roblox's device simulator, controller actions fired by script:
  - **PlayStation 5:** Settings and the map open and close with Circle and never both at once; other buttons are off while a menu is open and come back after; GET IN appears only with a free vehicle; the launcher's rocket turned 90 degrees to follow the sights; a round that ends while the player is down shows the ending and clears the respawn; a downed player picks a new city with a button and comes back there with full health.
  - **iPad (9th generation):** the kaiju's other moves do nothing while the beam fires, and the server refuses them too; walking speed comes back afterwards; the hint for late arrivals is readable.
  - No script errors in either.
- Module tests: kaiju mind 12 of 12, unit tactics 21 of 21, player guide 16 of 16, brood balance 10 of 10, missile flight 7 of 7.
- **The multi-client regression needs an unlocked Mac.** With the screen locked, macOS starves the hidden test windows. Siege failed five times on the new code, at different early points. The control was version 26, which had passed 23 of 23: run locked, it failed too, at the same Smash check the new code had failed at. Those failures say nothing about the build.
- `KaijuLivingIslandV10Rounds` on `37cbb0b`: **42 of 42 in 200 seconds**, two clients, with the Mac locked. It covers late arrivals, the pads, the shop, the respawn and the clean start of the next round.
- `KaijuLivingIslandV10Siege` on `37cbb0b`, once the Mac was unlocked: **27 of 27 in 201 seconds**, three clients. The new checks cover a downed commander choosing a city and coming back in it, somebody arriving in the countdown, and a kaiju swapping on the commanders' pad.

### Not tested

- The new version by any human or on any physical device, a real controller, how it sounds, two or more commanders for balance, or a slow connection.

### Published as version 27

- Source commit: `37cbb0b34453`, artifact `KaijuCitybreakers-37cbb0b34453.rbxlx`, SHA-256 `59d865891a81adb7515c2122b7d516b88aa959805802bb0b379ce1ed2883e6af`. Studio logged `Published "Kaiju Citybreakers" to Roblox.` for place `137103245194702`. **Place version 27.** From `feat/m8-living-cities`, at the owner's request, as for versions 25 and 26.
- Before publishing, in that exact file: a solo Brontide round, the beam, and no script errors.
- Checked on the published version: a cloud Luau session reported version 27 with the new settings, and all 153 project scripts are there. In a fresh Studio with the published place open, all 376 meshes, textures and pictures and, checked separately, all 17 sounds loaded, and a solo round started with no script errors.
- **Not checked:** joining a live server from the Roblox app. The audience is still "ages 16+".

## 2026-12-24 — Second family playtest, version 27

- Build `37cbb0b`, published version 27, on the owner's devices. Reported by voice, uncoached; how many people played was not recorded.
- Reported as broken: people and the kaiju fall out of the map; buying while dead; the kaiju using shops and guns; a stuttering gunship; buggy wheels that do not turn; upgrades that cannot be seen.
- Reported as unbalanced: a gunship cannot be killed; the beam cannot aim up; too many guns to start with; no time to react to the kaiju.
- Everything reported and asked for is in `HIT_LIST.md`.

### What was checked afterwards, in Studio

One copy, scripted input. Sections A and B of the hit list.

- **Buying while dead:** 24 shop requests sent with 613 points while down. Nothing bought, nothing spent.
- **Kaiju at a gun and a shop:** prompts are off, and requests sent anyway change nothing.
- **Vehicles at a low frame rate:** a helicopter held 96.0 ± 0.00 studs/s at 19 and at 44 frames a second. A tank held 34.0 ± 0.00 at 19.
- **Buggy:** wheels turned 60.8 radians over 147 studs, which matches the distance.
- **Beam at a hovering helicopter, about 70 degrees up:** half its health at 0.6 s, destroyed at 1.7 s.
- **Upgrades:** both kaiju evolved through real play. The pulse fired every 3.5 s and took 45 from a tank. It also wasted three of six on an empty buggy, which is fixed.
- **Alarm:** with the player standing still, the computer's Brontide set it off 1,010 studs away, 37 seconds before the first damage to the core.
- Module tests: kaiju mind 12 of 12, unit tactics 21 of 21, player guide 16 of 16, brood balance 10 of 10, missile flight 7 of 7.
- **Tecton's rocks at a hovering helicopter:** 140 to 65 to 0. Two rocks, two hits.
- **PlayStation 5 and iPad (9th generation)** in the device simulator, as Tecton: buttons named for its own moves, nothing overlapping, no script errors.
- **`KaijuLivingIslandV10Siege`: 27 of 27.** Three earlier runs failed: twice a test player never connected or got ready, and once a core fell too slowly. The load average was then 20 to 150, because four copies of Studio do not fit in 16 GB. Version 27 passed on the same Mac once it was calm, and so did this build. The change below came after that run.
- **`KaijuLivingIslandV10Rounds`: failed at its 12th check, then 42 of 42 after a fix.** Somebody arriving late walked onto the commanders' pad before their title card had closed, and the choice was thrown away. The game now asks again while they stand there.

### Not tested

- The new version by any human or on any physical device, a real controller, how it sounds, or two or more commanders for balance.

## 2026-12-24 — The new lobby and mountains, before release

- One Mac, one or more local Studio copies, scripted input. Nobody has played it yet.
- **Seen working, with no script errors:** the deck; the three steps on the PLAY pad with a keyboard, a PlayStation 5 controller and an iPad (device simulator); the reveal; a round begun as kaiju and as commander; the results card; the big screen with no round running; and the watch camera on iPad and PlayStation layouts.
- **`KaijuLivingIslandV10Siege`: 28 of 28**, three clients. New checks: with nobody in line no game starts, and the kaiju comes from those who asked for it.
- **`KaijuLivingIslandV10Rounds`: 46 of 46**, two clients, with the Mac locked. New checks: watching, the next view, stopping, and a late commander joining. An earlier run stopped at the rotation check because the test itself had asked for commander.
- **Slopes:** about 4% of the land is steeper than the kaiju can climb, down from 31.5%, measured outside Studio on the real height formula.

### Not tested

- Anything by a person or on a real device; the big screen during a round; the chooser on a phone.

### Harbour, birds and ground, added afterwards

- **Seen in Studio, no script errors:** the harbour from the air and from the lighthouse; Tecton walking into a crane, which fell across the ship; flocks leaving the trees near Tecton; gulls.
- **Gaps under cliffs:** one was seen beside the quarry. After the fix, 6,608 places where two tiles of ground meet were read back from the terrain, and none had a gap.
- **Routes over the new mountains:** from both lairs to all four cities a path was found, 2,190 to 3,497 studs long, which is 38 to 61 seconds at walking speed. The steepest step on any of them is 0.85.
- The two regressions have not been run again since these changes, which are on the player's own device apart from the shape of the ground.

### The airstrike, added afterwards

- **Played in Studio as a commander,** against the computer's kaiju: the pointer called bombers 2.4 seconds after it was first on the kaiju, and five of nine bombs hit (350 damage, a tenth of its health). The laser, the meter, the planes, the marks on the ground and the bombs all drew, with no script errors.
- **`KaijuLivingIslandV10Rounds`: 53 of 53,** two clients. New checks: holding the laser calls bombers, the kaiju's screen warns it, letting go sends them away and nothing falls, and a guided strike hurts it. The run before stopped at an older check, where one shot at a weak spot landed beside it. That check now takes three shots.
- **`KaijuLivingIslandV10Siege`** then passed with three clients, on the build with the harbour, birds and airstrike.
- `tests/lune/airstrike.luau`: 8 of 8. Standing still is hit by most bombs, running straight does not help, and turning back when they drop does.
- **Not tested:** by a person, on a touch screen or a controller, or with more than one commander calling at once.

### Bars, labels and new vehicles, added afterwards

- **Seen in Studio:** the commander's screen on a desktop, a phone and an iPad layout; the kaiju's on a PlayStation layout; a tank driven on the iPad layout, with its turret and gun following the sights; all four units and the waiting helicopter up close.
- **`KaijuLivingIslandV10Siege`: 28 of 28,** three clients. Its first run stopped on the wording of the repair button, which had changed: the test was updated. Its second could not connect three clients while the Mac was short of memory.
- **`KaijuLivingIslandV10Rounds`: 53 of 53,** two clients. One run before that read the kaiju's bomber warning in the same instant the bombers were called, before the screen could draw it. The test now waits half a second.
- **Not tested:** by a person or on a real device; the commander's screen on a PlayStation layout since the change; how many frames the new models cost on an iPad.

### Sounds, added afterwards

- **Measured in Studio, not listened to:** all 44 effects were played one after another 40 studs from the ears. Every recording loaded and could be heard within a tenth of a second. The loudest, the quake and a boulder landing, were then turned down. A limiter catches what still goes over.
- A tank driven in a round had its engine running and changing pitch.
- **Not tested:** whether any of it sounds right. That needs ears.

### Version 28 published

- Place version 28, built from commit `c42ed47`, 2026-12-24. All 392 pictures, meshes and sounds loaded in the published place with no failures.

## 2026-12-24 — The Deep, Maelgrim and a faster start, before release

- One Mac, local Studio copies, scripted input. Nobody has played it yet.
- **Server start:** the first player used to stand under an empty sky for about 28 seconds. They now have their character on a finished deck 5.6 seconds after the server starts. Storm Island was ready to play at about 31 seconds and The Deep at about 33 to 40. Studio on a laptop; a live server has not been timed.
- **Choosing a map that is not ready:** the card said "Building THE DEEP...", the round waited, and it started 9 seconds after the map was done.
- **Storm Island, back to the lobby, then The Deep, on one server:** no script errors.
- **As a commander in The Deep:** captured the factory, bought tier 2 and an attack sub, and drove it round the core while the computer's Maelgrim attacked. A whirlpool 45 studs away pulled the commander to 8 studs in 2.6 seconds, where a parked car stopped them.
- **As Maelgrim:** wrecked an outpost, called the Reef pack, which attacked a tank, and took an evolution.
- **Found on the way and fixed:** on touch and gamepad every spawn could face the wrong way; the full map drew the other map's guns down its edge. After the fix the view matched the kaiju's own direction on a PlayStation layout.
- **iPad (9th generation) and PlayStation 5 layouts** in the device simulator: the chooser with two maps, and Maelgrim's buttons. Nothing overlapped.
- **Frame rate in Studio at the highest quality,** with the server on the same laptop: 41 on Storm Island and 36 in The Deep. 268,000 triangles and 161 draw calls in the view measured in The Deep.
- **`KaijuLivingIslandV10Siege`: 28 of 28,** three clients. **`KaijuLivingIslandV10Rounds`: 53 of 53,** two clients. Both on Storm Island; The Deep follows below.
- Module tests: airstrike 8 of 8, missile flight 7 of 7, brood balance 14 of 14, player guide 16 of 16, kaiju mind 12 of 12, unit tactics 21 of 21.
- **Not tested:** by a person or on a real device; how it sounds; memory on an iPad with two maps in one server.

### After a second reviewer had read it

- Gemini Neon reviewed the whole change and reported ten problems. Each was checked against the code, all ten were real, and they are listed in the changelog. From the last, about small costs per frame, only the changes that save something were made.
- **Checked in Studio afterwards:** with The Deep unbuilt, four draws out of four fell on Storm Island. The rogue robot stood in The Deep for a round there. A whirlpool aimed at open water landed on the same spot as one aimed at the ground. The map was switched six times in under a second while it was being drawn, with no errors.
- **Read but not seen:** the end of a battle for somebody who stayed in the lobby.
- **As a commander on a PlayStation 5 layout:** the shop's three pages, the laser pointer and its meter, a tank and a cannon. This found the pointer's hints showing in vehicles and guns. Moving between shop buttons with a real controller cannot be simulated; the button was marked, but not pressed.
- PLAY AGAIN pressed with the keyboard: the next round was drawn 2.5 seconds later.
- **Multi-client, The Deep:** the rounds half ran five times. It failed three of them, on the first, third and fourth, each time because of the test. It expected Brontide's damage from Maelgrim, it staged the shots over the other map, and it sent the kaiju at a gun from one fixed side. All three are corrected in the test; nothing in the game changed for them. The failure over the gun was not traced to an object in the way, only stopped by choosing the clearest side.
- **On the final code, one fresh Studio each:** Siege 28 of 28 and Rounds 53 of 53, on Storm Island and again in The Deep. Module tests unchanged, all passing.

### Version 29 published

- Place version 29, built from commit `41961666d88b`, 2026-12-24. All 507 pictures, meshes and sounds loaded in the published place with no failures. This is the first published version with The Deep.

### After version 29, not published yet

- **Memory:** the game's own scripts hold 13 MB on a player's device and 14 MB on the server, the same after a whole round as before it. Measured with Roblox's heap profiler in Studio. Models and textures on a real iPad are still not measured.
- **A whole round in The Deep** on a small phone's layout, against the computer's Maelgrim, with a commander who did nothing: 60 frames a second, longest frame 67 ms, no script errors, and the kaiju never went below the ground. It reached the city after about 80 seconds and won after about two and a half minutes. Whether that is enough warning for somebody who is playing is for the testers to say.
- **iPad layout:** the console, the laser pointer and its meter. Found labels under other panels and fixed them.
- **The end of a battle:** a commander sees the closing shot and lands in the lobby. Somebody in the lobby stays there. The lobby case used made-up round messages, not a real second player.
- **`KaijuLivingIslandV10Rounds`: 53 of 53** on Storm Island. The run before it stopped at "and go on to the next view": the test pressed twice within the 0.15 seconds in which the server drops a second press. It now waits half a second. The siege half and The Deep were not run again, because only screen code changed.

## 2026-12-25 — Choosing a city, core shields and a check of every screen, before release

All in Studio by one developer's scripts. Nobody else has played it.

- **Why it was needed:** a commander's bot that built nothing lost its only core at 2:54 and 3:11 into two rounds. The kaiju was at the core within about 40 seconds and broke it in 24.
- **Shields:** as Tecton, three blows on a shielded core were counted and took nothing off it. The dome, the message and the goal card said so. The dome went at 1:15, and the next blow did damage.
- **With shields,** a bot that did what the goal card said held out for 5:21 and took Brontide down to 45%. The bots were not the same, so this shows a round can last, not by how much shields lengthen it.
- **The kaiju answering snipers:** against Maelgrim and Brontide, a commander who moved after the warning (1.8 to 1.9 seconds) was not hurt, and one who stood still was knocked down about four seconds after it. Tecton was only tried against somebody standing still.
- **Every screen from the lobby to the results,** as both sides, on the layouts of a small phone (Galaxy A06), an iPad (9th generation) and a PlayStation 5, with a script that lists text that is cut off, off the screen, very small or on top of other text. Found and fixed on the phone: the settings drawer ran off the bottom, "WHIRLPOOL" broke into two lines, BEAM covered the map, the pack's button did not say what it was for, labels lay on the thumbstick, and **the gold label for your next job was left out when the edge of the screen was full**. Turning the camera through a full circle in twelve steps, the gold label now shows at every one.
- **A camera that stopped following the kaiju** turned out to be the test tool putting an old camera setting back after each command. Left alone, the game's camera kept following.
- Module tests: core shield 6 of 6, player guide 20 of 20, kaiju mind 16 of 16, unit tactics 21 of 21, brood balance 15 of 15, airstrike 8 of 8, city draft 7 of 7, missile flight 7 of 7.
- **Not tested:** by a person or on a real device; whether 75 seconds of shield is dull for the kaiju; the new sounds by ear.

## 2026-12-25 — Languages and the full review, before version 30

All in Studio by one developer's scripts. Nobody else has played it.

- **Several players at once,** with real separate game windows, after the review's fixes: the siege half with three players on Storm Island and in The Deep, 42 of 42 checks each, and the rounds half with two players in The Deep, 53 of 53. The rounds half on Storm Island failed once at its 39th check, three shots at a weak spot that counted as plain hits, and passed 53 of 53 after the change below.
- **New in the siege half:** a commander spends their points, is knocked down, leaves for the lobby and comes straight back. They still had only what was left, and still waited until the moment they would have been back anyway.
- **Some runs of the rounds half never got going.** Studio's log shows the first client window opening the place and never connecting to the test server, before any of the game's own code. It is an occasional fault in how Studio launches the window, and running again from a fresh window gets past it. Another run gave up because the second window took more than 60 seconds on a busy computer; that wait is now 100 seconds, as in the siege half.
- **That failure was worth following up.** Standing still, all 80 of 80 rays aimed at Brontide's storm heart hit it, and so did every one aimed 5 studs to a side; at 10 studs none did. The other player's window was seconds behind and still saw the kaiju landing. The same thing happens on a smaller scale to anybody shooting at a kaiju that walks, so the server now allows for it (`weak_spot`), and the test waits for the kaiju to be at rest.
- **A driver who cheats:** in the old check, asking for 4 studs forty times a second got a 96-stud helicopter to 160 a second. Now it stays within the 35% allowance for late messages, while an honest driver whose messages come in bunches is never refused (`vehicle_check`).
- **Languages on a small phone** (Galaxy A06 layout), with the translation table swapped so that Studio shows them: German through the lobby, chooser, both sides, the shop and the settings; Japanese through the lobby, the chooser and a commander's battle. Nothing was cut off. Nobody who speaks any of the ten languages has read them.
- **Not tested:** by a person or on a real device; Korean, Polish and Turkish by eye; vehicles over a bad connection with the stricter check.
- **Found in the last look before release:** with a keyboard, the arrow keys turned the lobby camera and did not move the choice in the play menu. Every earlier test had missed it, because the test tool switches that camera off after each command. Retested by walking onto the pad with the camera left alone: the arrows choose the side and the city, and turn the tutorial's pages.

### Version 30 published

- Place version 30, built from commit `4af06b0583c9`, 2026-12-25. Roblox's own server reports version 30 with 235 scripts and 677 translated lines. In the published place, opened in Studio, 459 pictures and meshes loaded with no failures and there were no script errors. Sounds were not part of that count.
- The store page changed the same day: a new name and description, the same in ten more languages, and a picture of Maelgrim in The Deep in second place.

## 2026-12-25 — Sending commanders flying (version 31)

Automated and operator runs in Studio only; **zero human testers**.

- Two dozen copies of an avatar, thrown from random streets in Azure Harbour, three for each kind of blow: 23 flew between 93 and 284 studs, one hit something after 28. None was lost off the map. Longest from blow to rest: 4 seconds.
- On Storm Island the computer's Tecton did it by itself: a smash the commander survived (100 to 45 health) threw them from 45 to 150 studs away and they stood up 1.8 seconds later. A later attack knocked them out and they came back after the usual wait.
- Checked with the test tool calling the same function: a knock-out from a buggy's seat, a hit survived in the seat (no throw), being thrown clear of a wrecked vehicle in The Deep, and the layout on a simulated small phone and PS5.
- **Not checked yet:** a player's kaiju doing it to another player over a network, a real iPad or PS5, and how it sounds.

## 2026-12-25 — Third family playtest (version 30, PlayStation)

One adult on a PlayStation. What they said, and what was found:

| What they said | Cause | Now |
| --- | --- | --- |
| Buggies, the helicopter and gunships only go up and down | Roblox's walking controls took the left stick first | Steer |
| Holding Cross only jumps, no jetpack | The same, for Cross | Flies |
| The player sits on top of the helicopter | The seat was outside the model and the pilot was drawn | Pilot is hidden inside |
| No way to repair or replace a broken gun | There was none for wrecks, and repair was not offered | Hold Square beside it |
| No way to see how to evolve Tecton | It was only shown when it was ready | D-pad down at any time |
| Commanders need a sprint | New | Press the left stick in |
| Destroyed gunships fade out | They were only faded | They fall, burn and explode |
| Computer gunships never fire missiles | They had none | A pair every 8 seconds |
| The kaiju should throw cars, and they should deform | New | Triangle beside a car |

**Why the earlier tests missed the controls:** they called the game's button actions directly. That skips Roblox's own controls, which were what got in the way. Controller tests now use Studio's Controller Emulator, whose presses arrive as a real pad's do. How is in [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md).

### Checked afterwards, in Studio only (version 31)

- **With emulated controller presses on the PlayStation 5 layout:** jetpack, buggy, helicopter, gunship and tank all steer; gun repair and rebuild; sprint; EVOLVE; grabbing and throwing a car, which took a gun from 300 to 110 and a building from 20 to 5.
- **By touch on an iPad layout:** sprint (28 studs a second), grab, throw, dropping the car by smashing, steering a submarine, and the evolution cards. On a phone layout the buttons and cards were only looked at: Studio's simulated notch puts taps in the wrong place.
- **By keyboard, with the camera left alone:** the play menu, jetpack, sprint and running.
- **In The Deep:** the submarine and the attack sub with their pilots out of sight. Both were destroyed with somebody in them, who came to no harm. The submarine and buggy were back within 19 seconds.
- **The computer's kaiju** threw a red car and a van at a commander who stood still; each did 60 damage.
- **Labels:** none touched the list of controls in 1,250 samples while the view turned.
- **Not checked:** a real PlayStation or iPad, how fast crumpled cars draw on an iPad, and how any of it sounds.

### Review of this build

Gemini Neon read everything since version 30 and reported seven problems. Each was checked against the code, all seven were real, and all are fixed:

- A car thrown the moment it was up could be refused if the message picking it up had been slow. The thrower saw it fall, everybody else saw it still held, and no other car could be picked up. In Studio, a throw sent 0.15 seconds after the grab is now held until the car is up and then lands, and after a throw that is refused the next grab works.
- The Spanish for GRAB CAR used a word that is rude in most of Latin America. The Italian and French each had a small mistake.
- Guns could be upgraded under fire by a changed client, and repaired after the round.
- Six attacks in a row lay over the kaiju's energy bar on a screen 1280 wide, and the evolution cards could run off the narrowest phones.
- A kaiju that failed to pick up a car stood still for half a second, and a commander getting out of a vehicle could carry on an old sprint.

### Last look before publishing

- With emulated controller presses, the play menu and the tutorial open, move and close.
- **Found:** the kaiju's jump has never worked. Roblox does not lift a character ten times the usual size when it asks to jump. On a controller nothing promises a jump, but on a touch screen Roblox showed a large button for it that did nothing. The button is gone and SMASH has its place. Looked at on an iPad, an iPhone 16 and an iPhone 7 layout, with six attacks and the evolution cards up.
- **Several players at once, in Studio:** Siege with three players and Rounds, 42 and 56 checks, all passed on both maps. Three of the four ran on commit `8d5b45b`; Siege on Storm Island ran on the published commit.

### Version 31 published

- Place version 31, built from commit `82b7d0154ef8`, 2026-12-25. Roblox's own server reports version 31 with 246 scripts and 698 translated lines. In the published place, opened in Studio, 561 pictures and meshes loaded with no failures, the eleven bendable cars could all be made, and there were no script errors. Sounds were not part of that count.
- **Not checked by keyboard:** flying the helicopter.

## 2026-12-25 — Evolution forms, area attacks against aircraft, weak-spot marks

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- All three kaiju looked at in each of their four forms. One round evolved three times with the real keys: colours, growths, size and camera followed, and the console stayed free of errors.
- Every area attack fired at a gunship and a helicopter held overhead: each lost health once per attack. A helicopter held above an attack's reach lost none.
- Weak-spot marks looked at as a commander on a simulated iPad and two phones: in front, behind, aimed at, damaged, broken. **Found there:** the name, worth and progress of a spot were never drawn, because Roblox does not draw what lies outside a floating sign's own box. Fixed and seen working.
- **Not tested:** a real iPad or PlayStation, sounds, and whether anybody finds two hits for a gunship fair.

### Review afterwards, in Studio only

- An outside review (Neon) made 16 findings. All were checked against the code, found right and fixed. The worst: one area attack could destroy a full-health gunship, the evolved kaiju's smash passed over commanders on foot, and evolving in the middle of a smash lost the blow.
- **Seen working after the fixes:** the largest form's smash hits a commander on foot (500 to 445 health). A gunship with 100 health loses 34 to a smash or thunder and 50 to a quake, charge or whirlpool. A hub helicopter goes down on the second blow and its pilot is thrown clear, alive. Fourteen smashes across three evolutions all landed. A car held while evolving stays held and can be thrown.
- Three rounds of the heaviest effects at once held 60 frames a second on the Mac, slowest frame 19 ms. That says nothing certain about an iPad.
- **Not tested:** Skybreaker Pulse against aircraft in play (unit test only), and the computer's kaiju attacking aircraft through a whole round.

## 2026-12-26 — Power stations

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- **As the kaiju, on Storm Island (iPad layout):** the goal card, countdown, map marks and world marker all lead to the station. It took 15 smashes. The core's shield then went, 40 energy was paid, the message and goal changed to the core, and the core took damage.
- **Against the computer, in The Deep:** the computer's kaiju reached the city as the opening shield ended, went for the station first, broke it, then broke the core and won. The console stayed free of errors.
- Stations looked at in Central City and Pearl Haven. A unit test checks that all eight cities have one, clear of the core, the hub, other buildings and the roads.
- **Not tested:** several players at once, the repair button on a station, real devices, sound, and whether a commander can hold a city for a fair time.

## 2026-12-26 — The flood in The Deep, in Studio only

Pearl Haven, one computer-played kaiju moved to the glass by the test script. No human players.

- The dome filled from the street to the top in about seven seconds. Cars flew, landed on their sides and roofs, and stayed there. Trees near the hole came down. Fish swam in afterwards.
- A commander on foot 420 studs from the hole was carried about 100 studs and lost 1 health of 100.
- A buggy with a driver was pushed 28 studs. It kept 120 of 120 health and its driver 100 of 100.
- The next round began with the dome dry, the glass whole and the cars back.
- Frame times on the Mac over the flood: 16.7 ms in the middle, 19.7 ms at the 99th percentile, 30.6 ms at worst. No errors.
- **Not checked:** iPad, PlayStation or any other real device, more than one player, the sound, and the three other domes.

## 2026-12-26 — Wild places, grown young, and the PlayStation faults again

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- **Wild places:** all six looked at, awake and asleep. As the kaiju on Storm Island: 50% to 69% health, 60 energy and a pack of four grown young, and the place dims afterwards. As a commander at Old Stones: alone in the ring for 11 seconds, 500 points paid. The computer's kaiju went to Whispering Wood when hurt and healed from 55% to 73%, and in The Deep it swam through the wrecks to the Sunken Fleet (40% to 58%). **Found there:** being shot on the way made it forget where it was going. Fixed. A round that ends with a place awake leaves nothing behind.
- **The grown young:** Arcfang, Galewing, Stampback, Gripclaw and Inkray were each seen using their trick on a commander or a tank. After the review's fixes the Splitstone was seen to break into three when shot, and a gift made while the pack is first tier brings second-tier creatures (2 Gripclaws and 2 Raylings).
- **The faults from the third family playtest, with a simulated PlayStation 5 and its controller,** on this build: the buggy, helicopter, gunship and tank all drive and turn on the left stick; a pilot is inside the helicopter; holding Cross flies the jetpack; the left stick pressed in sprints (28 studs a second); Triangle repairs a gun (150 to 300 health) and Square rebuilds a wreck; Tecton evolves with the D-pad; a crewed gunship fires a pair of missiles; a gunship that is shot down falls burning. **Not a real PlayStation.**
- **Not tested:** real devices, several players at a wild place at once, sound, and whether 500 points is worth the walk.

## 2026-12-26 — Shields without a countdown, and guns at the power stations

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- **As a commander in Central City:** no countdown anywhere; the notice and the top bar speak of the power station from the first second. The computer's Tecton raided a town first and reached the city after about 100 seconds. It broke both guns, then the station about 40 seconds later. **Found there:** two machine guns were outranged by its rocks. One of them is a rocket launcher now.
- **As a lone Maelgrim put in front of Vent Works' station four seconds into the round:** the goal is BREAK THE POWER STATION at once, and both guns shoot at it (4 rockets and 19 bursts in the first few seconds).
- **Several players at once, in Studio:** Siege with three players (48 checks) and Rounds (56 checks), all passed on both maps. The first run of Siege failed at the repair button. That was the test's fault: it switched a shield off without breaking the station, and the button offers the station first.
- **Not tested:** a human kaiju that runs straight for a station, real devices, and sound.

### Version 32 published

- Place version 32, built from commit `87a84c90daa8`, 2026-12-26. Roblox's own server reports version 32 with 263 scripts, 16 station guns and the new round length. In the published place, opened in Studio, 563 pictures, meshes and sounds loaded with no failures and there were no script errors.
- The store description says 15 minutes in English and all ten translations.

## 2026-12-26 — Fourth family playtest (version 32)

- **People:** the owner and one of their children. One round, one against one; a tablet was used for at least part of it. Not observed, told afterwards.
- "You can't jump on tablet for some reason on the kaiju."
- The kaiju was at the city in "little to no time". Standing at the core and hitting it evolved it to the top.
- Asked for: a first stage in the towns, a rest between evolutions, bombs that throw the kaiju, vehicles with weight and wind, tanks that can be aimed and hit hard, and a top missile launcher that fires upwards.

## 2026-12-26 — Growing first, bomb throws, vehicle weight, tanks and the upright launcher

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- **Jump:** on a simulated iPad, PlayStation 5 and keyboard. About 40 studs up and 1.2 to 1.5 seconds in the air.
- **Growing:** a young kaiju's blows did nothing to a city building, station or core, and the dome said so. After the first evolution the notice was "NOW YOU CAN ATTACK A CITY", the meter said RESTING 59 and stayed at nothing, and pack energy went on.
- **The computer's Maelgrim in The Deep, against one commander at Vent Works:** left its lair at 30 seconds, wrecked an outpost from 84, had evolved and set off for the city by 108, and was fighting the station's guns at 144. One round.
- **Bomb throw:** a player's kaiju went about 45 studs up and 100 along, landed and walked on. The computer's kaiju went 43 up and 89 along.
- **Gunship:** about 73 studs a second, two seconds of glide, a small sway when hovering, and the server never put it back.
- **Siege tank:** four shots with a mouse landed within 0.6 studs of the point under the sights. On a simulated iPad it hit the kaiju.
- **Upright launcher:** four missiles a salvo, all of them down on the kaiju from above after about 3.2 seconds.
- **Several players at once, in Studio:** Siege with three players (52 checks) and Rounds (58 checks), all passed on both maps. Both tests now also check that a young kaiju does a city no harm. **Found there:** only the tests, which had sent a young kaiju at a city.
- **Not tested:** real devices, the helicopter and buggy by thumb, a person at a tier-3 launcher, sound, and whether any of it is more fun.

### Version 33 published

- Place version 33, built from commit `8ef2861de9e1`, 2026-12-26. Roblox's own server reports version 33 with 265 scripts. In the published place, opened in Studio, 2,763 things with pictures, meshes or sounds loaded with no failures, and there were no script errors.

## 2026-12-26 — Floored kaiju, new guns, buggies, wider streets and Total Destruction

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**.
- **Weak spots:** a broken chest or back put both a player's and the computer's kaiju on the ground for 2.7 seconds, and commanders were told.
- **Guns:** all twelve were built, upgraded and seen firing. On a simulated iPad a cannon was placed by touch and upgraded twice.
- **Total Destruction as the kaiju:** the vote changed the round, cities fell at their share, energy stayed at 402 while the rest of a city came down, and the camera stayed on the last city for about 13 seconds.
- **Total Destruction with three players:** the vote went 2 to 1. When a city fell only its commander was asked to move, 4.5 seconds later, with 300 points more. The second city's fall ended the round. Everybody was back on the deck 13.6 seconds later.
- **As a commander:** near a town the message was "IT IS STILL SMALL! EVERY HIT PAYS DOUBLE", a broken chest gave "KAIJU DOWN! HIT IT NOW!", and in a tank within 1,500 studs the goal card said "HUNT IT WHILE IT IS SMALL".
- **Found there:** a gunship would not steer on a touch screen or keyboard if its seat reached the device late. The game now reads the stick itself; the gunship then flew by touch.
- **Frame time:** in one fight in Central City, 39 frames a second before and about 50 with the blocking walls hidden. M5 MacBook, 1080p. Not a console or a tablet.
- **Found by the tests with several players, before anything was published:** no smash or charge could hurt any of the new guns, because the new models had lost the part an attack feels for. Each gun has one again; all four kinds were then hurt by both.
- **Several players at once, in Studio:** Siege with three players (52 checks) and Rounds (58 checks) on both maps. Rounds failed about one time in three at the weak spot because of the test: nobody steers the kaiju, so it had turned its back on the shooter. The shooter now goes to where it faces.
- **Weak spots during attacks:** a script aimed the blaster at the chest as drawn on the player's screen. While the kaiju attacked, 28 of 51 shots counted; with an allowance for the pose, 27 of 28. Aimed 22 studs to the side, 7 of 47 during attacks.
- **Not tested:** real devices, sound, a buggy off a steep crest, how long a young kaiju lasts against the cheaper upgrades, and whether any of it is more fun.

### Version 34 published

- Place version 34, built from commit `2186c6d65976`, 2026-12-26. Roblox's own server reports version 34 with 269 scripts. In the published place, opened in Studio, all 3,055 pictures, meshes and sounds loaded and there were no script errors.

### Version 35: building first, tougher guns

- **Guns against a young kaiju, solo in Studio:** Brontide's smash took 33 from a machine gun with 300 health, four times running. After its first evolution (Shockwave, which also strengthens the smash) it took 165.
- **The goal card:** a commander in a tank with three guns and a young kaiju 335 studs away was sent to hunt. An earlier build also sent one with two guns when none was free to take; that is closed, and covered by a test.
- **Several players at once, in Studio:** Rounds (58 checks) and Siege (52 checks) passed on both maps.
- **Published:** place version 35, built from commit `5731412f25c3`, 2026-12-26. Roblox's own server reports version 35 with 269 scripts. In the published place, opened in Studio, all 3,550 assets loaded and there were no script errors.
- **Not tested:** real devices, and whether 30% is the right number. No person has played it yet.

## 2026-12-26 — Moon test patch (switched off in the game)

- **Operator:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**. Branch `feat/moon-test`.
- **A full round against the computer**, as a commander who does nothing: the kaiju ate a camp and evolved in 86 seconds, crossed to the city in three leaps, broke its power station at about 140 and the core at 172. On the island and in The Deep an undefended core has fallen in 170 to 215 seconds.
- **The leap:** a player's went 315 studs, rose 105 and took 2.9 seconds. One aimed at a city went through the glass of its dome.
- **The cable:** caught the kaiju in the air and had it on the ground in 0.7 seconds; a charge tore it, both times tried.
- **The rover:** 27 to 30 studs up and 2.3 seconds in the air, parked and at full speed. First it only worked on flat ground: uphill, parked or on a 120 Hz screen the kick was lost. It is now covered by tests.
- **Gravity:** a commander hops 9.5 studs in a city with power and 21.7 without. After a moon round, an island round had normal gravity.
- **Broken glass:** a commander 136 studs from the hole was carried 114 studs to it and lost 1% health.
- **Cost:** the moon is built in 2.5 seconds at the start of a server. 60 frames a second in Moon Gardens on an M5 MacBook at a high setting. Not a tablet or a console.
- **Not tested:** real devices, several players at once, Total Destruction on the moon, and whether any of it is fun.

## 2026-12-27 — The Moon as a full level, enemies with eyes, and the redrawn screens

- **People:** the owner tried the moon test version once, on a PC. The play button could not be pressed (fixed). They approved the new look, and said the gunship's shots could not be seen.
- **Everything below:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**. Branch `feat/ui-restyle`.
- **A lone commander who does nothing, against the computer's kaiju,** one round on each map:

| Map | First evolution | Second | At the city | Core falls |
| --- | --- | --- | --- | --- |
| The Moon (Perigon) | 61 s | about 165 s | about 200 s | about 290 s |
| Storm Island (Tecton) | about 80 s | about 210 s | 200 to 215 s | about 365 s |
| The Deep (Maelgrim) | about 105 s | about 210 s | about 290 s | about 370 s |

- **A city's strength:** a kaiju that has evolved once and stands still in Deep Dig dies in about 36 seconds, 94% of it to guns. Left as it is.
- **The gunship's shots.** Before: on the player's device each shot was drawn to a point 4.5 studs from the muzzle, because it stopped at the pilot's own body. The damage always landed. After: a stream of bright rounds to the crosshair, checked on video. The free helicopter has no gun, and now says so.
- **On a simulated PlayStation 5, iPad and iPhone:** the lobby, the evolve screen, both sides' screens, the rover and the hopper. Real presses on the simulated controller worked. **Found there:** the message bar sat under the cards on an iPad and a phone, and the third form was too dark to read. Both fixed.
- **All four statues** stand in the lobby. Perigon's had been thrown away for want of a plinth.
- **Outside review** (Luna, extra high effort, read only): two findings, one cause. A leap could be aimed at the sky. Tried as an ordinary player looking up as far as the camera goes: 641 studs high and 1,174 along, where 780 is meant to be the most. Straight up, which only a cheat can ask for: 1,692. After the fix: 117 and 42 studs high.
- **Found while checking that:** leaps came down short of their ring, by 83 to 362 studs in four tries, because Roblox brakes a body in the air and brakes harder with fewer frames. After the fix, over open ground:

| Frames a second | Aimed | Went |
| --- | --- | --- |
| 60 | 200 | 190 |
| 59 | 400 | 385 |
| 23 | 200 | 193 |
| 23 | 400 | 393 |
| 24 | 600 | 583 |

- **Several players at once, in Studio:** Siege with three players (52 checks) and Rounds (58 checks) passed on Storm Island, on the build before the leap fix. **The Deep and the moon have not been through either yet.** Four tries ended before the game started: the windows opened too slowly on a busy Mac, the moon was still being built, and then Studio signed itself out (see [MULTIPLAYER_TESTING.md](MULTIPLAYER_TESTING.md)).
- **Waiting for the moon on a new server.** The four windows' server took 75 seconds to finish it, because it was always built last. The map people have voted for now goes ahead of the ones nobody wants: 38 seconds in the same test. One window alone, before the change: 44 seconds.
- **The guide's new pages, a commander's screen on the moon and the results screen** were looked at on a simulated iPad. Nothing cut off or covered.

## 2026-12-27 — New land, strikes, the grab, bigger kaiju that lock on, and favourites

- **People:** the owner and their children played version 35, the published one, and said that the kaiju are too soft and too small, that Tecton has nothing good against gunships, and that the maps "look pretty bad". Everything below answers that. **Nobody has played it yet.**
- **Everything below:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**. Branch `feat/ui-restyle`.
- **Frames a second, simulated devices, before the kaiju grew:**

| Device | Where | Frames a second |
| --- | --- | --- |
| iPad, 1080 by 810 | Azure Harbour in a night round | 60 |
| iPhone 7, low setting | Storm Island as the kaiju, and the moon | 60 |
| 1080p window, high setting | woods, and downtown | 36, and 39 |

  The Mac draws these, so they say that the screen's shape is no problem. They say nothing about a real iPad.
- **Lock-on:** Tecton's rocks held four gunships at once and followed them; Brontide's beam and thrown cars followed one. A pilot saw the warning.
- **The grab:** a commander was picked up by the computer's kaiju after about 6 seconds within its reach, pressed free, and was thrown. Cars, tanks, helicopters and lumps of building were thrown too.
- **Favourites.** A second minigun left the kaiju for its pack, took four young ones one after another in 5.5 seconds and went back to the kaiju. A rocket launcher left the kaiju for a Stormwing and brought it down with one salvo; with neither in view it took a Zapling. An upright launcher brought the flier down with the first of its salvo and hit the kaiju with the rest. Gunships and the flier went for each other.
- **Found on the way:** the first version of that minigun ate a whole pack in 3 seconds; it now does less to the young. Bullets from gunships and from guns with a player at them went straight through the pack, and always had: two gunships did no damage in 20 seconds. After the fix 8 of 9 shots landed, so their crews now aim a little wide at the young. That last change was not measured again.
- **A beaten commander:** health went from 4,000 to 4,480 of 8,000, energy by 30, the chain to three, and both big attacks were ready at once. One who had just come back paid nothing, and the card said so.
- **Reviews:** two fresh Claude Opus reviewers read the server and the client code, and Gemini 4 Neon looked at twelve screens. Found and fixed: a freed commander left inside a building, a grabbed one who could not wriggle with a panel open, skipping the opening shot also opening the map, star rocks paying the kaiju, and nine places where the screen was hard to read. Neon also said the icons come from several artists and look it. That is left for a later version.
- **Seen again after those fixes:** on the old build a commander freed at the corner of a downtown building sank 80 studs inside it for four seconds. On the new one they were freed at the same place into the open and landed in the street. On a simulated PS5: the lobby, the play menu, the gun bar, the results and a fully evolved kaiju at sunset, with controller symbols only, and the lock on two gunships and two tanks at once. On a simulated iPad: the kaiju's buttons, with no grey boxes.
- **Several players, on the build of `a946bbb`, one fresh Studio each:** Siege with three clients passed 52 of 52 and Rounds with two passed 58 of 58, on Storm Island, in The Deep and on The Moon. The first tries that day had failed because the Mac was busy; these ran with nothing else on it.
- **Not seen:** the lock with a real controller in a hand, a second player's view of bending rocks, the grab with somebody driving the vehicle that is taken, and whether any of it is more fun.
- **Published:** place version 36, built from commit `18548221cc46`, 2026-12-27. Roblox's own server reports version 36, and the published place holds none of the test tools. No person has played it yet.

## 2026-12-27 — Version 37: treasures, climbing, airbases, a working factory and a kaiju that runs

- **People:** the owner and their children played version 36 and said the kaiju are still far too soft, votes feel random, the results card has no way out, helicopters fly backwards, and it is not clear what the units are doing. Everything below answers that. **Nobody has played it yet.**
- **Everything below:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**. Branch `feat/ui-restyle`.
- **Seen working on Storm Island as a commander:** the first tank for free, the factory building an ordered gunship and putting its buyer in it, an upgrade, the rail gun from the crashed plane, the robot friend, climbing on the kaiju's back and letting go, being flung, and the respawn screen.
- **Seen working as the kaiju, on a simulated PlayStation 5:** the first goals, sprint, taking a treasure, evolving with the D-pad, rocks, the quake, calling the pack, switching its orders with the heading changing to match, and fighters flying past with the lock-on brackets on them.
- **Seen working elsewhere:** The Deep's helmet, sunken temple, trident and a dome filling with water; on the moon a dome letting its cars out into space, Perigon evolving, leaping and coming down on something from the middle of a leap. A simulated iPhone 7: both sides' screens, the treasure card, and the three buttons at the end of a round.
- **How hard the guns hit.** Tecton at level 2, with 17,110 health, stood still in the middle of Central City under a full set of city guns and jets. It lost about 7% in 36 seconds, and about 0.35% a second at the end. In version 36 a kaiju standing still in a city died in about 36 seconds on the moon. A kaiju that goes in, does damage and leaves should now live. The critic thought that far too easy for somebody playing alone, so the computer's cities now hit 1.7 times as hard as in that test (`SoloAiDamageScale`, 1.2 to 2). That works out at about 0.6% a second; it was not measured again. Against a human commander nothing changed: one free starter minigun takes about 0.13% a second off a young Tecton.
- **What it costs.** In a full fight the server's scripts take about 3% of one core. On the player's device they took about 190 milliseconds of every second on this Mac, and about 138 after the last clean-up, in as like a scene as could be made.
- **Reviews:** a fresh Claude Opus reviewer read the new code and found nine faults, all fixed: among them a commander who could be seated in a vehicle while in the kaiju's fist, and Space throwing people out of a vehicle after a swim.
- **Found on the way and fixed:** hints sent people to a blue stand that had been painted yellow; LOBBY left a second card up; the pack never came to a kaiju of the new size; and the phone's order buttons covered the middle of the screen.
- **A second game critic,** told nothing of the first one's opinion, gave it 7 out of 10 from the rules and 22 pictures, and named eight problems. What was done about each is in [DECISIONS.md](DECISIONS.md).
- **The early raid, watched and changed twice.** Three at once near a gun were dead in 8 seconds, two streets from anybody. Five, one a second, near the commander: about 14 seconds of fighting with one starter minigun. The first ones stopped to bite a parked buggy, or turned back at a corner because they had lost sight of the commander. After the fixes, in thirteen tries over all three maps, every one that was not shot first got to the commander or was still on its way.
- **Climbing, seen again:** the body holds on with an arm and its knees, the yellow spot is crystal from close by, and the goal card is out of the way.
- **Its own back:** an evolved Brontide's player had never seen the antlers, because the whole of the box round them faded. Now they stay.
- **Phone, simulated iPhone 7:** the bars for a gun no longer cover the commander's health, and the upgrade button says what it upgrades to.

## 2026-12-28 — Version 37, the night's additions

- **Everything below:** Studio on one Mac, driven by scripts and simulated input; **zero human testers**. Branch `feat/ui-restyle`.
- **Seen working as a commander:** being thrown and steering back on to the kaiju, standing up afterwards; ramming (thrown 315 m, `YOU FLEW 315m!`, the buggy wrecked, 244 health off the kaiju); a mine laid, spotted and trodden on (134 health, +60 points); KAIJU DOWN with the whole body gold; the flex taunt; THE BIG ONE with night, meteors and PACK ATTACK; the lobby's five discs.
- **Seen working as the kaiju:** RIP IT OUT!, the heart thrown and the city going down behind it; the roar with its wait on the button; a tower going over away from it, dust, and `CRUSHED: GUN`; the red ring round a mine; Tecton and Perigon on a simulated iPad and iPhone; two twists at once on The Moon.
- **The computer's kaiju runs.** In The Deep at 43% health: `IT IS RUNNING AWAY! CHASE IT!`. About 14 seconds later it was 1,289 m off with 64% and its bar said HEALING FAST. **Not yet seen:** somebody catching it.
- **The four cities of The Moon** and the opening shots of the maps were looked at one by one.
- **Six faults that only showed on a small screen, all fixed:** the evolve dial lay on GRAB CAR, the small goal covered ROAR, the small map covered BE A COMMANDER on the results, THROW showed a car while a heart was in the hand, the kaiju's own player was offered `Grab hold` of its own back on the results, and a marker could sit on ROAR.
- **What it costs.** 149 milliseconds of client script a second in a night fight in Central City with traffic, spread over many small things (138 in the scene measured before). About 2.5 ms of each picture at 60 a second on this Mac. Not measured on an iPad or a console.
- **A stall that was Studio's.** With three windows open, a dead commander once came back 50 seconds late. All windows share one file on disk, and it was locked just when the new body was due. Roblox's own servers have no such file. The test now waits 75 seconds.
- **A newcomer's first round as a commander, watched from the first second** (simulated iPad, Storm Island): 0:03 `CAPTURE YOUR FACTORY`, 0:32 `JUMP IN YOUR TANK`, 0:38 `TAKE 3 GUNS`, 1:04 `SHOOT ITS YOUNG!`, 1:17 `TREASURE AT THE OLD GUARDIAN`. One card and at most two named markers at any time, and no news before 1:04.
- **LAST STAND!** as the kaiju, on Storm Island, in The Deep and on The Moon, on a simulated iPhone and iPad: the stamp, the siren, the red marker on the first of those who are coming, tanks, gunships and fighters round the kaiju, a gunship's cable on its leg. 60 pictures a second. Client scripts `110` and server scripts `20` milliseconds a second in it. Five faults seen there and fixed: its second line lay on PACK on a phone, news lay under it, and the goal card went on sending the player to treasures and wild places.
- **LAST MINUTE! and the last blow:** the red clock, the stamp, `KAIJU DEFEATED!` with `YOU FINISHED IT WITH A RAM!` and `THE CITY GUNS FINISHED IT!`, and the same line on the results. On a television that line was the smallest on the card; it is now one of the largest.
- **Reviews:** two Gemini Neon reviewers found 28 faults in the night's code. Each was fixed, or left with a reason in the commit.
- **After half past one:** the opening shot of a kaiju's first round, Tecton and Brontide; the first round's few buttons; form three on a simulated iPad with the view further back; the LAST MINUTE! sunset; `THE CITIES HELD!` with the next round starting by itself and bringing the LOW GRAVITY it had promised; LAST STAND! in a round with one city, for its commander; the last heart torn out and thrown on The Moon; the new lobby from five places (60 pictures a second, worst 19 ms, 179 draw calls).
- **The four outposts beside the lairs** were looked at one by one, and two were run into. The first smash comes about seven seconds after setting off. Found there and fixed: the card said `Done!` for getting to the outpost instead of smashing it, and on The Moon the marker for the way out stood three hundred studs down in the rock, so its arrow pointed off the side of the screen.
- **Gun parts:** a crate was opened with `ForceCityHelp`, the points came and a gun went up a level. The words on the crate itself were not caught in a picture.
- **After the performance work** (nine changes, counted by hand by their author and not measured on a device): traffic, the small map, a treasure's ring and the health bars looked the same as before. An evolved Tecton smashing its way into Azure Harbour, simulated iPad on this Mac: 741 pictures, 16.7 ms on average, 95% under 18.9 ms, the worst one 69 ms, 514 draw calls.
- **Total Destruction in a NIGHT RAID,** simulated PlayStation 5: Central City went from 100% to 90% in the first few blows and its bar went down with it, with controller symbols only and nothing in the log. That was the look after two faults had been fixed there: the guns stayed half blind until a sixth of the city was gone, and a city was measured before the game knew how many there were.
- **Reviews of the last changes:** a fresh Claude Opus reviewer read everything merged after ten in the evening and found those two faults, and no others that a player would meet. Another read the 349 new or changed lines in ten languages and corrected 115 cells; in Japanese, German and Indonesian the kaiju's young had come out as human children. No Gemini reviewer could be started that night, so nobody but Claude has read this last part.
- **Several players, one fresh Studio each, on a locked Mac.** Siege with three clients in The Deep and on The Moon: 52 of 52, on `cc9397b`. Rounds with two on Storm Island, in The Deep and on The Moon: 59 of 59, and Siege on Storm Island: 52 of 52, on `22894bc`. The two builds differ only in how Total Destruction starts and in that one check. Rounds failed once before that: the city's new repair crews had put a wrecked gun up again before the test could look at the wreck. The crews now stand back for that one check.
- **After the fifth critic,** Studio on one Mac, scripts and simulated input, zero human testers. A newcomer's first minute as a commander on Storm Island: the card JUMP IN YOUR TANK, in a buggy after about five seconds, to the stand, GET IN, in the tank, and its first young to shoot at. A full ring held at 90% while the body rests, then emptied and set off a rampage of eight seconds with its sign. A strike and a bomb read `-900` and then `-1,800`. A power station cracked with its ring, ATTACKS READY and a step on the chain. The Moon before and after its new light. Maelgrim's opening shot, whose head was hidden for most of it: seen from the first moment now.
- **Not looked at:** the heal of a free rampage, bombs blown away by a slam on Storm Island, a climber shaken off from the kaiju's side, and evolving with a bomb on its back. Nobody has listened to the new sound levels.
- **Several players on a second computer** (Windows, screen locked), commit `18a6a31`: Rounds and Siege on all three maps, 59 of 59 and 52 of 52. Rounds on Storm Island failed one check the first time, "the kaiju is warned about it", while that player's window lay in the background and hardly drew, and passed the second time. The test asks again for three seconds now.
