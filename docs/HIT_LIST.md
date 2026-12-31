# Hit list — second family playtest

Reported by the project owner while playing version 27 on 2026-12-24. Worked top to bottom: things that end or spoil a round first, then the big additions. A line is ticked when it has been seen working in Studio, and what was checked goes in `PLAYTESTS.md`.

## A. Broken

- [x] **A1. The kaiju and players fall out of the map**, in the sea and on land. When it is the kaiju, the round ends.
  - The edge of the map now follows the coast, falling bodies are put back on the ground, and the game no longer runs before the ground has loaded.
- [x] **A2. A dead commander can still buy units.**
- [x] **A3. The kaiju can use buying stations and upgrade the commanders' guns.**
- [x] **A4. The gunship stutters** for the player flying it, as if tied to the frame rate.
  - The player's own machine moves the vehicle now, and the server checks it. The speed no longer depends on the frame rate.
- [x] **A5. The buggy's wheels do not turn**, and it slides along clipping into the floor.
- [x] **A6. Upgrades cannot be seen**, on the kaiju or on guns. They have to be seen and felt, by the kaiju (its attacks and its hatchlings) and by the commanders. Check first that they really happen.
  - Six growths on each kaiju, stronger-looking attacks, bigger hatchlings, and armour and coils on guns.

## B. Balance and feel

- [x] **B1. A gunship is close to invulnerable.** It flies too high to be hit.
  - The kaiju can aim almost straight up, and two direct hits from a beam or a rock destroy a gunship. A gunship also hits harder.
- [x] **B2. Brontide's beam cannot go far enough up or down.**
- [x] **B3. The large cannon should lob a shell** in an arc that bursts over an area, unlike the other guns.
- [x] **B4. Fewer guns to start with**, so building your own matters.
- [x] **B5. Not enough time to react** when the kaiju goes straight for your city.
  - A city sees the kaiju from further away and sounds an alarm. The larger map (C1) adds to this.
- [x] **B6. Tecton throws a barrage of rocks** as its answer to the beam, for about the same damage.

## C. Bigger

- [x] **C1. A map about twice the size.**
- [x] **C2. An underwater area**, with something like a sunken base, and a kaiju that sometimes comes out of the sea.
  - It is a map of its own, **The Deep**: four cities under glass domes, four outposts, reefs, wrecks and hot vents. Its kaiju is Maelgrim, which wakes in a rift, burns with a cold beam and drags things into a whirlpool. Commanders drive submarines there instead of helicopters.
- [x] **C3. A laser pointer that calls in an airstrike**: hold it on the kaiju long enough and bombers fly in from off the map. Losing the target spoils the strike.
  - Three bombers, nine bombs, about a tenth of a kaiju's health when they land well. Then 45 seconds before the next.
- [x] **C4. A map to choose**, because this will not be the only one, and a starting area where everything a player picks is spaced out and makes sense.
  - The lobby is somewhere to stay: nobody has to play, and there are viewing platforms over the battle.
  - Stepping on the PLAY pad opens a short set of steps: vote for the map, then kaiju or commander, then which kaiju (only those that belong to that map). The choice is locked in and shown.
  - The map with the most votes wins. The kaiju is drawn at random from everybody who asked to be one.
- [x] **C5. Each map has its own kaiju, and each kaiju its own lair.** Tecton breaks out of a quarry, Brontide comes down from a storm-struck peak. The sea is kept for an underwater kaiju on a map of its own.

- [x] **C6. Birds** burst out of the trees when the kaiju walks past (with gulls over the harbour), and **shoals of fish** move about under water. *(Asked for later the same day.)*
  - Roblox has no custom shaders. Each player's own device draws and moves the flocks, so they cost the server nothing.

## D. Polish

- [x] **D2. The ship on the land, and better models.** The quay faced inland. Fixed, and the harbour has a new set of models.
  - The helicopters, drone, tanks and red trees were the weakest of the older models and have been made again. The cars and the other trees were looked at and kept.
- [x] **D1. Progress bars and other parts of the screen are inconsistent**: sometimes shown, sometimes not.
  - One look for every bar, your own health always on screen, and labels that no longer sit on top of each other.

## E. Who can play

- [ ] **E1. The game should be open to young children, not 16 and over.** The content is meant to suit a Minimal or Mild label. The limit is Roblox's rule for games that have not been evaluated, not a judgement of this one. The steps are in `RELEASE.md` under "Who can play it". The ID check, the questionnaire and the refundable fee are the owner's to do.
  - The game was checked against Roblox's descriptions, and suggested answers are in [CONTENT_RATING.md](CONTENT_RATING.md). The likely result is Mild, which reaches ages 5 and up. **What is left is the owner's.**

## F. Sound

- [x] **F1. Some of the sounds are a bit funny.** Listen to every one next to what it plays for, and replace the ones that do not fit: weapons, engines, footsteps, roars, hatchlings, buttons and warnings. **Done:** most of the 44 effects are rebuilt from 40 recordings chosen for what they play for. Every one was played in Studio and its loudness measured. How they sound is still for a person to judge.
  - Free packs are fine, but only with a licence that covers a game that earns money: CC0, or Roblox's own library. No "non-commercial" sounds. Each one is recorded in `assets/ASSET_REGISTER.md` with its licence.

# Third list: version 37

Asked for on 27 December 2026 after the family played version 36. All of it goes into one version. A tick means built and seen working in Studio, not played by people.

- [x] **G1. Results card with a way out.** Three buttons: PLAY AGAIN, CHANGE MAP, LOBBY.
- [x] **G2. Votes that count.** Only people who were asked count, a vote is sent the moment it is made, and a draw goes to whoever missed out last time.
- [x] **G3. Stronger kaiju.** Twice the health, harder hits on guns and vehicles, about a third bigger.
- [x] **G4. Fast healing away from the cities**, seen by both sides.
- [x] **G5. A sprint for the kaiju.**
- [x] **G6. Area attacks that throw everything away** over a wide circle, with light damage.
- [x] **G7. Helicopters that fly nose first.**
- [x] **G8. More range for the missile silo.**
- [x] **G9. Orders that can be read**: what units and young are doing now, and what a press will do.
- [x] **G10. More young, and orders for them**: hunt commanders, break guns, wreck the city.
- [x] **G11. A broken dome on the moon throws its cars out.**
- [x] **G12. A broken dome in The Deep fills up**: commanders swim with thrusters and the cars float to the top.
- [x] **G13. Helmets** on the moon and in The Deep.
- [x] **G14. An airbase for every city**, with aircraft that make passes and never stop in the air.
- [x] **G15. Slightly bigger cities.**
- [x] **G16. A factory that visibly builds what is bought**, and takes a moment over it.
- [x] **G17. More to find on the maps**: an alien wreck on the moon, bones and ruins in The Deep, an old war machine on the island.
- [x] **G18. More fun as the kaiju**: running through things, a slam from the air, a finishing blow.
- [x] **G19. Something unique for whoever gets to a special place first**: a weapon, a robot friend, a power or a giant.
- [x] **G20. Special places with a look of their own**: light, mist and specks for each, different on every map, with sleeping aliens on the moon.
- [x] **G21. Planes that kaiju can hit**, and an alien kaiju that can shoot: Perigon's stars chase whatever flies.
- [x] **G22. Guns, tanks and aircraft hurt the kaiju less, by tier.**
- [x] **G23. Climb on the kaiju**, from the critic's list.
- [x] **G24. Make it run better.**
- [x] **G25. A plan for getting the game seen**, with new store texts. See [MARKETING.md](MARKETING.md).
- [x] **G26. New store pictures**, with things falling down.
- [x] **G27. A fresh reviewer, and a last polish.**

Added in the night to 28 December, to make rounds more fun and worth repeating:

- [x] **G28. Steer your flight** when the kaiju throws you, and grab its back to be saved.
- [x] **G29. Rip the heart out of a nearly broken core** and throw it.
- [x] **G30. Tall buildings fall over**, away from the kaiju, and crush what is under them.
- [x] **G31. Ram the kaiju** with whatever you drive.
- [x] **G32. Mines.**
- [x] **G33. A jackpot while the kaiju is down.**
- [x] **G34. A run of rounds with a finale** (four since 2026-12-28), three new twists, SWAP SIDES and a score between two players.
- [x] **G35. The computer's kaiju runs from a lost fight**, and can be chased.
- [x] **G36. Roar, and taunts for commanders.**
- [x] **G37. Music that follows the fight**, and sound for every place.
- [x] **G38. Four moon cities that are places**: gardens, open-cast workings, landing pads and dishes.
- [x] **G39. Cities that help one or two commanders**, and fairer numbers from rounds played on paper.
- [x] **G40. Rumble in the controller.**
- [x] **G41. Less work for an iPad.**
- [x] **G42. A calmer first round.** One goal at a time, no news for the first minute, treasures once the first young have been dealt with.
- [x] **G43. LAST STAND!** When one city is left, everything there is comes out to meet the kaiju.
- [x] **G44. A finish worth shouting about**: LAST MINUTE!, who gave the last blow and with what, and the champion of a run.
- [x] **G45. A computer's kaiju that two, three or four commanders can lose to.**
- [x] **G46. News, stamps and evolutions take turns** on the screen, also on a phone.
- [x] **G47. LAST STAND with one city too**, with a red flare where the rescue sets out.
- [ ] ~~**G48. The next round starts by itself**~~: taken back in version 38, because the first person to meet it called it weird. Its surprise is still named beforehand.
- [x] **G49. A longest flight for the server**, to beat.
- [x] **G50. The kaiju's own player sees it wake up.**
- [x] **G51. Something to shoot in the first half minute.**
- [x] **G52. Gun parts in every supply crate**, and a kaiju that is tougher the more commanders it faces.
- [x] **G53. A lobby deck worth standing on.**
- [x] **G54. A view that steps further back as the kaiju grows**, so that its feet can be seen on an iPad.
- [x] **G55. An outpost outside every lair**, so that there is something to smash in the first ten seconds.
- [x] **G56. Less for the device to do in a busy city**: traffic, small map, rings, far woods, sights and health bars. Not yet measured on an iPad or a PlayStation.
