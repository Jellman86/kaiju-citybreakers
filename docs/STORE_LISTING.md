# Store listing and metadata

> **Applied on 2026-12-26 with version 34:** the English description and the ten translated ones, which now name both games and the round length. The names and the picture of The Deep are from version 30. Genre, promotional text, icon and the other new pictures are still open. If Roblox refuses a translation with error code 0, wait a minute and send that language alone: it is a rate limit.

Ready-to-paste store copy, genre pick, visual audit, translations, and Creator Hub / Open Cloud mapping for **Kaiju Citybreakers** (universe `10609698937`, start place `137103245194702`).

Every gameplay fact below was checked against `src/shared/Config.luau`, `MapRoster.luau`, `KaijuRoster.luau`, `CityCoreContract.luau`, `UnitContract.luau`, `WeaponContract.luau`, and `TransportService.luau`. Everything not taken directly from Roblox's published docs is labelled as a **hypothesis** with an observable measure.

## Research basis (Roblox primary docs)

- **Discovery and search** ([Discovery](https://create.roblox.com/docs/discovery)): Roblox ranks Home recommendations (**Recommended for You**) on post-click engagement signals — led by Play-Through Rate (PTR), First Play Bounce Rate, Play Days per User, and Playtime per User — rather than keywords alone. Search now uses semantic search across officially supported languages for natural-language queries alongside exact title matching. Misleading metadata, giveaway titles, or non-unique metadata reduce exposure.
- **Name and description rules** ([Create and publish games and places](https://create.roblox.com/docs/production/publishing/publish-games-and-places)): Keep the name consistent over time; avoid repeating words or stuffing irrelevant keywords; decorate with emojis cautiously if at all. Summarise the core game in the first sentence and weave relevant search words into natural sentences. A beta **Promotional Text** field also exists in Game Details.
- **Genres and subgenres** ([Genres](https://create.roblox.com/docs/production/publishing/experience-genres)): Genres appear on the game page and feed Charts sorts. You can change genres **only once every 30 days**, and Roblox audits and reclassifies inaccurate selections.
- **Icons** ([Icons](https://create.roblox.com/docs/production/publishing/experience-icons)): Square image, at least `512×512` px; scales down to `150×150` px in places, so silhouettes and contrast must stay legible when small. Broad-audience content rules forbid bloodshed, violent contact, horrifying features, firearm crosshairs, firearms pointed at the viewer or another character, and weapons near sensitive real-world locations.
- **Thumbnails and video previews** ([Thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails)): Up to 10 images or videos (`16:9`, ideally `1920×1080` px; Home Page uploads under 3 MB). Avoid placing essential text or visual elements near the **bottom**, where player count and metadata overlays can cover them. **Home Page thumbnail personalisation** requires 2–5 active thumbnails and lifted qualified PTR by +8.5% on average (up to +50%) in Roblox's testing. Video previews (up to 3 uploads/month) must show genuine gameplay with no spoken voice-over or promotional claims, and are **not supported on Xbox, PlayStation, or VR**.
- **Events and update announcements** ([Experience events and updates](https://create.roblox.com/docs/production/promotion/experience-events)): Update announcements have a **60-character limit** and can be sent at most once every 3 days. Up to 10 ongoing or upcoming Experience Events can run on the detail page.
- **Social links** ([Social media links](https://create.roblox.com/docs/production/promotion/social-media-links)): Up to 3 links from 7 types (Facebook, Twitter, YouTube, Twitch, Discord, Guilded, Roblox community). Requires an age-verified 16+ creator and is **only visible to age-verified users aged 16+**. Never put raw external URLs or invite codes inside the game or description.
- **Localised store metadata** ([Add translations](https://create.roblox.com/docs/production/localization/add-translations)): Name, description, icon, and up to 10 thumbnails can be translated per language under **Localization → Translate → Information** (or via Open Cloud).

---

## Experience name (limit: 50 characters)

The current name is `Kaiju Citybreakers`. The brand stays intact in all three options:

| Option | Text | Characters | Trade-off |
| --- | --- | --- | --- |
| 1 | `Kaiju Citybreakers` | 18 / 50 | Cleanest pure brand name. Best once word-of-mouth searches drive traffic, but misses players who search "giant monster" instead of "kaiju". |
| 2 *(Recommended)* | `Kaiju Citybreakers: Giant Monster Battle` | 40 / 50 | Keeps the exact brand first, adds high-intent plain words ("Giant Monster", "Battle") that fit semantic and exact search for ages 9–15, has no spam or emojis, and translates cleanly under 50 characters in all 10 languages. |
| 3 | `Kaiju Citybreakers [The Deep]` | 29 / 50 | Signals the new underwater map update in the title, but tempts frequent renaming when future maps ship (which Roblox warns reduces discoverability under older names). |

**Pick:** **Option 2 — `Kaiju Citybreakers: Giant Monster Battle`**.
*Hypothesis:* Adding "Giant Monster Battle" raises Search impressions and Play-Through Rate among 9–15 year olds who do not search the word "kaiju", without hurting repeat recall of "Kaiju Citybreakers". Measure via Creator Analytics → Acquisition (Search impressions and PTR) over 28 days; revert to Option 1 if Search PTR drops or if the subtitle truncates awkwardly on mobile tiles.

---

## Experience description (English, ready to paste — 971 / 1,000 characters)

```text
Play as a giant monster smashing cities, or team up as a City Commander with jetpacks, tanks and airstrikes to stop it!

BE THE KAIJU
Stomp across Storm Island as Brontide or Tecton, or dive into The Deep as Maelgrim. Smash buildings for energy, sweep your beam or hurl rocks, unleash thunder, quakes or whirlpools, call your pack and evolve. Break every city core to win.

BE A CITY COMMANDER
Pick your city and defend it from rooftops with your jetpack. Capture and place guns, build tanks, gunships and attack subs at your factory, then pilot them yourself. Unlock rifles, rockets and a laser pointer to call in bombers. Aim for the kaiju's yellow spots!

GOOD TO KNOW
- Solo play on either side, or up to 6 players (1 kaiju vs up to 4 commanders)
- 2 maps: Storm Island and The Deep under glass domes
- 2 games: Core Attack or Total Destruction
- Rounds last up to 19 minutes
- Phone, tablet, PC and console
- Open "How to play" in the lobby for a quick picture guide
```

Why this replaces the current live description:

- Updates round length from "about 7 minutes" to **up to 19 minutes** (`RoundLength`: 11 minutes and one for each city, or two for each in Total Destruction).
- Names the two games to vote for.
- Adds the second map (**The Deep** under glass domes), the third kaiju (**Maelgrim**), **attack subs**, choosing a city, and the four commander weapons (including the **laser pointer** airstrike).
- Drops the apologetic "early test version" footer, which can discourage clicks on the detail page (*hypothesis*: measure detail-page PTR before and after).
- Keeps natural sentences with zero keyword lists, zero hashtags, and zero references to third-party films or games.

---

## Genre and subgenre

From Roblox's current published taxonomy ([Genres](https://create.roblox.com/docs/production/publishing/experience-genres)):

- **Recommended Genre:** **Survival**
- **Recommended Subgenre:** **1 vs All**

Roblox defines **Survival** as *"Games where the objective is for players to survive, escape, or defeat something that is threatening them"* and **1 vs All** as *"Games where players have different roles and a win condition. Typically one player is 'it' and the others need to escape or defeat them."* That matches Kaiju Citybreakers' asymmetric 1-kaiju vs up to 4-commanders core loop directly, which lowers the risk of Roblox reclassifying the genre on audit.

**Alternative to consider:** **Action** → **Battlegrounds & Fighting** (*"Games focused on combat between two or more characters. They often feature a variety of different combat mechanics"*). That sort has heavier traffic, though most entries are PvP brawlers rather than asymmetric city-defence games. Because genre changes carry a **30-day cooldown**, commit to **Survival → 1 vs All** first; *hypothesis*: Survival / 1 vs All converts better for asymmetric monster-chase players than competing head-to-head in Action battlegrounds (measure via Charts / Acquisition traffic and D1 retention).

---

## Icon and thumbnails review

### Honest review of existing files in `assets/store/`

All six existing images meet Roblox's technical specs (`icon.png` is `1024×1024` PNG; all five thumbnails are `1920×1080` JPEG) and follow Roblox's broad-audience content guidelines (no blood, no firearm crosshairs, no weapons aimed at the viewer). Their visual effectiveness varies:

| File | Verdict | Honest assessment |
| --- | --- | --- |
| `icon.png` | **Usable, can be stronger** | Bold purple/white silhouette of Brontide with lightning horns and bright city skyline behind. Weakness: it is a direct crop of `thumb-2-brontide.jpg` (so the icon and thumb 2 repeat the same picture), and at `150×150` px Brontide's dark snout blends slightly into its dark chest. Take a fresh close-up with brighter contrast on the face/eyes and lightning, or show a tiny flying jetpack silhouette near Brontide's horns so scale reads even at tiny icon size. |
| `thumb-1-jetpack.jpg` | **Strong — keep #1** | Immediately explains the game without words: a tiny Roblox commander on a jetpack hovering over skyscrapers facing giant rock monster Tecton in the street. Bright daylight, clear scale, clear fantasy. Minor blemish: the single floating brown rubble block on the right edge looks slightly stray; a future retake with a blaster trail or a tank on the road below would be even stronger. |
| `thumb-2-brontide.jpg` | **Solid, slightly static** | Great scale read (Brontide looming between towers with two helicopters overhead and tiny cars below). Weakness: duplicates `icon.png` and shows Brontide standing still rather than mid-attack. Keep temporarily until replaced by an active destruction shot or retake `icon.png` separately. |
| `thumb-3-beam.jpg` | **Weak — replace** | Shot from behind Brontide's shoulder, hiding the monster's face completely. The beam washes out pure white against the sky and bright building facade, and there is no visible rubble or collapsing tower at impact. Retake from a 3/4 front-side street angle showing Brontide's face, purple lightning beam, and a skyscraper actively cracking and shedding debris. |
| `thumb-4-tecton.jpg` | **Weak — replace** | Static street portrait of Tecton doing nothing, with almost no human/vehicle scale cue (only one tiny car) and a blown-out white glare rectangle in the bottom-left corner. Tecton already stars in `thumb-1-jetpack.jpg`. Replace with **The Deep** and **Maelgrim**. |
| `thumb-5-maelgrim.jpg` | **New, shown second** | Maelgrim among the coral outside Pearl Haven's dome, with attack subs overhead and the city behind it. Taken on 2026-12-25 to replace the old picture of the lobby statues, which left out Maelgrim and The Deep. |

### Recommended thumbnail order (5 images + optional video preview)

1. **Asymmetric scale clash (Storm Island):** Keep `thumb-1-jetpack.jpg` (jetpack commander facing Tecton across city towers).
2. **The Deep & Maelgrim (done, `thumb-5-maelgrim.jpg`):** Wide 16:9 shot of **Maelgrim** rising beside a glowing underwater glass dome (such as Pearl Haven), angler lure bright against the deep blue sea floor, with a commander or attack sub in the foreground. This instantly shows the game has two very different worlds.
3. **Kaiju destruction in action (replaces `thumb-3-beam.jpg`):** 3/4 front shot of **Brontide** sweeping its purple beam into a mid-collapse skyscraper with flying debris and dust, face clearly visible.
4. **Commander vehicles & firepower (replaces `thumb-4-tecton.jpg`):** A commander piloting a tank or gunship firing on a kaiju's glowing weak spot while bombers pass overhead (keep camera angled away from gun muzzles so no weapon points at the viewer, and hide any crosshair).
5. **Pack & evolution finale:** An evolved kaiju surrounded by its glowing pack advancing on a glowing city core plaza with city turrets firing back.
6. **Optional 15–25 s gameplay video preview:** Fast cuts of smashing a skyscraper, jetpacking to a roof, driving a tank, and diving into The Deep. No voice-over, no promo text; remember Xbox and PlayStation players only see static image thumbnails, so thumbnails #1–#5 must carry the page on their own.

**Home Page thumbnail personalisation:** Upload 3–4 distinct candidates (under 3 MB each) to the **Home Page** tab and keep them all active together so Roblox can match each player segment (for example: Jetpack vs Tecton, Maelgrim in The Deep, Brontide Beam Destruction, Tank & Gunship Defence). Add plain **alt text** on each detail-page thumbnail for accessibility.

---

## Update notes, Promotional Text, events, and social links

### Update announcement (limit: 60 characters, max once every 3 days)

- For The Deep / Maelgrim launch:
  `New map The Deep! Play as Maelgrim under domed sea cities!` *(58 / 60)*
- For launching the 10-language update alongside The Deep:
  `Now in 10 languages + underwater map The Deep & Maelgrim!` *(57 / 60)*
- Short gameplay hook:
  `Pick your city, fly jetpacks & fight Maelgrim in The Deep!` *(58 / 60)*

### Promotional Text (beta field in Game Details)

`New underwater map: The Deep & Maelgrim!` *(40 chars)*

### Experience Event draft (Engagement → Events & Updates)

- **Title:** `The Deep Has Opened!`
- **Subtitle:** `New underwater map, new kaiju Maelgrim & attack subs`
- **Description:** `Dive to the sea floor in our brand-new map, The Deep! Defend four glass-domed cities with attack subs and sea drones, or play as Maelgrim and drag whole squads into your whirlpool. Works solo or with friends.`

### Social links (Engagement → Social Links)

Roblox allows up to **3 links** (from Roblox community, YouTube, Discord, Twitter/X, Twitch, Facebook, Guilded), **only if the creator is 16+ age-verified**, and **only visible to age-verified users aged 16+**. Because Kaiju Citybreakers targets **ages 9–15**, most players will **not** see external social links on the page.

- **Best first link:** A free **Roblox Community (Group)** once created — Roblox highlights Groups directly on the Game Details page as the native community space.
  - Suggested Link Title: `Join the Kaiju Citybreakers Group`
- **If adding a YouTube channel (gameplay clips/trailers for 16+ / parents):**
  - Suggested Link Title: `Watch gameplay clips & updates`
- **If adding a Discord server (for 16+ testers/bug reports):**
  - Suggested Link Title: `Join the 16+ tester community`
- Never mention external URLs, Discord invite codes, or email addresses inside the game or description (prohibited by Roblox Community Standards).

---

## Translated name and description (all 10 languages)

All names are under Roblox's **50-character limit** and keep `Kaiju Citybreakers` recognisable at the front. All descriptions are under **1,000 characters** (even counting `\r\n` line breaks). *Note: no native speaker has reviewed these translations yet.*

### Spanish (`es`)

- **Name (40 / 50):** `Kaiju Citybreakers: Batalla de Monstruos`
- **Description (979 / 1,000):**

```text
¡Juega como un monstruo gigante que destruye ciudades o únete como Comandante con jetpacks, tanques y bombardeos para detenerlo!

SÉ EL KAIJU
Arrasa Storm Island con Brontide o Tecton, o sumérgete en The Deep con Maelgrim. Destroza edificios por energía, dispara tu rayo o lanza rocas, usa truenos, terremotos o remolinos, llama a tu manada y evoluciona. Rompe todos los núcleos para ganar.

SÉ COMANDANTE
Elige tu ciudad y defiéndela desde los tejados con tu jetpack. Captura y coloca cañones, fabrica tanques, helicópteros y submarinos de ataque, y pilótalos tú mismo. Desbloquea rifle, cohetes y láser para llamar bombarderos. ¡Apunta a los puntos brillantes!

DATOS ÚTILES
- Solo en cualquier bando o hasta 6 jugadores (1 kaiju vs hasta 4 comandantes)
- 2 mapas: Storm Island y The Deep bajo cúpulas de cristal
- 2 modos: Ataque al núcleo o Destrucción total
- Partidas de hasta 19 minutos
- Móvil, tablet, PC y consola
- Abre "Cómo jugar" en el lobby para ver la guía visual
```

### Portuguese — Brazil (`pt`)

- **Name (39 / 50):** `Kaiju Citybreakers: Batalha de Monstros`
- **Description (964 / 1,000):**

```text
Jogue como um monstro gigante destruindo cidades ou vire Comandante com jetpacks, tanques e ataques aéreos para detê-lo!

SEJA O KAIJU
Invada Storm Island com Brontide ou Tecton, ou mergulhe em The Deep com Maelgrim. Destrua prédios por energia, dispare seu raio ou lance pedras, solte trovões, tremores ou redemoinhos, chame sua matilha e evolua. Quebre todos os núcleos para vencer.

SEJA COMANDANTE
Escolha sua cidade e defenda os telhados com seu jetpack. Capture e coloque canhões, fabrique tanques, helicópteros e submarinos de ataque, e pilote você mesmo. Desbloqueie rifle, foguetes e laser para chamar bombardeiros. Mire nos pontos brilhantes!

BOM SABER
- Solo em qualquer lado ou até 6 jogadores (1 kaiju contra até 4 comandantes)
- 2 mapas: Storm Island e The Deep sob domos de vidro
- 2 modos: Ataque ao núcleo ou Destruição total
- Partidas de até 19 minutos
- Celular, tablet, PC e console
- Abra "Como jogar" no lobby para o guia rápido com imagens
```

### French (`fr`)

- **Name (39 / 50):** `Kaiju Citybreakers : Combat de Monstres`
- **Description (998 / 1,000):**

```text
Incarne un monstre géant qui détruit des villes, ou défends-les en Commandant avec jetpack, chars et frappes aériennes !

SOIS LE KAIJU
Fonce sur Storm Island avec Brontide ou Tecton, ou plonge dans The Deep avec Maelgrim. Détruis des immeubles pour ton énergie, tire ton rayon ou lance des rochers, déclenche tonnerre, séismes ou tourbillons, appelle ta meute et évolue. Brise tous les cœurs pour gagner.

SOIS COMMANDANT
Choisis ta ville et défends-la depuis les toits avec ton jetpack. Capture et pose des tourelles, fabrique chars, hélicos et sous-marins d'attaque, puis pilote-les. Débloque fusil, roquettes et laser pour appeler les bombardiers. Vise les points brillants !

BON À SAVOIR
- Solo des deux côtés ou jusqu'à 6 joueurs (1 kaiju vs 4 commandants max)
- 2 cartes : Storm Island et The Deep sous dômes de verre
- 2 modes : Attaque des cœurs ou Destruction totale
- Manches jusqu'à 19 minutes
- Mobile, tablette, PC et console
- Ouvre « Comment jouer » au lobby pour le guide illustré
```

### German (`de`)

- **Name (36 / 50):** `Kaiju Citybreakers: Monster-Schlacht`
- **Description (986 / 1,000):**

```text
Spiel als Riesenmonster und zerstöre ganze Städte, oder halte es als Kommandant mit Jetpack, Panzern und Luftschlägen auf!

SEI DER KAIJU
Zieh als Brontide oder Tecton über Storm Island oder tauch als Maelgrim in The Deep ab. Zerstöre Gebäude für Energie, feure deinen Strahl oder wirf Felsen, nutze Donner, Beben oder Strudel, ruf dein Rudel und entwickle dich weiter. Brich alle Kerne zum Sieg.

SEI KOMMANDANT
Wähl deine Stadt und verteidige sie per Jetpack von den Dächern. Erobere und bau Geschütze, fertige Panzer, Helis und Kampf-U-Boote in deiner Fabrik und steuere sie selbst. Hol dir Gewehr, Raketen und Laser für Bomber. Ziel auf die leuchtenden Stellen!

GUT ZU WISSEN
- Solo auf beiden Seiten oder bis zu 6 Spieler (1 Kaiju gegen bis zu 4 Kommandanten)
- 2 Karten: Storm Island und The Deep unter Glaskuppeln
- 2 Spielarten: Kernangriff oder Totale Zerstörung
- Runden bis 19 Minuten
- Handy, Tablet, PC und Konsole
- Schau in der Lobby bei „So geht's“ in die Bildanleitung
```

### Italian (`it`)

- **Name (39 / 50):** `Kaiju Citybreakers: Battaglia di Mostri`
- **Description (968 / 1,000):**

```text
Gioca come un mostro gigante che distrugge città, oppure fermalo da Comandante con jetpack, carri armati e raid aerei!

SII IL KAIJU
Scatenati su Storm Island con Brontide o Tecton, o tuffati in The Deep con Maelgrim. Distruggi edifici per avere energia, spara il raggio o lancia rocce, usa tuoni, terremoti o vortici, chiama il branco ed evolvi. Distruggi tutti i nuclei per vincere.

SII COMANDANTE
Scegli la tua città e difendila dai tetti con il jetpack. Cattura e piazza cannoni, costruisci carri, elicotteri e sottomarini d'assalto, poi pilotali tu stesso. Sblocca fucile, lanciarazzi e laser per chiamare i bombardieri. Mira ai punti luminosi!

DA SAPERE
- Solo su entrambi i lati o fino a 6 giocatori (1 kaiju vs fino a 4 comandanti)
- 2 mappe: Storm Island e The Deep sotto cupole di vetro
- 2 modalità: Assalto ai nuclei o Distruzione totale
- Round fino a 19 minuti
- Telefono, tablet, PC e console
- Apri "Come si gioca" nella lobby per la guida illustrata
```

### Polish (`pl`)

- **Name (34 / 50):** `Kaiju Citybreakers: Bitwa Potworów`
- **Description (957 / 1,000):**

```text
Graj jako wielki potwór niszczący miasta albo zatrzymaj go jako Dowódca z plecakiem odrzutowym, czołgami i nalotami!

BĄDŹ KAIJU
Ruszaj na Storm Island jako Brontide lub Tecton albo zanurkuj w The Deep jako Maelgrim. Burz budynki po energię, strzelaj promieniem lub ciskaj głazami, wywołuj grom, wstrząsy lub wir, wzywaj stado i ewoluuj. Rozbij wszystkie rdzenie miast, by wygrać.

BĄDŹ DOWÓDCĄ
Wybierz miasto i broń go z dachów z plecakiem odrzutowym. Przejmuj i stawiaj działa, buduj czołgi, śmigłowce bojowe i łodzie podwodne w fabryce, a potem sam je prowadź. Odblokuj karabin, wyrzutnię rakiet i laser do wzywania bombowców. Celuj w świecące punkty!

WARTO WIEDZIEĆ
- Solo po obu stronach albo do 6 osób (1 kaiju kontra do 4 dowódców)
- 2 mapy: Storm Island i The Deep pod szklanymi kopułami
- 2 tryby: Atak na rdzenie lub Totalne zniszczenie
- Rundy trwają do 19 minut
- Telefon, tablet, PC i konsola
- Sprawdź „Jak grać” w lobby, by zobaczyć poradnik
```

### Turkish (`tr`)

- **Name (38 / 50):** `Kaiju Citybreakers: Dev Canavar Savaşı`
- **Description (944 / 1,000):**

```text
Şehirleri yıkan dev bir canavar ol ya da jetpack, tank ve hava saldırılarıyla onu durduran bir Komutan!

KAIJU OL
Brontide veya Tecton ile Storm Island'ı sars, ya da Maelgrim ile The Deep'e dal. Enerji için binaları yık, ışınını ateşle veya kaya yağdır; gök gürültüsü, deprem ya da girdap kullan, sürünü çağır ve evrimleş. Kazanmak için tüm şehir çekirdeklerini kır.

KOMUTAN OL
Şehrini seç ve jetpack'inle çatılardan savun. Topları ele geçirip yerleştir, fabrikanda tank, saldırı helikopteri ve denizaltı üretip kendin sür. Tüfek, roketatar ve bombardıman uçağı çağıran lazeri aç. Kaiju'nun parlayan noktalarına nişan al!

BİLMEN GEREKENLER
- İki tarafta da tek başına ya da 6 kişiye kadar oyna (1 kaiju, en fazla 4 komutan)
- 2 harita: Storm Island ve cam kubbeli The Deep
- 2 oyun modu: Çekirdek saldırısı veya Tam yıkım
- Turlar en fazla 19 dakika sürer
- Telefon, tablet, PC ve konsol
- Kısa resimli rehber için lobide "Nasıl oynanır"a bak
```

### Indonesian (`id`)

- **Name (39 / 50):** `Kaiju Citybreakers: Pertarungan Monster`
- **Description (968 / 1,000):**

```text
Jadilah monster raksasa penghancur kota, atau hentikan ia sebagai Komandan dengan jetpack, tank, dan serangan udara!

JADI KAIJU
Hancurkan Storm Island sebagai Brontide atau Tecton, atau selami The Deep sebagai Maelgrim. Runtuhkan gedung untuk energi, tembakkan sinar atau lempar batu, lepaskan petir, gempa, atau pusaran air, panggil kawananmu, lalu berevolusi. Hancurkan semua inti kota untuk menang.

JADI KOMANDAN
Pilih kotamu dan bertahanlah dari atap dengan jetpack. Rebut dan pasang meriam, buat tank, helikopter tempur, dan kapal selam serang di pabrik, lalu kemudikan sendiri. Buka senapan, peluncur roket, dan laser pemanggil pengebom. Bidik titik bercahaya kaiju!

INFO PENTING
- Solo di kedua sisi atau hingga 6 pemain (1 kaiju vs hingga 4 komandan)
- 2 peta: Storm Island dan The Deep di bawah kubah kaca
- 2 mode: Serangan inti atau Hancurkan semua
- Ronde hingga 19 menit
- HP, tablet, PC, dan konsol
- Cek "Cara bermain" di lobi untuk panduan bergambar
```

### Japanese (`ja`)

- **Name (29 / 50):** `Kaiju Citybreakers：巨大モンスターバトル`
- **Description (450 / 1,000):**

```text
巨大モンスターになって街を破壊するか、ジェットパックや戦車、爆撃で街を守る司令官になるか！

カイジュウ側
Storm IslandでBrontideやTectonとして暴れ回り、海底マップ「The Deep」ではMaelgrimで戦おう。建物を壊してエネルギーを集め、ビームや岩投げ、雷・地震・渦潮を発動。仲間を呼び出して進化し、すべてのシティコアを破壊すれば勝利！

司令官側
守る街を選び、ジェットパックで屋上へ。砲台を制圧・設置し、工場で戦車・ガンシップ・攻撃潜水艦を作って自分で操縦しよう。ライフルやロケット、爆撃機を呼ぶレーザーポインターも解禁可能。光る弱点を狙え！

プレイ情報
・どちら側でもソロOK！最大6人対戦（カイジュウ1対司令官最大4人）
・2マップ：Storm Island と海底ガラスドーム都市 The Deep
・2つのモード：コアアタックと全面破壊
・1ラウンド最大19分
・スマホ、タブレット、PC、ゲーム機対応
・ロビーの「遊び方」でイラストガイドを確認できます
```

### Korean (`ko`)

- **Name (29 / 50):** `Kaiju Citybreakers: 거대 몬스터 배틀`
- **Description (535 / 1,000):**

```text
도시를 부수는 거대 몬스터가 되거나, 제트팩과 탱크, 폭격으로 도시를 지키는 지휘관이 되어 보세요!

카이주 플레이
Storm Island에서 Brontide나 Tecton으로 질주하고, 해저 맵 The Deep에서는 Maelgrim으로 싸우세요. 건물을 부숴 에너지를 모으고, 빔과 바위 투척, 천둥·지진·소용돌이를 날리며 무리를 불러 진화하세요. 모든 도시 코어를 부수면 승리합니다.

지휘관 플레이
지킬 도시를 고르고 제트팩으로 옥상에서 방어하세요. 포탑을 점령·배치하고 공장에서 탱크, 건십, 공격 잠수함을 만들어 직접 조종하세요. 소총, 로켓 런처, 폭격기를 부르는 레이저 포인터도 열 수 있어요. 빛나는 약점을 노리세요!

알아 두기
- 어느 진영이든 솔로 가능, 최대 6인 플레이(카이주 1 vs 지휘관 최대 4)
- 2개 맵: Storm Island와 유리 돔 해저 도시 The Deep
- 2개 모드: 코어 공격, 완전 파괴
- 라운드 최대 19분
- 폰, 태블릿, PC, 콘솔 지원
- 로비의 '게임 방법'에서 그림 가이드를 볼 수 있어요
```

---

## Where to enter each field (Creator Hub & Open Cloud)

All Creator Hub paths start at [Creator Dashboard](https://create.roblox.com/dashboard/creations) → **Kaiju Citybreakers**. Open Cloud endpoints use `https://apis.roblox.com` with header `x-api-key` (or OAuth 2.0) and were verified against Roblox's Open Cloud reference docs ([Places](https://create.roblox.com/docs/cloud/reference/Place), [Universes](https://create.roblox.com/docs/cloud/reference/Universe), [Icons and thumbnails guide](https://create.roblox.com/docs/cloud/guides/experience-icons-and-thumbnails), [Localization API](https://create.roblox.com/docs/cloud/reference/features/localization)).

| Item | Creator Hub page | Open Cloud endpoint | Required scope(s) |
| --- | --- | --- | --- |
| **Source Name & Description** | **Publish Settings → Game Details** (or Start Place → **Basic Settings**) | `PATCH /cloud/v2/universes/{universeId}/places/{placeId}?updateMask=displayName,description` *(Note: `PATCH /cloud/v2/universes/{universeId}` explicitly does **not** update name or description.)* | `universe.place:write` |
| **Promotional Text (beta)** | **Publish Settings → Game Details** | No documented Open Cloud field (set in Creator Hub / Studio Publish window) | — |
| **Genre & Subgenre** | **Publish Settings → Game Details** | No documented Open Cloud endpoint (set in Creator Hub; 30-day change cooldown) | — |
| **Source Icon** | **Configurations → Places → Start Place → Icon** | Upload image via `POST /assets/v1/assets`, then `PATCH /assets/v1/assets/{placeId}?updateMask=icon` | `asset:read`, `asset:write` |
| **Detail Page Thumbnails & Alt Text** | **Configurations → Places → Start Place → Thumbnails → Experience Detail Page** | Upload images via `POST /assets/v1/assets`, then `PATCH /assets/v1/assets/{placeId}?updateMask=previews` | `asset:read`, `asset:write` |
| **Home Page Thumbnails & Personalisation** | **Configurations → Places → Start Place → Thumbnails → Home Page** | `POST /thumbnail-personalization-api/v1/universes/{universeId}/thumbnails/uploads`, then `POST .../personalization/create` (or `/update`) | `universe.thumbnail:read`, `universe.thumbnail:write` |
| **Video Previews** | **Configurations → Places → Start Place → Videos** | Upload in Creator Hub (3/month quota); approved video IDs can then be included in `homepageThumbnailIds` | `universe.thumbnail:write` (activation only) |
| **Translated Name & Description** | **Audience → Localization → Translate → Information** (first add languages under **Languages**) | `PATCH /legacy-game-internationalization/v1/supported-languages/games/{gameId}` and `PATCH /legacy-game-internationalization/v1/name-description/games/{gameId}` | `legacy-universe:manage` |
| **Translated Icon & Thumbnails** | **Audience → Localization → Translate → Information** | `POST /legacy-game-internationalization/v1/game-icon/games/{gameId}/language-codes/{languageCode}` and `POST .../game-thumbnails/games/{gameId}/language-codes/{languageCode}/image` | `legacy-universe:manage` |
| **Social Links** | **Engagement → Social Links** | `PATCH /cloud/v2/universes/{universeId}?updateMask=robloxGroupSocialLink,youtubeSocialLink,...` | `universe:write` |
| **Experience Events & Update Announcements** | **Engagement → Events & Updates** (old updates link inside Create form for 60-char updates) | No documented Open Cloud endpoint (set in Creator Hub) | — |
| **Content Ratings Questionnaire** | **Publish Settings → Content ratings** | Read-only via Open Cloud (`universe.content-maturity:read`); must be submitted in Creator Hub | — |
