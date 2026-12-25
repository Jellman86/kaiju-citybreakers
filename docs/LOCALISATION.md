# Localisation

> [!WARNING]
> **No native speaker has checked these translations yet.** All 645 rows across the 10 languages in [strings.csv](../src/localization/strings.csv) were drafted from the English source in this repository without native-speaker proofreading or live inspection in Roblox Studio. Treat them as a working first pass until a native speaker checks them and they are verified on a phone-sized viewport in Studio's Player Emulator.

---

## How it works

*Kaiju Citybreakers* uses Roblox's built-in `AutoLocalize` pipeline with zero custom UI translation code:

1. All translations live in [src/localization/strings.csv](../src/localization/strings.csv), a standard Roblox `LocalizationTable` CSV with columns `Key,Source,Context,Example,es,pt,fr,de,it,pl,tr,id,ja,ko`.
2. [default.project.json](../default.project.json) mounts `src/localization` directly onto `LocalizationService`. When Rojo syncs or builds the place, it turns `strings.csv` into a `LocalizationTable` named `strings` as a direct child of `LocalizationService`.
3. Every `TextLabel` and `TextButton` in the game keeps `AutoLocalize = true` (the Roblox default). At runtime, Roblox matches each label's rendered `Text` against the `Source` column and swaps in the matching entry for the player's account locale.

### Matching rules to remember

- **Whole-label, exact match:** Roblox matches the entire rendered string, including letter case, punctuation, line breaks (`\n`), and double spaces. `"LEAVE THE BATTLE"` will not match `"Leave the battle"`, and `"1  MAP"` (two spaces) will not match `"1 MAP"`.
- **Normal case and UPPER CASE:** Because several controllers call `string.upper(...)` on map names, city names, town names, kaiju abilities, evolution names, and `ProximityPrompt.ObjectText`, any name displayed in both forms needs both a normal-case row and an UPPER-CASE row.
- **`Context` column must stay blank for general UI:** In Roblox `LocalizationTable` CSVs, `Context` is an Instance path prefix used to restrict where a row applies — it is **not** a translator note. Leave `Context` empty unless two identical English strings genuinely need different translations on different UI paths.
- **Parameterised entries:** Dynamic strings use Roblox placeholders such as `{1:int}` (numbers), `{1:translate}` (sub-strings that Roblox also looks up in the table, such as city or ability names), and `{1}` (untranslated values such as player names, formatted times like `4:32`, or key/button names like `E` or `RT`).
- **Roblox parameter identifier rule:** Within a single row, all parameter identifiers must be **either all numbered** (`{1}`, `{2}`, `{3}`) **or all named** (`{city}`, `{count}`) — never mix numbered and named parameters in the same row ([Dynamic content](https://create.roblox.com/docs/production/localization/translate-dynamic-content), [Translator API](https://create.roblox.com/docs/reference/engine/classes/Translator)). Mixing format specifiers on numbered parameters — such as `{1:translate}` alongside `{2:int}` — is valid and used throughout `strings.csv` (for example `JOIN {1:translate}  ({2:int}%)`).

### Primary Roblox documentation

- [Localization overview](https://create.roblox.com/docs/production/localization)
- [Manual translations & CSV format](https://create.roblox.com/docs/production/localization/manual-translations)
- [Translating dynamic content](https://create.roblox.com/docs/production/localization/translate-dynamic-content)
- [Supported language codes](https://create.roblox.com/docs/production/localization/language-codes)
- [Automatic translations](https://create.roblox.com/docs/production/localization/automatic-translations)
- [Testing modes & Player Emulator](https://create.roblox.com/docs/studio/testing-modes)

---

## Languages included

[src/localization/strings.csv](../src/localization/strings.csv) currently holds **645 rows** (174 parameterised) across **10 target languages** (6,450 translated entries):

| Column code | Language | Notes |
| --- | --- | --- |
| `es` | Spanish | Informal `tú`, neutral Latin American / Spain wording |
| `pt` | Portuguese (Brazil) | Uses Roblox's base `pt` code rather than `pt-br` so Roblox's locale fallback serves both `pt-br` and `pt-pt` players instead of falling back to English for Portugal |
| `fr` | French | Informal `tu` |
| `de` | German | Informal `du` |
| `it` | Italian | Informal `tu` |
| `pl` | Polish | Informal `ty`; parameterised templates avoid attaching case endings to `{1:translate}` |
| `tr` | Turkish | Informal `sen`; parameterised templates avoid attaching vowel-harmony suffixes directly to `{1:translate}` |
| `id` | Indonesian | Informal `kamu` / `-mu` |
| `ja` | Japanese | Friendly casual game Japanese; keeps `Brontide`, `Tecton`, `Maelgrim`, `Storm Island`, `The Deep` recognisable |
| `ko` | Korean | Friendly `해요`/`하세요` game tone; keeps `Brontide`, `Tecton`, `Maelgrim`, `Storm Island`, `The Deep` recognisable |

Proper names (`Kaiju Citybreakers`, `Brontide`, `Tecton`, `Maelgrim`) and keyboard/controller symbols (`E`, `Q`, `R`, `F`, `G`, `H`, `N`, `C`, `U`, `X`, `W`, `1`, `2`, `3`, `SPACE`, `A`, `B`, `Y`, `LB`, `RB`, `LT`, `RT`, `L1`, `R1`, `L2`, `R2`, `CROSS`, `SQUARE`, `D-pad`, `LEFT STICK`) are never translated.

### Other languages covered by Roblox's free automatic translation

Roblox's free built-in automatic translation supports **18 languages** in total ([Automatic translations](https://create.roblox.com/docs/production/localization/automatic-translations)): English plus our 10 languages above, plus **7 additional languages** you can turn on in Creator Hub (**Localization → Settings → Automatic Text Capture / Automatic Translation**) without extra manual work:

- Arabic (`ar`)
- Chinese (Simplified) (`zh-cn`)
- Chinese (Traditional) (`zh-tw`)
- Hindi (`hi`)
- Russian (`ru`)
- Thai (`th`)
- Vietnamese (`vi`)

Manual entries in `strings.csv` take priority over Roblox automatic translation whenever both are enabled.

---

## How to add a string

1. Change or add the English text in `src/`.
2. Run the string scanner to find strings that have no matching row in `src/localization/*.csv`:
   ```sh
   python3 scripts/list-strings.py
   ```
   Pass `--check` to exit with status `1` if any uncovered string is found (note that the known unmatchable dynamic patterns listed below still appear in the report until refactored).
3. Add the new row(s) to [src/localization/strings.csv](../src/localization/strings.csv):
   - Use the exact final runtime `Source` text (including `\n`, double spaces, and case).
   - If the code runs `string.upper(...)` on the string, add an UPPER-CASE row too.
   - Leave `Context` empty unless scoping to an Instance path.
   - Fill all 10 locale columns, preserving every `{...}` placeholder verbatim.
   - Keep `Key` unique (for example `area.subarea.slug`).
4. Validate the CSV before committing:
   ```sh
   lune run tests/lune/localization.luau
   ```
   This checks for malformed CSV, missing required columns, empty translations, mismatched or invalid parameters (including Roblox's no-mixed-numbered-and-named rule), and duplicate `(Source, Context)` or `Key` rows.

## How to add a new language

1. Look up the exact Roblox locale column code in [Supported language codes](https://create.roblox.com/docs/production/localization/language-codes) (for example `ru` or `vi`).
2. Add the new column header to the right of `ko` in [src/localization/strings.csv](../src/localization/strings.csv) and translate every row.
3. Add the new code to `EXPECTED_LOCALES` in [tests/lune/localization.luau](../tests/lune/localization.luau).
4. Run `lune run tests/lune/localization.luau` and verify the build with Rojo.
5. Also add the store name and description translation in [docs/STORE_LISTING.md](STORE_LISTING.md) and Creator Hub → **Localization → Experience Info**.

---

## How to test a language in Roblox Studio

1. Start Rojo and sync the project so `LocalizationService.strings` (a `LocalizationTable` with 645 entries) is present in the place.
2. In Roblox Studio, open the **Test** menu (or **Plugins / Test** toolbar) and open **Player Emulator** ([Testing modes](https://create.roblox.com/docs/studio/testing-modes)).
3. Tick **Enable Test Profile**.
4. Set **Locale** to any of the 10 supported codes (for example `es`, `pt`, `fr`, `de`, `ja`, `ko`).
5. Start a Play solo session and walk through:
   - Lobby signs, pad prompt, chooser (Map → Side → Kaiju/City), and the "How to play" picture guide
   - Commander HUD, factory shop (Units / Drive / Weapons / Ruins), build-gun tray, core repair, tactical map, settings drawer, and touch controls (use **Device Emulator** set to a phone such as iPhone SE / iPhone 14 to catch clipped buttons)
   - Kaiju HUD, energy bar, evolution picker, pack button, and results card
6. To stress-test button widths quickly, turn on **Pseudolocalization** or **Text Elongation** in Player Emulator / Localization settings on a phone-sized viewport.

---

## What is NOT covered (and smallest code fixes)

Because `AutoLocalize` matches whole rendered label strings, a handful of strings in `src/` are assembled dynamically at runtime in ways a static CSV cannot cover cleanly. No files under `src/` were edited for this pass; below is every uncovered or fragile location with the smallest Luau change that would make it localisable.

| File & line | Runtime problem | Smallest code fix |
| --- | --- | --- |
| [HudController.luau:68-78](../src/client/Controllers/HudController.luau#L68-L78) | `getControlsSummary()` joins a variable list of control hints with `"  •  "` on keyboard/gamepad into one `TextLabel`. | Replace the single concatenated label with a `UIListLayout` of individual `TextLabel` chips (one per control hint), so each hint matches its own CSV row. |
| [HudController.luau:593-606](../src/client/Controllers/HudController.luau#L593-L606), [RoundService.luau:93,102,107,121](../src/server/Services/RoundService.luau#L93-L121) | `resultsCard.body.Text` joins `winReason`, optional MVP callout lines (`Top Wrecker: Player (1200 dmg)`), and the solo difficulty line with `\n` into one label; `RoundService` also bakes `dmg` and `"Commander"` into the MVP string. | Render `winReason`, each MVP row, and the solo difficulty notice as separate `TextLabel`s inside `resultsCard`, and pass structured `{ name, value }` MVP fields so the client formats `Top Wrecker: {1} ({2:int} dmg)` cleanly. |
| [QueueController.luau:58-87](../src/client/Controllers/QueueController.luau#L58-L87), [101-137](../src/client/Controllers/QueueController.luau#L101-L137), [165-177](../src/client/Controllers/QueueController.luau#L165-L177) | `listOf(names)` joins arbitrary player DisplayNames with commas, `" and "`, and `" and N more"`; `wishWords()` appends `" So does/do ..."` onto the previous sentence; `missedWish()` prepends `"{other} drew {city}. "` ahead of `"{kaiju} is {kind}. Starts in {s}s"` in one `foot` label. | Split the lobby status card's `body` and `foot` into separate `TextLabel` lines (one for your pick, one for rivals/tie notice, one for map vote, one for countdown) and show rival count (`{1:int} others also picked this — one will be drawn`) instead of English comma-list grammar. |
| [BattleScreenController.luau:120,130](../src/client/Controllers/BattleScreenController.luau#L120-L130) | Concatenates `"{name}  {who}"` (two spaces) into a single `TextLabel`. Partially covered by `{1:translate}  {2:translate}`, but breaks if a player's DisplayName contains two consecutive spaces. | Put the city/kaiju name and the status/player name in two side-by-side `TextLabel`s inside each row frame. |
| [ChooserController.luau:529-534](../src/client/Controllers/ChooserController.luau#L529-L534) | Appends `"\nLEFT STICK: move   {1}: choose   {2}: back"` onto the multi-line `HINT[step]` text. Covered today via 4 extra combined CSV rows, which duplicate the hints. | Put the gamepad legend in its own footer `TextLabel` below `hint`. |
| [UnitShopController.luau:50,59](../src/client/Controllers/UnitShopController.luau#L50-L59) | Builds `string.format("%ss and room for 5 units", ...)` using an English `-s` plural suffix. Covered today by adding both concrete strings (`Gunships...` and `Attack subs...`), but fragile if new units are added. | Use two explicit complete strings (one for Storm Island, one for The Deep) instead of appending `"s"` in `string.format`. |
| [GuideController.luau:368-369](../src/client/Controllers/GuideController.luau#L368-L369) | Strips `(%d/%d)` via Lua pattern and prepends `"✓  "` onto the step title. Covered via `✓  {1:translate}` plus uncounted title rows. | Put `"✓"` in a small left icon label and keep the step title in its own `TextLabel`. |
| [EvacuationController.luau:147](../src/client/Controllers/EvacuationController.luau#L147), [EvolutionController.luau:311-313](../src/client/Controllers/EvolutionController.luau#L311-L313), [PresenceController.luau:138-140](../src/client/Controllers/PresenceController.luau#L138-L140), [UnitShopController.luau:372-376,405-407](../src/client/Controllers/UnitShopController.luau#L372-L407) | Splice device-specific control phrases (`Tap the screen` / `Press anything`, `TAP: CALL BACK` / `G: CALL BACK`, etc.) into a larger template. All current combinations are expanded in `strings.csv`, but adding a control variant multiplies CSV rows. | Render key/button badges with `Buttons.CreateCap` beside plain action text, or keep each full sentence as a literal rather than splicing sub-phrases. |
| [TurretService.luau:703](../src/server/Services/TurretService.luau#L703), [InteractController.luau:84](../src/client/Controllers/InteractController.luau#L84) | `TurretService` derives `displayName` by regex-splitting camelCase `profile.Id` (`"MachineGun"` → `"Machine Gun"`), and `InteractController` upper-cases `prompt.ObjectText`. All current outputs (`MACHINE GUN`, `MINIGUN`, `CANNON`, `ROCKET`, `FACTORY`, `TUTORIAL`, `WATCH`, `YOUR UNIT`, `SUBMARINE`, `HELICOPTER`, `BUGGY`) are covered in `strings.csv`. | Give each turret profile an explicit `DisplayName` field in `TurretDefinitions.luau` so `scripts/list-strings.py` can track it automatically. |
| Studio `.rbxm`/`.rbxmx` assets & 3D textures | Any text baked into textures or meshes inside `src/world/` cannot be reached by `AutoLocalize` or `scripts/list-strings.py`. | Keep world signs as `SurfaceGui` `TextLabel`s (with `AutoLocalize = true`), as `LobbyDeck.luau` already does, rather than baking English words into textures. |

Also note what `scripts/list-strings.py` cannot detect statically: runtime `string.upper()`/`string.lower()` applied in a different file from where the string was declared, multi-helper concatenations across functions, indirect `string.format()` templates, and text inside Studio `.rbxm`/`.rbxmx` binaries.

---

## Length flags (>40% longer than English)

Phone buttons and HUD chips have fixed widths, so translations significantly longer than English can clip or wrap awkwardly. The table below counts every row where the translated text (excluding `{...}` tokens) is more than **40% longer** than the English source and at least 4 characters wider. Because Japanese and Korean full-width glyphs are roughly 1.8× as wide as Latin letters, the rightmost column also checks visual width on short UI labels (English ≤ 20 chars).

| Locale | Total >40% longer (char count) | Short UI ≤20 chars (>40% char count) | Short UI ≤20 chars (>40% visual width) |
| --- | ---: | ---: | ---: |
| `es` | 57 | 44 | 44 |
| `pt` | 51 | 43 | 43 |
| `fr` | 91 | 77 | 77 |
| `de` | 35 | 29 | 29 |
| `it` | 51 | 41 | 41 |
| `pl` | 41 | 33 | 33 |
| `tr` | 56 | 50 | 50 |
| `id` | 38 | 35 | 35 |
| `ja` | 0 | 0 | 19 |
| `ko` | 0 | 0 | 9 |

### Highest-risk short buttons & HUD labels to check on a phone

Check these first in Studio's Device Emulator (phone layout) and enable `TextScaled` (with a `UITextSizeConstraint`) on any fixed-width button that clips:

| English source | Longest translations (>40% longer) |
| --- | --- |
| `FIRE` | `es` `DISPARAR`, `pt` `ATIRAR` |
| `AIM` | `es` `APUNTAR`, `de` `ZIELEN` |
| `UP` / `DOWN` | `fr` `MONTER` / `DESCENDRE`, `tr` `YUKARI` / `AŞAĞI`, `de` `RUNTER` |
| `USE` | `fr` `UTILISER`, `de` `NUTZEN`, `tr` `KULLAN` |
| `TAP` | `fr` `TOUCHER`, `pl` `STUKNIJ`, `de` `TIPPEN` |
| `FLY` | `de` `FLIEGEN`, `id` `TERBANG` |
| `NEXT` | `es` `SIGUIENTE`, `fr` `SUIVANT`, `pt` `PRÓXIMO`, `de` `WEITER` |
| `BACK` | `it` `INDIETRO`, `id` `KEMBALI`, `fr` `RETOUR`, `de` `ZURÜCK`, `es`/`pt` `VOLVER`/`VOLTAR` |
| `BUY\n{1:int}` | `es`/`pt` `COMPRAR\n{1:int}`, `fr` `ACHETER\n{1:int}`, `de` `KAUFEN\n{1:int}`, `it` `COMPRA\n{1:int}` |
| `REBUILD\n{1:int}` | `es`/`pt` `RECONSTRUIR\n{1:int}`, `fr` `RECONSTRUIRE\n{1:int}`, `it` `RICOSTRUISCI\n{1:int}` |
| `GUN` / `Gun\n{1:int}` | `de` `GESCHÜTZ`, `it` `CANNONE` / `Mitraglia\n{1:int}`, `pl` `Karabin\n{1:int}`, `tr` `Makineli\n{1:int}`, `ja` `マシンガン\n{1:int}` |
| `THUNDER` | `tr` `GÖK GÜRÜLTÜSÜ` (13 chars — highest overflow risk on the kaiju round touch button; shorten to `YILDIRIM` or `GÖK GÜR.` if it clips) |
| `CORES` / `UNITS` / `SHOP` | `tr` `ÇEKİRDEKLER`, `fr` `BOUTIQUE`, `de` `EINHEITEN`, `pl` `JEDNOSTKI`, `tr` `BİRLİKLER` |
| `LIVE` / `LOST` | `fr` `EN DIRECT`, `de` `GEFALLEN`, `pl` `NA ŻYWO` |
| `THE DEEP` | `es` `LAS PROFUNDIDADES`, `fr` `LES PROFONDEURS`, `pt` `AS PROFUNDEZAS` |
| `YOU'RE NEXT!` / `YOU WON!` | `de` `DU BIST ALS NÄCHSTES DRAN!` / `DU HAST GEWONNEN!`, `fr` `TU ES LE PROCHAIN !`, `pt` `VOCÊ VAI NA PRÓXIMA!`, `id` `GILIRANMU BERIKUTNYA!` |
| `OUT OF SIGHT` | `pl` `POZA ZASIĘGIEM WZROKU`, `id` `HILANG DARI PANDANGAN`, `tr` `GÖZDEN KAYBOLDUN` |
| `TOWN` | `pl` `MIASTECZKO`, `id` `KOTA KECIL`, `fr` `VILLAGE` |
