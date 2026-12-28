# Studio test kit

A way to drive the game in Studio without playing it by hand. It goes into a **test copy** of the place and never into a build that is published.

```bash
./scripts/check.sh
python3 tools/testkit/kit.py build/KaijuCitybreakers.rbxlx tools/testkit/TestKit.luau build/Test.rbxlx
```

Open `build/Test.rbxlx` in Studio and press Play. It was last built this way from version 41. `kit.py` finds its places in the scripts by their text and stops if one has changed, so after a change to `src/server/init.server.luau` it may need mending.

## On the client

```lua
_G.T = require(game.ReplicatedStorage:WaitForChild("TestKit"))
_G.T.kind("Gamepad") -- or "Touch", or nil for what is really plugged in
_G.T.go({ map = "moon", mode = "cores", side = "Kaiju", kaiju = "perigon" }) -- straight into a round
-- maps: island, deep, moon; modes: cores, ruin; side = "Commander" takes a city
_G.T.errs() -- every script error so far
_G.T.audit() -- text that is cut off, off the screen, too small or overlapping
_G.T.at("PLAY") -- where to click for the button that says so
```

The rest (`look`, `side`, `orbit`, `fly`, `clean`, `stage`) is for pictures and the trailer.

## On the server

`kit.py` puts `BindableFunction`s in `ServerStorage` that call the running services by the name of a method: `CityTest`, `RuinTest`, `GunTest`, `EconomyTest`, `FactoryTest`, `TransportTest`, `CombatTest`, `WeakTest`, `PowerTest`, `StrikeTest`, `FightTest` and `RampageTest`. A few do one job: `Drive` (a player in a vehicle), `Squad` (units at a place), `EvolveTest`, `BroodTest`, `AirTest` (airbases, planes and nests) and `AiTest` (what the computer's kaiju is thinking).

Every hit on a player with more than 400 health is counted on `ServerStorage` in attributes named `hurt_…`, which shows what is doing the damage.
