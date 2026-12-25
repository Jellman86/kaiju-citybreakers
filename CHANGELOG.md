# Changelog

All notable player-facing, developer-facing, security, asset, and production-pipeline changes are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/2.0.0/). Releases use [Semantic Versioning](https://semver.org/); while the game is experimental, versions remain below `1.0.0`.

## [Unreleased]

### Added

- **The kaiju sends commanders flying.** Knocked out by a smash, charge, beam, thunderclap, whirlpool, boulder, quake, or by being walked into, a commander goes limp in one piece and is thrown 90 to 280 metres, down the clearest street. The camera follows, the metres count up, and the card says how far they flew and whether it is their best yet. The body then goes in a puff. Anything smaller still knocks a commander apart where they stand.
- A big hit that does not finish a commander throws them a short way, tumbling, and they get back up.
- When the kaiju wrecks a gun or vehicle with somebody in it, they are thrown clear of it.
- **The game speaks eleven languages:** English, Spanish, Portuguese, French, German, Italian, Polish, Turkish, Indonesian, Japanese and Korean, following the player's Roblox language. The words are in `src/localization/strings.csv` and [docs/LOCALISATION.md](docs/LOCALISATION.md) says how to add to them. No native speaker has checked them yet.
- Translations are often longer than the English. `LocaleFit` measures the translated words and makes them smaller where they would be cut off, on phones above all.
- Every check now also runs the unit tests and compiles every script the way Roblox does (`scripts/check-tests.sh`). One test asks the guide, the tutorial and the briefing for everything they can say, and fails if any of it has no translation.

### Fixed

- The gun sights stayed on screen while a commander was down.
- With a keyboard, the left and right arrow keys turned the camera and did not move the choice in the play menu or turn the page in the tutorial.
- The repair button lay over the top of FIRE on a small phone.
- The shop said an attack sub can be flown.
- **A good shot at the glowing spot of a walking kaiju could count as a plain hit,** because the kaiju had moved on by the time the server looked. The server now allows for that, by as much as the kaiju is moving. Standing still, the spot itself has to be hit.
- **From the full review before version 30:**
  - Leaving a battle and coming straight back gave a commander new points, stronger guns and no wait after being knocked down. They now get back what they left with, and any wait goes on.
  - A changed client could drive a slow tank faster than any kaiju runs, by sending many small steps. The server now counts every one of them.
  - Hand rockets and bomber strikes did not anger the kaiju's pack, and hand rockets never made the computer's kaiju turn on whoever fired them.
  - The computer's kaiju could see, and shoot at, somebody behind a hill.
  - Mineral Hide did nothing against rifles, and a smash did not get Skybreaker Pulse's double damage to vehicles.
  - In a small game a repair, or Titan Fortress's own shield, gave back more than twice what it does in a full one.
  - Free buggies, helicopters and submarines did not get the tougher armour that Azure Harbour and Lantern Bay promise.
  - Somebody who asked to be the kaiju could be given a city they had picked in an earlier game, ahead of a player who wanted it now.
  - One player in the lobby could keep everybody else waiting for a full minute before each round. Forty seconds is now the most.
  - Dying in the last moments of a round put YOU ARE DOWN over the results.
  - The kaiju was not told why its long-range attacks did nothing to a shielded core.
  - From far away, Arc Power Plant's core was a grey cylinder and not its own landmark.
  - In other languages: long Japanese text was far smaller than it had to be, a chooser title could go back to being cut off, and the letters could stop being fitted altogether. 208 translations were corrected.

- **On a phone, the gold label for your next job could be missing** when the edge of the screen was full. It now comes in from the edge until there is room, and so does the one for the kaiju.
- On a phone: the settings drawer ran off the bottom, a long ability name broke into two lines, BEAM covered the map, the pack's button did not say what it was for, prompts did not say they were buttons, and labels lay on the thumbstick.
- **A round could be over about a minute after it began.** With one commander there is one core, the kaiju could reach it in about 40 seconds, and it broke in 24. Cores now start behind a shield and take more in small games. See Added.
- **Commanders could snipe the kaiju for ever from out of its reach.** The computer's kaiju only noticed them within 95 studs. It now turns on whoever keeps hitting it from up to 370. See Added.
- The computer's kaiju took every rifle or rocket hit for a hit on a glowing spot, and kept guarding spots nobody was aiming at.
- Somebody who left in the middle of a round, or put the device down, could keep everybody else waiting for a kaiju that never moved.
- A commander could come back from being knocked down right under the kaiju. They now return away from it.
- Copy: the same gun had two names, "2 of yours is ready", a tutorial that promised a helicopter on the sea floor, button names in lower case in the middle of a sentence, and a briefing that said losing your own city loses the round.
- **The first player into a new server waited about 28 seconds** under an empty sky while the land was built. Players now stand in the lobby within seconds and the maps are built behind it. A round waits only for a map somebody voted for, and the card says so.
- **On touch and gamepad every spawn could face the wrong way.** Roblox's camera turned to a direction of its own just after ours was set. The view is now held for the first moments, so a kaiju starts out looking at its way out.
- **From a review of The Deep:**
  - If the draw had to be done again while The Deep was still being built, a round could start on the unfinished map.
  - The rogue robot was put on the map of the round before, so changing map left it alone on the other one.
  - The screw of a submarine swung round its tail instead of turning on its shaft.
  - Aiming Maelgrim's whirlpool at open water put it in mid-water instead of on the sea bed, and it went on pulling after Maelgrim had fallen.
  - Somebody in the lobby was flown to the other map for the end of a battle, and saw labels pointing 19 kilometres away.
  - The map could raise errors when the round changed maps while it was still being drawn.
- Labels pointing at places could slide under the goal card, the map and the units button. They now make way for them, and point up at a kaiju that towers over the view.
- Somebody sitting in the lobby was flown to the last core when a battle ended. Only people who fought in it or were watching it are now.
- The laser pointer's messages stayed on the screen in vehicles and in guns, where it cannot be used. The label for your units touched the edges of its box on a controller.
- **From the second family playtest (version 27):**
  - The cargo ship in Azure Harbour lay on the beach: the quay was laid out facing inland.
  - Steep cliffs could show daylight under their crust where two tiles of ground met, and the quarry's outer edge was a sheer drop where a mountain ran into it.
  - The kaiju and players could walk off the island into the sea, or drop through the ground before it had loaded. The boundary follows the coast, streaming waits for the ground, and `FallGuard` puts back anything that still falls.
  - A commander who was down could buy units, and the repair button stayed up. Both now need somebody standing.
  - The kaiju could use the shops, prompts and guns of the commanders.
  - Vehicles moved in steps when the frame rate dropped. The driver's own device now moves them every frame (`VehicleDrive`) and the server checks each step.
  - Buggy wheels turn and steer, and parked and driven vehicles stand on the ground instead of in it.
  - Upgrades happened but could not be seen. See Added.
  - Walking onto the commanders' pad while the title card was still closing did nothing until the player stepped off and on again.
  - Brontide's pulse no longer spends its lightning on empty parked vehicles.
  - Progress bars came and went. Health, capture, fuel and charge now share one bar (`Bar`). A commander always sees their own health, or that of the vehicle or gun they are in. Your own units always show a bar, and anything else shows one for five seconds after it is hurt.
  - Labels pointing at places covered each other, the sights and the buttons. `MarkerLayer` lays them all out together and shows at most six, or four on a phone.
  - Building signs such as "TEMP FACTORY CAPTURE" and "CORE" could be read through walls, and Roblox's player list covered the settings button and the map.
- **From a review before the family playtest:**
  - The hand rocket said "Follows your sights" and never did. It now steers to the crosshair for as long as it flies.
  - The vehicle station counted tanks still being built, or with somebody in them, as free. GET IN could then do nothing, or buy a second one without saying so. It now offers only what can be climbed into, and never spends points under a GET IN label.
  - A gunship flown by hand could leave through the sea wall.
  - Circle closes Settings and the map, and both say so. One panel opens at a time. The PlayStation touchpad opened Settings and at the same moment made Roblox highlight a random button. WATCH THE BATTLE had no controller button.
  - D-pad down meant both "units: attack" and "repair core". Repair is now D-pad left.
  - A smash, charge or thunderclap in the middle of Brontide's beam broke its pose and let it run. Nothing else starts until the beam is over.
  - A commander who was down when their city fell saw a choice of new city that did nothing. It now works, and they come back there.
  - When a round ended while a commander was down, two cameras fought over the view.
  - The Overbeam upgrade reached 30% further than it was drawn.
  - "Play as kaiju" in Settings needed two presses after a pad had changed it.
  - Capture rings are redrawn 15 times a second instead of every frame.
- Somebody who arrived during a round had to watch until it ended, up to seven minutes. Walking onto the commanders' pad now drops them into a city that the computer was running, with points for the time they missed, while there are fewer than four commanders.
- With two or more players, walking onto a pad during the countdown did nothing until the round after. A player drawn as the kaiju who walks onto the commanders' pad now swaps with somebody, and a round nobody wanted to be the kaiju for changes when somebody does. The pads and the lobby card say what they will do.
- The beam's burn marks hung in front of balconies as solid orange discs. They are smaller and see-through.
- **From the first console playtest.** Missiles were bullets with smoke: they now launch, arc, steer after their target and can be dodged (`MissileFlight`). The kaiju's beam left the chest and ignored the sights: it now goes to the crosshair (`BeamAim`). Units and capture rings from one round could stay into the next.
- Tanks could stop inside one another, because overtaking a parked tank drove through it. No step now takes a tank into another, and tanks that stopped too close shuffle apart. In Studio the closest pair went from 5.4 studs to 17.6 (a tank is 17 wide).
- On a controller or a touch screen, Roblox's own camera took over in vehicles: it dropped to the seat, hid the sights behind the vehicle and turned by itself against the driver's steering. Every device now keeps the game's camera.
- Parked vehicles in villages overlapped, and small villages had too many of them.
- START NOW and Settings had no controller button, and the control hints stayed hidden after a panel was closed.
- The glowing core of Central City showed flat slabs of light from the air. Brontide's back turned plain white in the sun and in the light of its own beam.
- On a phone, the card before a round covered the pads it tells players to walk to, and prompts covered the crosshair.
- The health bars and messages over a commander's own units never showed, because Roblox throws away a folder in PlayerGui when a character spawns.
- A badly hurt tank stopped at the edge of its city instead of driving into the factory yard, so it was never repaired. A siege tank could turn back towards the kaiju just inside the distance that made it run away.
- When a commander left, the computer could take over a city that another commander had moved into. A commander who moves into a city the computer runs now gets its factory.
- The goal card never noticed Brontide's beam, told commanders to buy units when the factory had no room, told people in an unarmed vehicle to shoot, and could flip between two goals at the edge of a distance.
- The repair button lay over Settings, the shop and the map. A core outside the round could go on glowing until the rest of the island had loaded. A touch player's kaiju could start zoomed in.
- A round everybody had left kept running, a kaiju who left while characters were loading was replaced by the computer, and a core that fell in the last quarter of a second did not count.
- The computer switched on guns and factories in cities that were not in the round, and did nothing for a city whose commander had left. It now defends the cities in play and takes over an abandoned one.
- A commander could capture guns in somebody else's city, from the ground below a rooftop as well. Only the city's own commander can now, and has to be level with the gun.
- Nothing could hurt the rogue robot. Smash, charge, beam, quake, the blaster and manned guns now do.
- Evolutions that promise more damage to vehicles or buildings only changed one attack each. They now apply to every attack their card names.
- Holding fire or climb stopped as soon as a finger or trigger moved. Clicks on a panel also fired the weapon behind it.
- Forests, map markers and rotor sounds that were no longer needed were never cleaned up.
- The computer's kaiju could search most of the island for a path to a place in deep water. A helicopter could leave the map.
- The computer's kaiju ignored groups of tanks that were killing it, and could not catch one when it tried, because a tank reverses faster than it walked. Losing health quickly now draws it to the units shooting it. It runs straight at them, charges more often and no longer retreats from tanks that would only follow.
- Damage from a tank nobody was driving was blamed on whichever tank its owner was driving. The kaiju now blames the tank that fired.
- Weak spots lost their damage count at random, so breaking one took a different number of hits every time, and often never happened. The count sat in a table with weak keys, and Luau may drop an Instance from such a table while it is still in the world. The computer's kaiju kept its record of who had fired at it in the same kind of table. In Studio, both of Tecton's spots now break on the 14th hit, as the numbers say.
- Tecton's chest target was centred behind its jaw, so about a third of well-aimed shots counted. It now covers the crack that shows below the jaw, and 14 of 15 did.
- Some containers on the harbour quay hung in mid-air.
- The factory marker on the map stood up to 300 studs from the factory. It now points at the place where you capture it.
- Tanks spent most of a fight driving to a better corner. One that has a clear shot now stops and fires, moves off only when it is being hit, and pulls out round a parked tank instead of queueing behind it. In one Studio fight the first tank fired at its full rate until it was destroyed; before, one tank fired 8 shots in 40 seconds and another none.
- Scouts flew straight over the kaiju to reach their place on its far side. They now follow the edge of a circle outside the range at which the computer's kaiju fires at them.
- Brontide's arms had stopped moving when it attacked, because the animator looked for parts the rebuilt body no longer had. `KaijuPoser` replaces `SmashAnimator` and drives both kaiju's smash, charge, beam, quake and roar, for every player watching.
- Guns could be built on top of a parked helicopter, and a refused spot gave no reason. The preview and the server now share `TurretPlacementRules`, and the preview says what is wrong.
- Every minigun lay on its back with its barrels pointing at the ground, and its capture area stood on edge. Guns a commander built faced to one side. All four kinds now stand upright and face forward.
- A gun in hand could not be put away from the keyboard, because Roblox keeps Escape for its own menu. `X`, right-click or the same number key now cancels, and a click places it instead of firing the blaster. Gamepads step through the guns with D-pad right.
- Hopping on and off a gun gave a three-second shield every time. Only being blown out does now (`SafeDescent`).
- Leaving a helicopter could put the pilot inside a wall.
- The core repair button looked ready when the server would refuse it. It now says when to get closer, wait, or earn more points.
- Mineral Hide did not reduce damage from tanks and helicopters as its card says. Tank shots fired by a commander now earn points and count toward their results, and destroying a tank gives the kaiju Bio-Energy.
- Charge did nothing to the hero tower. Guns could be manned outside an active round. The gun perk and manual fire did not stack.
- On a phone, off-screen markers slid under the Bio-Energy bar.
- The crosshair was drawn 58 pixels below the point shots actually went to, on every device. It now shares the camera viewport's origin.
- Touch and gamepad cameras started far too close to the kaiju, helicopter and vehicles, because the minimum zoom was set before the maximum and clamped. They now start at the same distance as mouse players.
- On touch, the view from a manned gun hung from the moving muzzle and swung off-centre; it now sits on a fixed point above the gun.
- Attack buttons no longer appear in the lobby, where they did nothing.
- A lone player who picks Commander is told the computer plays the kaiju, instead of seeing a dice roll for their own name.

### Changed

- **The kaiju's pack goes for whoever hurts the kaiju,** from up to 840 studs away for a few seconds, and spreads out instead of all biting the same target.
- **The goal card knows how far away you are.** A commander across the map while the core is being hit is told to get back to it, not to aim. A kaiju at a shielded core is told to smash buildings until the shield drops.
- One word for one thing in every message: machine gun, glowing spots, pack, round, guard and attack.
- **Sounds that fit what they play for.** Footsteps, roars, guns, rockets, crashes, thunder, buildings coming down, sirens and hatchlings use new recordings, started where the sound begins and evened out for loudness. Tecton has a roar of its own. Ground vehicles have an engine that revs with speed, bombs whistle as they fall, and birds can be heard leaving the trees.
- **The lobby is somewhere to stay.** Nobody has to play. It is now one wide deck with seats, plants, viewing scopes and a big screen that shows the battle live. The two pads for the two sides are gone.
- **Choosing a game takes three short steps** on the PLAY pad: vote for a map, then kaiju or commander, then which kaiju. Votes and names are shown while they come in. The kaiju is drawn from everybody who asked to be one, and whoever has waited longest goes first.
- **Mountains look like mountains:** long ridges with passes and spurs instead of flat-topped blocks, with grey cliffs, dark rock on Storm Peak and snow only on the highest tops.
- **A gunship can be shot down.** The kaiju can aim nearly straight up and down, and two direct hits from a beam or a rock destroy any aircraft. In return a gunship does 2.6 times the damage it did.
- **The large cannon lobs a shell** in an arc that bursts over an area. Its barrel lifts to match.
- **Tecton throws a barrage of rocks** where Brontide has a beam, and its quake is the second special move.
- **Three guns in a city instead of six,** so a commander's own guns matter. Cities run by the computer start with better ones.
- **More warning:** a city sees the kaiju from 640 studs and sounds an alarm when it is coming your way.
- **Commanders aim over the shoulder** on every device. Holding L2, LT or the right mouse button moves the camera in, narrows the view and slows the stick.
- **Buying means going there.** Units and weapons are sold at a console beside the factory and vehicles at a station next to it, instead of from a button anywhere on the island. The station puts the player straight into a vehicle, and one button gets them out.
- **Controls shown are the controls in hand.** PlayStation, Xbox, keyboard and touch each see their own buttons and nothing else, with a D-pad diagram on controllers and larger text on a television. Attacks and vehicles use Roblox's Input Action System.
- A fallen commander waits 15 seconds, and 5 more each time up to 30, instead of coming back at once.
- The kaiju's beam has weight: it charges, kicks, scorches what it crosses and shakes the camera.
- **Playing alone:** the round starts after 25 seconds or on START NOW, and the computer gets a little easier after each loss and a little harder after each win. A lone kaiju meets half-strength cities at first, which reach full strength after two and a half minutes, and heals slowly when nothing is hitting it. A lone commander gets a head start of up to 48 seconds. The numbers are provisional (`SoloTuning`).
- **Plainer words:** every line a player reads was rewritten in short everyday English for about ages 9 to 15, with one name for each thing: core, factory, gun, unit, points, energy, glowing spots.
- The bar at the top of the screen is now two gauges, for the cores and for the kaiju's health.
- The kaiju starts facing a city that is in the round, and the core of a city that is not has stopped glowing.
- **Balance:** a kaiju has 4,200 health and 800 more for each extra city (was 2,400 and 450), a weak spot breaks after 3.5% of it, and the computer's kaiju turns on tanks and guns that are hurting it more readily before it settles on a core.
- **Playing the kaiju alone:** three cities instead of two, and computer-run cities field more tanks, count their scout separately, and do 1.35 times damage instead of 0.65.
- Containers are modelled in Blender, with ribs, doors and lock bars, instead of being plain boxes.
- Phone and iPad HUD: panels shrink on short screens (`HudScale`), the Bio-Energy bar and evolution cards move clear of the thumbs, helicopter buttons no longer overlap, the tactical map's side column keeps a readable width, and the core repair button only appears when there is something to repair. Checked in the Device Simulator (iPad 9th generation, Galaxy A06), not on a physical device.
- `assets/ASSET_REGISTER.md` now lists every generated mesh and audio asset used by the living island.

### Added

- **A shield over every core until PREPARE turns into FIGHT,** 75 seconds in. A blue dome shows it, a clock counts it down for both sides, and it lights up and rings when a blow bounces off (`CoreShield`, `CoreShieldController`).
- **Cores are tougher in small games:** one core feels 40% of each blow, two 60%, three 80% and four all of it. Cities run by the computer are unchanged.
- **Commanders choose their city** in the lobby, from pictures of each one with what its core does for the team. Two who want the same city are drawn for it, and the other gets one of their own (`CityDraft`). A commander who is down can choose which of the standing cities to come back in.
- **"IT SEES YOU! MOVE!"** The computer's kaiju calls out whoever keeps hitting it from far away: it turns and roars, they get a warning and a red ring that closes in, and about two seconds later its beam or rocks land where they stood. Its aim follows slower than a commander walks, so moving is enough.
- **Leave the battle** from Settings without leaving the game, and a warning, then a trip back to the lobby, for somebody who has stopped playing (`PresenceController`).
- **A landmark at the heart of every city:** a reactor with steaming cooling towers, a sail tower, a shield pylon, a pearl, a forge, a giant lantern and a sea fort.
- Messages when a teammate's city is attacked or falls, and for the last minute of a round.
- **The Deep, a second map at the bottom of the sea.** Four cities under glass domes that break when they are hit, outposts of round houses, reefs, kelp, wrecks, hot vents, shoals, jellyfish, rays and a whale. The sky, the light and the sound are those of deep water. Each server holds both maps, and players vote.
- **Maelgrim, a third kaiju,** which lives only in The Deep: a cold beam, a whirlpool that drags commanders on foot and vehicles in before it bursts, and a Reef pack of Snaplings and Raylings. It has its own growths and weak spots.
- **Submarines** take the place of helicopters in The Deep: a scout, a sea drone and an attack sub.
- New models for the whole fleet, made in Blender in place of generated ones: a rescue helicopter that waits at each city, a gunship with rockets under its wings, a scout drone, a tank, and a siege tank with a turret and gun of its own. The tail rotor turns. Autumn trees look like trees instead of red crystals.
- **Airstrikes.** A fourth commander weapon, the laser pointer, bought at the factory. Held on the kaiju for 2.4 seconds it calls three bombers, which need it held there until they drop. Letting it slip sends them away. The kaiju is warned, sees where the bombs will land, and can hide or turn (`AirstrikeRules`, `AirstrikeService`, `AirstrikeController`).
- **Watch the battle** from the lobby, through the scopes or a button: a camera that circles the kaiju and each city, and climbs when a hill is in the way.
- **Birds** burst out of the trees when a kaiju comes near, and gulls circle the harbour (`FlockController`). Each player's own device flies them.
- **A working harbour:** ships at the quays, boats that ride the swell, buoys, and a lighthouse with a turning lamp (`HarbourScene`). A kaiju can knock the cranes over. Trees and lamps now fall instead of snapping flat.
- **PLAY AGAIN** on the results card puts you back in line with the same choices.
- `MapRoster`: each map lists the kaiju that belong to it.
- `assets/blender/props/` `SET=lobby` and `SET=harbour`: the lobby's furniture, and a container ship, dockside crane, tug, sailing boat, lighthouse and buoy.
- **Upgrades you can see:** each of the kaiju's upgrades grows something on its body and changes how its attacks look, hatchlings grow with it, and guns gain armour at tier 2 and glowing coils at tier 3.
- **New effects for three upgrades:** a smash sends out a shock ring, the beam and rocks get stronger and larger, and lightning jumps to the nearest vehicle by itself.
- A real page on Roblox: an icon, five pictures with descriptions for screen readers, and a description of the game as it is now. A server now holds 6 players, as designed, instead of 12.
- **Packs:** a kaiju spends the energy it eats on a pack that hunts guns, units and commanders, and brings back more energy. Brontide calls Zaplings and a flying Stormwing, Tecton calls Craglings and exploding Rumblers. They are easy to shoot and worth points.
- **Kaiju have their own moves:** Brontide's thunderclap stuns, Tecton throws a boulder at the crosshair.
- **Jetpack** for commanders, with fuel that refills on the ground, and two weapons to buy: the Longshot rifle and a missile launcher that follows the sights.
- **Guns can be destroyed for good,** leaving a wreck for the rest of the round.
- **A command deck to walk around:** a pad with a statue for each side, boards with pictures, and a big button that opens a picture tutorial (`TutorialRules`).
- Gunship missiles, steered by the pilot.
- `assets/blender/props/`: original models for the jetpack, weapons, creatures, pads, boards and wrecks.
- Lune tests for missile flight and pack balance.
- **What to do next:** a small card and a marker in the world give each player one goal at a time, from leaving the volcano or taking the factory up to breaking or holding the cores. It follows what the player has done, uses the names of the buttons they are holding, and can be switched off in Settings (`GuideRules`).
- A briefing before each round names the player's side and gives its three aims.
- The kaiju's three attacks, their keys and their cooldowns are shown along the bottom for keyboard and gamepad players. Touch players already had them on the buttons.
- **Units look after themselves:** tanks run from a kaiju that is chasing them, go back to the factory for repairs and return, and put themselves between it and the core. Gunships circle outside its reach. Health bars over a commander's own units say what a retreating one is doing.
- `H` or D-pad down repairs the core.
- **Field depot:** when the kaiju destroys a commander's factory, 200 points sets up a depot in its ruins that builds units again from tier 1.
- **Sculpted kaiju:** Brontide and Tecton are now detailed Blender sculpts (`assets/blender/kaiju/`) with painted colour, relief and glow, about 34,000 triangles each, replacing bodies built from Roblox parts. Horns, vents and the storm heart are separate glowing pieces, so a broken weak spot still goes dark.
- **City kit:** every building is now assembled from 189 original meshes with twelve surface sheets, made by scripts in Blender (`assets/blender/citykit/`): brick, stucco, siding, deco, concrete, office and factory walls, shop fronts, roofs and rooftop equipment. Windows light up towards sunset, and collapsed buildings leave pieces of their own walls behind.
- **Smarter kaiju:** the computer's kaiju weighs targets, changes its approach as it is hurt, dodges, and reacts to being surrounded (`KaijuMind`).
- **Smarter units:** tanks spread out and concentrate fire, wounded units fall back, gunships make attack passes, scouts search along the kaiju's heading, and undefended cities choose what to buy and help their neighbours (`UnitTactics`). Lune tests cover both modules.
- Factory shop: a captured factory sells scout drones, tanks, gunships and a siege tank for points, over three tiers, with a Defend/Strike order for everything a commander owns. It replaces free automatic production; cities with no commander still run their own factory. All prices and strengths are provisional.
- Scouting: commanders see the kaiju only while a settlement, a commander or a unit can see it, and its last known place otherwise.
- Weak spots: two glowing places on each kaiju take 2.5 times the damage from a commander's own aim, and break for a time.
- `scripts/check-keys.sh` fails the build when code uses a constant that does not exist.
- **Tecton, a second kaiju:** a walking quarry that is slower and tougher than Brontide, hits harder, and pounds the ground instead of firing a beam. The quake spreads in three rings, collapses buildings on every side, and misses anyone in the air. Players pick Brontide, Tecton or Commander; the computer alternates between the two.
- Both kaiju stand as statues in the lobby, either side of the view over Central City.
- The round briefing names a commander's city and says what its core gives everyone.
- Guns flash, kick back and light the street when they fire. Bullets are bolts that travel from each barrel in turn, instead of one faint line.
- Rotor sound for the nearest flying helicopter.
- **Living island (M8):** a seeded, generated map with four cities, nine villages, a harbour, hills and roads. Clients draw their own buildings, streets, trees and traffic by distance; the server keeps collision, health and collapses.
- A rebuilt Brontide, and a computer-run version so one player can defend. Players choose a side between rounds.
- Flyable helicopters, drivable buggies and factory tanks, with prompts the size of a thumb. They push cars aside and topple street trees.
- Captured guns can be manned from behind the barrel; captured factories send out tanks.
- A command deck lobby, title card, end-of-round camera, tactical map, minimap and objective markers.
- Sound: layered effects, city, country and sea ambience, and music for the lobby, mobilization and siege.
- `KaijuLivingIslandV10Rounds` and `KaijuLivingIslandV10Siege`, a Studio regression with up to four clients in two halves, including losing a core, evacuating and repairing.
- Shared `MathValidation` and per-player `RateLimiter` modules hardening all client remotes against NaN/Inf direction vectors, teleport/ForceField spam, and rapid-fire request floods.
- Client-side `HorizonController` (bay water rim, broad overlapping `WedgePart` coastal mountain ridges, four stepped satellite-city skylines with warm/cyan window bands and beacons, distant suspension-bridge silhouettes, and `ReducedEffects` Bloom gating) replacing server-side `OuterHorizonService` so the skyline renders locally regardless of `StreamingEnabled` radius.
- Nine original `£0` stylized tokusatsu Blender source assets (`.blend` under `assets/blender/`, `.glb` under gitignored `exports/models/`, documented in `assets/ASSET_REGISTER.md` and `exports/README.md`): `ENV_Skyscraper_Modular_A`, `ENV_DistrictTower_B`, `ENV_CityCore_Reactor`, `ENV_BridgePylon_A`, `ENV_CityTree_A`, `ENV_CityProp_StreetKit`, `DEF_ReconTransport_A`, `DEF_ArcadeHeli_A`, and `KJ_Tecton_Blockout`.
- Milestone M7 multi-city & presentation foundations (`CityCoreService`, `EvacuationController`, `AudioController`): deterministic `1..4` city activation, all four live global core perks (`TurretOvercharge` `+20%` turret cadence, `EconomyBoost` `+35%` upkeep, `AirSortieBoost` `50%` faster vehicle respawn, `AegisShield` rechargeable `15%` shield pulse), Evacuation Map Picker preserving personal points with `+120` first-hit catch-up grant, cooldown- and proximity-gated `Emergency Core Repair` (`180 pts`, `30s`) synchronized via `DestructionService:Repair`, and modern Roblox Audio API foundation (`AudioListener -> AudioFader -> AudioDeviceOutput` via `Wire`) hooked to `SfxVolume` with camera-swap listener re-parenting.
- Reversible `AtmosphereService` (golden-hour `Atmosphere` haze, subtle `Bloom`, `ColorCorrection` with zero extra dynamic lights) and Opus 5.6 continuation brief (`docs/HANDOFF_OPUS_5_6.md`).
- Milestone M5 & M6 mobility + modular skyscraper foundations (`TransportService`, `MobilityVehicleController`, `ModularDestructibleContract`, `ModularDestructionService`, `ModularDestructionController`): Fast Recon Transport (`55 studs/s`) and Arcade Helicopter (`68 studs/s`, automatic terrain-following hover, `UP`/`DOWN` controls, `105`-stud ceiling inside Kaiju reach, safe ejection), plus iPad-safe hybrid modular structural-chunk destruction (`12`-chunk anchored prototype hero skyscraper, compact `DestroyedChunkMask` bitmask replication, progressive tier-based collapse so upper floors never float, linked rooftop-turret collapse, and fixed-cap `32`-slab client pool honoring `ReducedEffects`).
- Milestone M4 Kaiju Bio-Energy & Evolution branches (`EvolutionController`, `EconomyService`, `CombatService`, `KaijuService`): live Bio-Energy bar, non-blocking 3-card Evolution quick picker (`1`/`2`/`3` or tap, `12s` auto-pick) across Siege (`Seismic Smash`, `Focused Beam`), Juggernaut (`Mineral Hide`, `Core Feast`), and Mobility (`Titanic Stride`, `Skybreaker Pulse`) wired directly into server-authoritative combat damage, Beam range, core-collapse heal/max-HP boost, damage reduction, and movement speed.
- Milestone M3 unified turret possession (`TurretService`, `TurretPilotController`, `TurretPlacementService`, `BuildController`): walk-up `ProximityPrompt` piloting on allied turrets using the shared reticle, `1.2x` manual overclock cadence & `1.35x` manual point bonus, `30s` AFK auto-handback to AI, owner-priority seat reclaim, and safe parachute/zero-fall-damage ejection (`ForceField` + damped `LinearVelocity`) when a turret or its supporting skyscraper collapses.
- Milestone M2 economy, placement & upgrades (`EconomyContract`, `EconomyService`, `TurretPlacementService`, `BuildController`, upgraded `TurretService`): server-authoritative personal defender points (starting grant, Stage-1 capture reward, combat/damage rewards, modest intact-city upkeep), manual surface-snapping street and rooftop turret placement cloned from the four sanitized turret shells (`SupportStructureId` linked to building collapse), three upgrade tiers (`T1 Base → T2 Reinforced → T3 Overcharged`) with visual Tier Crest halos and walk-up upgrade prompts, host-safe Tier-3 ownership, and Bio-Energy tracking hooked into structure/turret/core destruction.
- Milestone M1 core loop & lobby foundations (`ShuffleBag`, `CityCoreContract`, `CityCoreService`, `LobbyService`, upgraded `RoundService` & `KaijuService`, `HudController`, `RoundController` subscriptions): playable Command Overlook waiting area with live battle status board, animated Shuffle-Bag Dice-Roll role reveal with Kaiju Opt-Out toggle, single-life Kaiju HP with core-collapse heals, solo Kaiju vs. AI-defended city, deterministic City Core win/loss/rematch loop, MVP results screen, `Spectator` late-join/orbit toggle, always-on Kaiju horizon threat marker, and Settings drawer (`M` or gear button) with `ReducedEffects` camera-shake suppression.
- Human-drivable allied tanks (`VehicleController`, `FactoryService`, `VehicleContract`) with native `ProximityPrompt` entry, keyboard/gamepad/touch steering, reticle-aimed cannon fire, server-validated `VehicleControl` messages, raycast-cleared exit, disabled-seat hijack protection, automatic AI resumption, and vehicle-scale camera framing.
- Reusable client-local energy-stream presentation (`CombatController`) using three animated `Beam` layers, travelling particles, mouth energy, impact sparks/smoke, endpoint lighting, and cancel-safe fade tweens without visible beam Parts.
- Master execution blueprint and milestone goal list (`M0–M8`) in `docs/IMPLEMENTATION_PLAN.md` covering the Command Overlook Waiting Area, iPad-first menus, Shuffle-Bag Dice Roll, Stage-1 Mobilization capture, manual street/rooftop turret placement, Kaiju Bio-Energy/Evolution branches, vehicle ecosystem, hybrid modular dynamic destruction, massive 4-city scale, and diverse original Kaiju roster.
- Post-slice ethical monetization reference in `docs/MONETIZATION.md` (zero pay-to-win, zero paid Kaiju selection, transparent cosmetics, Private Server host controls, and realistic Creator Rewards/DevEx expectations).
- Four-second server-owned Beam channel with rate-limited aim updates, fixed-rate destructive samples, reusable thick beam presentation, impact sparks, and right-click input.
- Destructible turrets with replicated health, human-only capture, kaiju Smash/Charge/Beam damage, disabled presentation, and round reset.
- Vehicle line-of-sight firing, sticky targets, travel-time projectile lead, short target memory, stable target IDs, and route-stuck recovery.
- Human-only factory capture with visible neutral/capturing/allied/destroyed feedback, captured-only reinforcement production, linked-turret allegiance transfer, and kaiju-only demolition as the asymmetric alternative.
- Shared bounded aim reticle for human blaster and Brontide Beam, including pointer-driven keyboard/mouse targeting and centred touch/gamepad targeting.
- First server-authoritative reinforcement-factory foundation with generic team/lane/objective contracts, contested capture, destructible shutdown, linked-turret transfer, bounded tank/helicopter waves, authored routes, distinct travelling projectiles, vehicle health/defeat, and integration with existing player attacks and turret targeting.
- Research-led urban-island conquest and factory-objective specification, H14 playtest gate, Edit-visible map-owner handoff, and audited free-commercial-use asset candidate decisions.
- Edit-visible temporary Arc Power Plant factory objective linked to the destructible turbine hall, with a movable capture footprint, tank/helicopter spawns, and five-node ground and aerial routes for the first feasibility test.
- Native `Motor6D` rigs for all four placed turret shells, including moving visual muzzles and client-local traverse/elevation driven by server-selected targets.
- Richer server-authoritative `Riftback` AI with patrol, FOV/line-of-sight vision, hearing, target memory and hysteresis, investigation, blocked/stuck path recovery, swipe/lunge choice, stagger, and enrage.
- Client-local joint posing for the articulated original enemy proxy across locomotion, attacks, stagger, idle, and enrage states.
- Edit-visible full-map authoring guides, truthful Brontide/human scale references, and a sandboxed `AuthoringInbox` that formalize the map-owner/Codex handoff while remaining absent from Play.
- Edit-visible turret aim assemblies, a movable rogue-kaiju spawn marker, and a replaceable enemy template that keep gameplay objects inspectable while server code owns their contracts.
- First server-owned rogue-kaiju AI slice with bounded native pathfinding, chase/telegraph/recovery states, player melee damage, turret target integration, authoritative health, and defeat.
- Research-led capturable-turret specification with sanitized Creator Store shell provenance, server-owned capture/targeting, distinct bullet/minigun/cannon/rocket profiles, bounded projectile/effect budgets, placement guidance, and explicit multiplayer/mobile gates.
- Hand-authored Studio map pipeline with source-controlled Terrain and city models, a focused capture tool, and an Edit-mode authoring guide.
- Native smooth terrain composition with a rocky Mount Brontide massif, park mounds, irregular sand banks, real terrain water, and perimeter relief around the city.
- Procedural Brontide Smash animation with an eased wind-up, fast strike, server-authoritative impact moment, and recovery to the original pose.
- Localized authored building damage with server-derived surface zones, Smash/Charge/Beam-shaped rupture marks, compact late-join reconstruction, and bounded pooled impact chips.
- Initial mixed-scale player foundation with one server-assigned giant Brontide, human-sized later players, role-specific spawns/cameras/metrics, non-flinging collision groups, and a human-scale doorway reference.
- Native multiplayer regression coverage for measured role scale, human combat rejection, role-specific cameras/actions, late-join destruction reconstruction, and automatic kaiju promotion after disconnect.
- Asymmetric mixed-scale combat foundation with a cross-device human energy blaster, damage and death for both roles, role-preserving respawns, kaiju attacks against humans, and controlled physical kaiju contact.
- Research-backed Phase 2D roadmap for a sustained, server-authoritative demolition Beam and tiered, pooled destruction spectacle with mobile and Reduced Effects gates.
- Research specification for genuinely mixed-scale human and kaiju players, including role architecture, truthful level metrics, collision/security rules, mobile constraints, and a two-client feasibility lab.
- Research-led game design, technical architecture, roadmap, art direction, and validation ledger.
- Free Rojo/Rokit/StyLua/Selene/Git LFS toolchain with public GitHub Actions validation.
- Server-authoritative round state, charge, smash, and three-state destruction foundations.
- Kaiju Feel Lab with a scaled R15 placeholder, native cross-device controls, greybox arena, local cosmetic debris, HUD, and H1 playtest timestamps.
- Original Brontide kaiju shell with a mineral crown, energy seams, heavy limbs, and tail, built on the native R15 controller.
- Readable low-poly city block with roads, sidewalks, lit buildings, scale-reference vehicles, streetlights, and an integrated breakable gate.
- Reuse audit for Roblox-native features, open-source packages, and Creator Store assets.
- Repository standards, contribution and security policies, dependency and asset registers, CODEOWNERS, pull-request checklist, and automated standards checks.
- Pinned, audited game-development Codex guidance for Roblox Luau, game feel, UI/UX, level design, performance profiling, and audio design.
- Deliberate keyboard/mouse, gamepad, and touchscreen controls with device-aware prompts, labelled touch actions, and safe-area HUD layout.
- Classic third-person mouse camera on desktop: mouse movement orbits behind Brontide, the creature follows the view direction, scroll controls zoom, and camera collision protects visibility; gamepad and touch retain native camera controls.
- Research-backed destruction specification with explicit evidence labels, reusable structure hierarchy, feature tiers, reuse decisions, and provisional Phase 2 test gates.
- Strict shared destructible contract with validated unique IDs, server-owned health and sequenced state, atomic streaming, dedicated damage hitboxes, and separate intact/collapsed collision proxies.
- Fixed-cap client debris pool with one-collapse prewarming, oldest-active recycling, generation-safe delayed cleanup, observable statistics, and concrete, metal, and lightweight fragment presets.
- Reusable source-controlled destructible builder plus warehouse, signal-tower, and electrical-substation greyboxes with aligned state variants, stable pivots, simple proxies, and distinct silhouettes.
- Studio-only automated multiplayer regression that collapses a structure through one client, adds a late client, and verifies authoritative state, client visual reconstruction, collision proxies, and non-replayed debris.
- West park/plaza greybox with a truthful cross-street branch, broad optional movement loop, low-density primitive dressing, a north reconnect, and district cordons that close the legacy city-gate bypass.
- Eight-building east and south district expansion with a second avenue, southern cross street, longer central route, and staged destruction for every city building.
- Server-authoritative Brontide energy beam with keyboard, gamepad, and touch input, a four-second cooldown, validated raycast damage, and client-local beam feedback.
- Five-zone mega-district blockout across Central City, Titan Park, Arc Power Plant, Mount Brontide, and Azure Lake, with 33 smashable structures and an eight-times-larger foundation.
- Mouse/reticle-aware Beam aiming shared by Brontide's eased head turn, mouth muzzle cue, and server-validated swept hit query.
- Dedicated Brontide visual-head pivot so the skull, eyes, crown, and mouth can visibly track Beam aim without fighting the native avatar animator.

### Fixed

- Addressed all nine must-fix Opus 5.5 review findings, all four Gemini Neon follow-up findings, and live Studio defects: gated `CityCoreService:TryEvacuatePlayer` by `NeedsEvacuation`, round phase, cooldown, control release, and single reused `ForceField`; synchronized `TryEmergencyRepair` and rechargeable `AegisShield` (`Damaged` hits every `25s`) through `DestructionService:Repair` with damage-first event ordering; unlocked the desktop cursor when `NeedsEvacuation` is active (`CameraController`, `AimController`); rejected NaN/Inf and overflow-magnitude vectors via `MathValidation.NormalizeFiniteDirection` across `CombatService`, `TurretService`, `FactoryService`, and `TransportService`; enforced pilot tether (`36` studs), genuine-change AFK timer (`30s`), death/leave/round-end release, and pilot projectile credit (`1.35x` manual bonus); enforced single control mode server-side across rifle/tank/recon/heli/turret and disabled `ProximityPromptService` while seated/piloting to eliminate `E` prompt conflicts; added `DamageHitbox` collision group, defensive seat-hijack guard, `nil == nil` occupant release guards, deferred sit verification, alive/seated `_step` enforcement, separate `mobilityExit` rate-limit bucket, `FactoryService` driver release outside `Active`, safe raycast/parachute exit clearance, round-generation respawn guard, home-spawn respawns, and `VehicleDestroyed` Bio-Energy on `TransportService`; added `ModularChunk` collision group colliding with `Default` and `AttackQuery`, `ModularDestructibleContract` rooftop turret linkage, cascade generation/idempotency, and one-time tower Bio-Energy awards on `ModularDestructionService`; scaled Kaiju HP using the actual active city count; pruned per-player/death connections in `KaijuService`; restored `Lighting` properties in `AtmosphereService:Stop()`; and optimized `BuildController`, `MobilityVehicleController`, `TurretPilotController`, `EvacuationController` (in-place button updates), and `HudController` (assigned-city core readout).

### Changed

- Realigned `README.md`, `docs/GAME_DESIGN.md`, `docs/ROADMAP.md`, `docs/RESEARCH.md`, `docs/DECISIONS.md`, `docs/TECHNICAL_DESIGN.md`, `docs/TURRET_SYSTEM.md`, `docs/FACTORY_OBJECTIVES.md`, `docs/DESTRUCTION_SYSTEM.md`, and `docs/MIXED_SCALE_PLAYERS.md` around the asymmetric 1-Kaiju vs. 3–4 City Commanders design, consumer iPad hardware baseline, manual rooftop turret placement, vehicle-essential scale, and Opus 5.5 review refinements (including the formal `PROJECT_STANDARDS.md` exception record and mandatory `M0` `H9` gate).
- Desktop aiming now uses a stable shoulder reticle just right of screen centre, and Brontide Smash and Charge consume the same server-validated reticle direction as the human blaster and Beam.
- The first reinforcement factory now begins neutral and dormant; verified human capture starts bounded allied production.
- The desktop reticle now renders with Roblox's top inset accounted for while its world ray remains in camera viewport coordinates, keeping the visible crosshair and attack point aligned.
- Keyboard/mouse humans now use the same custom third-person camera family as Brontide, with a human-scale shoulder offset and reticle-derived server-validated fire direction.
- Turret tracers, lock cues, cannon shells, and missiles now originate at each shell's moving visual muzzle while authoritative hit resolution remains server-owned.
- External-asset policy now explicitly requires `£0` commercial use with no royalty, revenue share, subscription, usage fee, or earnings-triggered payment, plus legitimate rights to the underlying IP.
- Runtime world startup now preserves an authored `KaijuFeelLab` and non-empty Terrain instead of destroying the designer's map whenever Play begins.
- Central skyline towers now use materially different heights so Brontide is framed by an urban silhouette instead of a field of similarly low boxes.
- Smash now drives dedicated Brontide visual-shell pivots that Roblox's avatar animation pass cannot erase and uses a deliberately readable `0.87`-second anticipation-to-recovery sequence.
- Arc Power Plant now uses functional industrial grouping—cooling basins and pipes, service lanes, a fenced transformer/switchgear yard, busbars and an outgoing grid gantry—instead of decorative Neon floor channels.
- Localized damage now uses much larger face-clamped irregular breaches with layered dark depth and displaced rims, capped at eight local parts per mark, after the first physical-phone mark read as a small flat bullet hole.
- Damaged cooling towers and other building archetypes now use dark physical splits and impact-local cavities instead of persistent orange Neon crack plates; every accepted hit emits a sequenced localized-damage event even when the structure remains `Damaged`.
- Repository visibility changed from private to public so standard GitHub-hosted CI remains free.
- Production publishing now uses a clean, commit-labelled Rojo place artifact with a SHA-256 digest and mandatory fresh-server smoke test; Rojo sync is reserved for iteration.
- Charge movement now uses a short native `LinearVelocity` constraint after Studio testing showed that a one-frame velocity was neutralized by the Humanoid controller.
- Prototype onboarding now names Brontide and gives a single city-gate objective instead of presenting an abstract feel lab.
- Charge now travels roughly 48 studs with a stronger speed differential, accepted-action FOV kick, cyan energy burst, and brief body highlight so it reads clearly at kaiju scale.
- Destruction events now carry compact stable IDs, state sequences, positions, and material profiles; replicated attributes reconstruct visual state for late joiners and streamed-in structures.
- Destructible visual variants are client-selected and excluded from gameplay collision, touch, and attack queries.
- Collapse fragments are reused instead of created and destroyed for every event; the pool grows only to 100 parts and inactive parts leave the data model.
- Charge now damages up to four structures along its server-measured travel path and produces a distinct impact flash and camera response on a confirmed hit.
- Collapsed structures leave the attack-query collision group until reset, allowing charge, Smash, and Beam to reach intact buildings behind cleared rubble.
- Touch layout now arranges Beam, Charge, and Smash around Roblox's finalized Jump-button rectangle and recomputes when native control geometry changes.
- Beam now uses a forgiving native sphere cast from Brontide's mouth, accepts only a bounded forward aim direction, reaches 240 studs, and displays a thicker confirmed beam for 0.45 seconds.
- New district buildings use lean authored state variants to keep the expanded world below the provisional 1,000-part mobile ceiling.
- Removed the temporary title, instructions, round timer, and gate instruction billboard from the gameplay view; only action controls remain.

### Fixed

- Prevented locked-mouse camera movement from also accumulating reticle movement toward the screen edge, which made the visible crosshair and attack direction appear offset.
- Replaced the internally advancing but visually overwritten Smash tween after a physical-device test showed no visible wind-up or body motion.
- Reflow touch actions after Roblox's native Jump button receives its final phone layout, keeping Smash unobscured on iPhone landscape screens.
- Kept the Studio-only multiplayer regression out of live server and client startup, preventing published sessions from aborting before the city, Brontide, HUD, and controls load.
- Disabled the template spawn and removed the overlapping runtime baseplate in the Kaiju Feel Lab.
- Replaced the live-synced Studio publishing path after it produced a successful-looking upload whose production server contained only the template baseplate.
- Prevented production players from spawning before the runtime city exists by disabling automatic character loading, loading them after world bootstrap, and explicitly placing Brontide on the generated spawn.
- Made repository standards validation portable to the minimal GitHub Actions runner environment.
- Prevented `CHARGE` and `SMASH` touch controls from overlapping or escaping the screen by sizing and arranging them within Roblox's live action-frame bounds, including a stacked narrow-screen fallback.
- Prevented Beam from passing above low buildings by replacing its chest-height horizontal ray with an aimed, nine-stud-radius server sweep.
- Prevented the native avatar animation pass from clearing Brontide's visible head turn by driving the dedicated pivot's persistent joint offset.

### Security

- Tank entry validates human role, allegiance, life, occupancy, and server-measured range; unoccupied `VehicleSeat` instances stay disabled and reject unprompted occupants; driving and cannon requests validate active driver identity, monotonic sequence, finite/clamped inputs, cadence, round state, and vehicle state.
- Quarantined, inspected, and removed a free `Mire Godzilla` fan model rather than shipping protected IP, four embedded scripts/modules, and an unprofiled 119-mesh enemy.
- Turret registration now rejects malformed motor chains and any unanchored visual part outside the expected anchored-root assembly.
- Client ability requests are type-, state-, cooldown-, character-, rate-, and server-hitbox validated.
- Invalid or duplicate destructible packages are rejected by the authoritative registry without crashing the round.

Release links will be added when the first version is tagged.
