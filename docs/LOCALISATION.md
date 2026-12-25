# Localisation

> [!WARNING]
> **No native speaker has checked these translations yet.** The rows in [strings.csv](../src/localization/strings.csv) were written from the English by AI models. They have been looked at in the running game on a simulated small phone, where nothing is cut off, but nobody who speaks these languages has said whether they read well.

---

## How it works

*Kaiju Citybreakers* uses Roblox's built-in `AutoLocalize` pipeline and one small helper of our own:

1. All translations live in [src/localization/strings.csv](../src/localization/strings.csv), a standard Roblox `LocalizationTable` CSV with columns `Key,Source,Context,Example,es,pt,fr,de,it,pl,tr,id,ja,ko`.
2. [default.project.json](../default.project.json) mounts `src/localization` directly onto `LocalizationService`. When Rojo syncs or builds the place, it turns `strings.csv` into a `LocalizationTable` named `strings` as a direct child of `LocalizationService`.
3. Every `TextLabel` and `TextButton` in the game keeps `AutoLocalize = true` (the Roblox default). At runtime, Roblox matches each label's rendered `Text` against the `Source` column and swaps in the matching entry for the player's account locale.

4. Translations are often longer than the English, and Roblox does not make room for them. `TextFits`, `TextBounds` and `ContentText` all go on describing the English. [LocaleFit.luau](../src/client/LocaleFit.luau) looks each label's words up, measures them and lowers `TextSize` until they fit. Labels with `TextScaled` or `AutomaticSize` are left to Roblox, which does take the translation into account.
5. A label put together from several sentences matches no row as a whole. Those pass each sentence through `LocaleFit.Say(words)` first. It gives back the words unchanged in English.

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

[src/localization/strings.csv](../src/localization/strings.csv) holds one row for each thing the game says, across **10 target languages**:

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

1. Start Rojo and sync the project so `LocalizationService.strings` (a `LocalizationTable`) is present in the place.
2. In Roblox Studio, open the **Test** menu (or **Plugins / Test** toolbar) and open **Player Emulator** ([Testing modes](https://create.roblox.com/docs/studio/testing-modes)).
3. Tick **Enable Test Profile**.
4. Set **Locale** to any of the 10 supported codes (for example `es`, `pt`, `fr`, `de`, `ja`, `ko`).
5. Start a Play solo session and walk through:
   - Lobby signs, pad prompt, chooser (Map → Side → Kaiju/City), and the "How to play" picture guide
   - Commander HUD, factory shop (Units / Drive / Weapons / Ruins), build-gun tray, core repair, tactical map, settings drawer, and touch controls (use **Device Emulator** set to a phone such as iPhone SE / iPhone 14 to catch clipped buttons)
   - Kaiju HUD, energy bar, evolution picker, pack button, and results card
6. To stress-test button widths quickly, turn on **Pseudolocalization** or **Text Elongation** in Player Emulator / Localization settings on a phone-sized viewport.

---

## What is not covered

- **Names of players, keys and buttons** are never translated. Neither are Brontide, Tecton and Maelgrim.
- **Text inside pictures and models.** Keep world signs as `SurfaceGui` labels, as `LobbyDeck.luau` does.
- **What `scripts/list-strings.py` cannot see:** it reads the source, so it reports pieces of sentences whose whole form is in the table (`GUARDING`, `NEED {n} MORE`), and misses words that are changed to capitals in another file. What the guide, the tutorial and the briefing say is covered by `tests/lune/localization.luau`, which asks them for everything they can say.
- **Plurals.** Polish and Turkish rows are worded to avoid them ("budynki: 3").

To see the game in another language without the Player Emulator, give the table under `LocalizationService` another source language and put the translations in its `en-us` column, then set `StudioLocaleFit` to `true` on `LocalizationService` and press Play.
