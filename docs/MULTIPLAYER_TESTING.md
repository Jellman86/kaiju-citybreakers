# Two-player Studio regression

The harness in `src/server/Tests/MultiplayerDestructionRegression.luau` plays a short scripted game between two real Studio clients, one of which joins late. It uses Roblox's own [`StudioTestService`](https://create.roblox.com/docs/reference/engine/classes/StudioTestService) and adds no package or cost.

## What it does and does not prove

It proves that the server's decisions, replication and role changes hold up between separate client processes. It is not a human playtest and says nothing about fun, comfort, frame rate on an iPad, or behaviour on a poor connection.

## Run it

1. Run `./scripts/check.sh` and open `build/KaijuCitybreakers.rbxlx` freshly in Studio. A place that has already been played in is not a clean start.
2. In Edit mode, run this with plugin-level permissions (the command bar, or Studio MCP `execute_luau` with a timeout of about 420 seconds):

```lua
local result = game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(1, "KaijuLivingIslandV6")
print(game:GetService("HttpService"):JSONEncode(result))
```

The `1` is deliberate: the harness adds the second player itself, so that one of them really does join late. The result is `{ passed, checks, ... }`, and a failure names the check that failed.

## What the 25 checks cover

| Part | Checks |
| --- | --- |
| Solo start | The first client loads, a round starts with them as the kaiju, and they start in the wilds. |
| Destruction | One Smash does the configured damage and repeated Smashes collapse the building. |
| Late join | The second client loads, spectates the running round, draws the city, and agrees with the first about what has collapsed. |
| Next round | Killing the kaiju ends the round. The next one has one kaiju and one commander, every building is rebuilt, and the role goes to the player who had not had it. |
| Roles | Each client has only its own controls and camera. A commander cannot Smash. |
| Combat | The blaster hurts the kaiju, a Smash defeats the commander, and the commander redeploys in their city. |
| Leaving | The kaiju leaving ends the round and the remaining player gets a solo kaiju round. |

Not covered: vehicles, manned and placed guns, the computer-run Brontide, factories, evacuation, repairs and evolutions.

## Production safety

The test entry points return at once unless `RunService:IsStudio()` is true and `StudioTestService:GetTestArgs()` exactly matches the versioned name. Clients only submit observations; the server decides pass or fail. GitHub Actions lints and builds the harness but cannot run Studio. Record each run against its commit in [PLAYTESTS.md](PLAYTESTS.md).
