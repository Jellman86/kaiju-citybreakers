# Release process

Production is place `137103245194702` in universe `10609698937`. Rojo-managed Luau and the two captured models in `src/world/` remain the source of truth; generated place files are disposable release artifacts and stay out of Git.

Rojo documents `rojo build -o build.rbxlx` as the supported way to assemble a complete place file from a project. It separately describes live sync as the faster active-iteration workflow. This project therefore uses live sync for development and a clean, exact-commit build artifact for production publishing:

- [Rojo: Building Your Place](https://rojo.space/docs/v7/getting-started/new-game/#building-your-place)
- [Rojo project place restrictions](https://rojo.space/docs/v7/project-format/)

## Release gate

1. Confirm the intended commit is on `main`, equals `origin/main`, has passing public CI, and has applicable playtest evidence.
2. Run `./scripts/prepare-release.sh`. It refuses dirty or unpushed source, runs the complete check suite, and emits a commit-labelled `.rbxlx` plus SHA-256 digest under ignored `build/`.
3. Open that exact `.rbxlx` in Studio without connecting Rojo. Run one server/client Play test and verify the smoke checks below.
4. Use **File → Publish to Roblox As… → Kaiju Citybreakers → existing Kaiju Citybreakers → Overwrite**. Never add a new place during this flow.
5. Require Studio's explicit success result and record the destination place ID from the Studio publish log.
6. Leave any existing Roblox session, join a fresh production server, and repeat the smoke checks. A Studio-only pass is not evidence that production received the artifact.
7. Open Creator Hub's **Monitoring → Error Report**, filter to the production place and latest version, and verify that the fresh session introduced no bootstrap error.
8. Record source commit, artifact name, place version if shown, device, result, and follow-up in `docs/PLAYTESTS.md`.

Do not use **Publish to Roblox** from a live Rojo-synced editing session as the production release path. That path can appear successful while the live place does not contain the source-controlled bootstrap. The built artifact is the deployable unit and the Git commit is its rollback identity.

## Smoke checks

- The city exists; the player does not spawn on the template baseplate alone.
- The player becomes Brontide rather than retaining the default avatar.
- Brontide is grounded at `KaijuSpawn` with no continuing downward velocity.
- The gameplay view has no temporary title, instruction, or round-timer overlay; the current action controls appear inside the device safe area.
- Camera, movement, Beam, Charge, and Smash work on the test device; Beam visibly begins at Brontide's mouth and follows the aimed direction.
- At least one registered building progresses through its authored destruction states.
- Studio/server output has no bootstrap error and includes the world, server, and client startup markers.
- Creator Hub's Error Report has no new server or client bootstrap error for the published version.

If any check fails, stop testing that version. Use Creator Hub place version history to restore the last known-good version, then diagnose from a clean artifact before publishing again.

## How it is doing

The published game counts by itself how far each player gets and how each round went, through Roblox's own free analytics (`JourneyService`). Nothing is sent from Studio, nothing goes anywhere but Roblox, and the first numbers show about a day after a version is published. On [create.roblox.com](https://create.roblox.com/) open the game, then **Analytics**:

- **Onboarding funnel:** how many joined, chose a side, started a round, did something that counts, finished it, and started and finished a second one. Mend the step where most people stop.
- **Custom events → `RoundPlayed`:** its value is the length of the round in seconds, and it can be split by map and mode, by kaiju, and by who won.
- **Custom events → `AirbaseTaken`, `PlaneFlown`, `NestWoken`, `NestBroken`** (from version 38)**:** how often a player did each, split by map. The value of `PlaneFlown` is how many seconds they were up. Against the number of rounds this shows whether anybody bothers with these places.

## Who can play it

Checked on 2026-12-24, and read again the same day when Roblox's rating page changed. The steps are the same. The published game is open to players whose age Roblox has checked as 16 or over, and to the owner's Trusted Friends. Players of 9 to 15, the audience this game is designed for, cannot find or join it otherwise.

- **Testers under 16:** become Trusted Friends with them on Roblox. They can also be invited with **File → Invite early testers** in Studio, up to ten people. Under-9s need a parent's approval.
- **Everyone from 9 up:** verify the owner's account with government ID, switch on 2-step verification, complete the content questionnaire ([drafted answers](CONTENT_RATING.md)), and either pay a refundable 1,000 Robux per game or hold Roblox Plus or Premium for two months. The game must then pass Roblox's evaluation, which needs 100 unique plays by highly engaged, age-checked players of 16 and over within 60 days.

Read again on 2026-12-26: a "highly engaged" player is judged on the age of their account, their time in this game and a purchase anywhere on Roblox in the last 60 days. Progress shows under **Publish Settings → Manage Audience**, and the fee is paid under **Audience → Reach**. The fee comes back 90 days after the game qualifies, or 90 days after paying if it never does, unless the game is removed for breaking the rules. Ads Manager has a campaign goal, **Roblox Kids and Select**, that shows the game only to players who count.

The fee, the subscription and the questionnaire are the owner's decisions. Nothing here pays for or answers them.

- [Roblox: Publish games and places](https://create.roblox.com/docs/en-us/production/publishing/publish-games-and-places)
- [Roblox: Kids and Select](https://create.roblox.com/docs/en-us/production/publishing/kids-and-select)
