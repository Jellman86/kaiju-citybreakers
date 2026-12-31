# Three-player Studio regression

The harness in `src/server/Tests/MultiplayerDestructionRegression.luau` plays short scripted games between two to four real Studio clients. It runs in two halves, so a problem in one does not cost a run of the other. It uses Roblox's own [`StudioTestService`](https://create.roblox.com/docs/reference/engine/classes/StudioTestService) and adds no package or cost.

## Testing with a controller

Calling an `InputAction` with `:Fire()` skips Roblox's own controls, so it cannot show that they take a button away from the game. Use Studio's Controller Emulator instead:

1. In Edit, choose the PlayStation 5 in the device simulator, then press Play.
2. Open the Controller Emulator window. Close Explorer and Properties if they cut it off; clicks on a window that is cut off do nothing and give no warning.
3. Click its buttons and drag its sticks. The presses arrive as a real pad's do.

For touch, choose a device without a notch, such as an iPad. On a phone with one, simulated taps land beside the button.

## What it does and does not prove

It proves that the server's decisions, replication and role changes hold up between separate client processes. It is not a human playtest and says nothing about fun, comfort, frame rate on an iPad, or behaviour on a poor connection.

## Run it

1. Run `./scripts/check.sh` and open `build/KaijuCitybreakers.rbxlx` freshly in Studio. A place that has already been played in is not a clean start.
2. In Edit mode, run this with plugin-level permissions (the command bar, or Studio MCP `execute_luau` with a timeout of about 260 seconds):

```lua
-- Rounds, late joining, guns, factory, combat: about 2m20s.
local result = game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1, "KaijuLivingIslandV10Rounds")
-- Or, from another fresh window, losing a core, evacuating, repairing, leaving: about 3m15s.
-- local result = game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, "KaijuLivingIslandV10Siege")
print(game:GetService("HttpService"):JSONEncode(result))
```

Add `Deep` or `Moon` to either name, as in `KaijuLivingIslandV10SiegeDeep`, to play the same half in The Deep with Maelgrim or on the moon with Perigon.

Use a freshly opened window for each half: in one attempt, a second test started from the same window never launched its clients. Run them one after the other, because together they would open seven copies of Studio.

The `1` is deliberate: the harness adds the other player itself, so that they really do join late. Four copies of the game on one Mac run well below full speed, so the siege step allows 90 seconds. The result is `{ passed, checks, ... }`, and a failure names the check that failed.

## What the checks cover

Each run returns the list of checks it passed. The rounds half covers a solo start through to a new round, watching from the lobby, late joining and airstrikes. The siege half covers two cities, shields, evacuation, repair, leaving and coming back, and the kaiju draw.

| Part | Checks |
| --- | --- |
| Solo start | The first client loads, a round starts with them as the kaiju, and they start in the wilds. |
| Destruction | One Smash does the configured damage and repeated Smashes collapse the building. |
| Late join | The second client loads, spectates the running round, draws the city, and agrees with the first about what has collapsed. |
| Next round | Killing the kaiju ends the round. The next one has one kaiju and one commander, every building is rebuilt, and the role goes to the player who had not had it. |
| Roles | Each client has only its own controls and camera. A commander cannot Smash. |
| Combat | The blaster hurts the kaiju, a Smash defeats the commander, and the commander redeploys in their city. |
| Guns | Standing at a gun captures it, a commander can build one, a charge hits it once, and a destroyed gun clears away. |
| Factory | A factory nobody holds sells nothing. A captured one opens the shop, sells a scout, refuses the wrong tier and the kaiju, and takes a strike order. |
| Weak spots | One aimed shot at the chest does more than a plain hit. |
| New round | Guns, factories and orders from the last round are gone. |
| Two cities | With three players there are two commanders, each with their own city. A core turns Smashes away until its power station has been broken; then it falls without ending the round. |
| Evacuation | Only that city's commander is told to evacuate. They get catch-up points, see their choices, and land in the other city. |
| Repair | They can repair the second core once, and a second repair has to wait. |
| Coming back | A commander who leaves while they are down and rejoins has what they left with and still waits out their time. |
| Leaving | The kaiju leaving ends the round and the remaining pair get a new one. Someone arriving in the countdown joins the round, and a kaiju who leaves the countdown is replaced. |

Not covered: driving and flying, manning a gun, the computer-run kaiju, Tecton, unit tactics and evolutions. Standalone Lune suites under `tests/lune/`, run by every `./scripts/check.sh`, cover the pure rules in `AirstrikeRules`, `BroodContract`, `CityDraft`, `CoreShield`, `GuideRules`, `KaijuMind`, `MissileFlight`, `SoloTuning`, `TextFit`, `UnitTactics` and the server's check on drivers, not how they look in play.

If the first check fails with nothing after it, the Mac was too busy to open the game in time. Close other work and run it again.

If Rounds or Siege fails at the strike warning, the game was drawing no pictures. That happens on a locked Mac, and on a Windows PC whose monitor has gone to sleep; Windows itself does not say so. Count `RenderStepped` for a second in Studio before starting: it must not be nought. On Windows one small movement of the mouse wakes the monitor, and a `SetThreadExecutionState` request keeps it awake for as long as the suites run.

**Studio can sign itself out.** It renews its sign-in when a window opens, if the last renewal is about 14 minutes old. Two windows that do so in the same second trip over each other: Roblox refuses the second one, which then wipes the saved sign-in for all of them. This happened on 2026-12-27 at 01:34. Every window after that stops at the sign-in page, and only the owner can sign in again. Start a run within ten minutes of the last renewal. The newest `Saving ... oauth2RefreshToken` line in `~/Library/Logs/Roblox` says when that was; opening Studio once after it has run out renews it.

## Production safety

The test entry points return at once unless `RunService:IsStudio()` is true and `StudioTestService:GetTestArgs()` exactly matches one of the versioned names. Clients only submit observations; the server decides pass or fail. GitHub Actions lints and builds the harness but cannot run Studio. Record each run against its commit in [PLAYTESTS.md](PLAYTESTS.md).
