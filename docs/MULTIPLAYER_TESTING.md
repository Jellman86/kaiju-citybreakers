# Three-player Studio regression

The harness in `src/server/Tests/MultiplayerDestructionRegression.luau` plays a short scripted game between three real Studio clients, two of which join late. It uses Roblox's own [`StudioTestService`](https://create.roblox.com/docs/reference/engine/classes/StudioTestService) and adds no package or cost.

## What it does and does not prove

It proves that the server's decisions, replication and role changes hold up between separate client processes. It is not a human playtest and says nothing about fun, comfort, frame rate on an iPad, or behaviour on a poor connection.

## Run it

1. Run `./scripts/check.sh` and open `build/KaijuCitybreakers.rbxlx` freshly in Studio. A place that has already been played in is not a clean start.
2. In Edit mode, run this with plugin-level permissions (the command bar, or Studio MCP `execute_luau` with a timeout of about 600 seconds):

```lua
local result = game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1, "KaijuLivingIslandV9")
print(game:GetService("HttpService"):JSONEncode(result))
```

The `1` is deliberate: the harness adds the other players itself, so that they really do join late. Four copies of the game on one Mac run well below full speed, so the siege step allows 90 seconds. The result is `{ passed, checks, ... }`, and a failure names the check that failed.

## What the 57 checks cover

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
| Two cities | With a third player there are two commanders, each with their own city. One core falls to Smashes without ending the round. |
| Evacuation | Only that city's commander is told to evacuate. They get catch-up points, see their choices, and land in the other city. |
| Repair | They can repair the second core once, and a second repair has to wait. |
| Leaving | The kaiju leaving ends the round and the remaining pair get a new one. Someone arriving in the countdown joins the round, and a kaiju who leaves the countdown is replaced. |

Not covered: driving and flying, manning a gun, the computer-run kaiju, Tecton, unit tactics and evolutions. Lune tests cover the decisions in `KaijuMind` and `UnitTactics`, not how they look in play.

If the first check fails with nothing after it, the Mac was too busy to open the second copy of the game in time. Close other work and run it again.

## Production safety

The test entry points return at once unless `RunService:IsStudio()` is true and `StudioTestService:GetTestArgs()` exactly matches the versioned name. Clients only submit observations; the server decides pass or fail. GitHub Actions lints and builds the harness but cannot run Studio. Record each run against its commit in [PLAYTESTS.md](PLAYTESTS.md).
