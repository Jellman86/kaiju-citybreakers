# Store listing and metadata

> **Applied on 2026-12-28 with version 37:** the description in English and ten languages, the new icon, six new detail pictures and four new home-page pictures. Genre, promotional text and announcement are still open, and only the owner can do those. What was learned on the way:
>
> - Icon and detail pictures go together in one `PATCH` of `assets/v1/assets/137103245194702?updateMask=icon,previews`, and it has to be sent as `multipart`. As JSON it answers 404.
> - Translations go one language to a call. Five at once all came back with error code 0, the rate limit.
> - Home-page pictures are uploaded first and then switched on as a set with `personalization/create`, which starts their statistics afresh.

> **For version 38** the texts are in [listing-v38.json](../assets/store/listing-v38.json): the same as for 37 but for the second line, which is about flying, and new update notes. The icon is new as well, and there is a video.
>
> **Applied on 2026-12-28 with version 38:** the texts in all eleven languages and the icon. Spanish was refused twice by the text filter (error code 20) for its line about waking a nest and sending the flyers out, and went through as "allies with wings"; error code 19 means longer than 1,000 characters. For the icon alone the `PATCH` needs `assetId` in its body too. Still open, and the owner's: promotional text, announcement, event and the video.

> **For version 37** the texts to use are in [listing-v37.json](../assets/store/listing-v37.json), in all eleven languages, and the plan round them is in [MARKETING.md](MARKETING.md). What follows is how the version 36 listing was made.

> **Applied on 2026-12-27 with version 36:** the English description and the ten translated ones, which now name all three maps and Perigon, and a picture of Perigon on The Moon as the second of six. The names are from version 30. Genre, promotional text and icon are still open. If Roblox refuses a translation with error code 0, wait a minute and send that language alone: it is a rate limit. Error code 20 means its text filter refused a word; Turkish went through once "sıçra" (leap) became "zıpla" (jump).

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

## Experience description (English, ready to paste — 996 / 1,000 characters)

```text
Play as a giant monster smashing cities, or team up as a City Commander with jetpacks, tanks and airstrikes to stop it!

BE THE KAIJU
Stomp across Storm Island as Brontide or Tecton, dive into The Deep as Maelgrim, or leap over The Moon as Perigon, the grey alien. Smash buildings for energy, fire your beam, hurl rocks, call your pack and evolve. Break every city core to win.

BE A CITY COMMANDER
Pick your city and defend it from rooftops with your jetpack. Place guns, build tanks, gunships, attack subs and moon rovers at your factory, then pilot them yourself. Unlock rifles, rockets and a laser that calls in bombers. Aim for the kaiju's yellow spots!

GOOD TO KNOW
- Solo play on either side, or up to 6 players (1 kaiju vs up to 4 commanders)
- 3 maps: Storm Island, The Deep and The Moon, with low gravity
- 2 games: Core Attack or Total Destruction
- Rounds last up to 19 minutes
- Phone, tablet, PC and console
- Open "How to play" in the lobby for a quick picture guide
```

What changed for the moon:

- Names the third map (**The Moon**, with its low gravity) and the fourth kaiju (**Perigon**, a working name until the family picks one).
- Adds **moon rovers** to the vehicles. The list of each kaiju's own special attack made way for it, to stay under 1,000 characters.
- Round length is still **up to 19 minutes** (`RoundLength`: 11 minutes and one for each city, or two for each in Total Destruction).
- No keyword lists, no hashtags, and no mention of anybody else's films or games.

---

## Badges

Ten, all free. The game knows them by the names in the first column (`src/server/Services/BadgeBook.luau`); what players read is only on Roblox. The pictures are made from the game's own models by [assets/blender/badges](../assets/blender/badges/README.md) and are in `exports/models/badges/`.

| Key | Name | What it says | Badge ID |
| --- | --- | --- | --- |
| `First` | First Battle | Play a round to the end. From then on the game knows you, and skips the lessons. | 3992022811569712 |
| `Saved` | City Saved | Win a round as a commander. | 1857287361615780 |
| `Smashed` | City Smasher | Win a round as the kaiju. | 938209186975847 |
| `Grown` | Fully Grown | Evolve your kaiju three times in one round. | 3675273158723836 |
| `Pilot` | Ace Pilot | Hit the kaiju from a plane you are flying. | 1381899765724232 |
| `Climber` | Climb It! | Climb onto a kaiju and set off a bomb on its back. | 1291650901884849 |
| `Nest` | Nest Waker | Wake a sky nest as the kaiju. | 1730238873348805 |
| `Treasure` | Treasure Hunter | Be the first to reach a treasure out in the wild. | 2272403269104123 |
| `Deep` | Deep Diver | Play a round to the end in The Deep. | 4022541819289758 |
| `Moon` | Moon Landing | Play a round to the end on The Moon. | 2252939305100053 |

- Five are free in a day (GMT), and each one more costs 100 Robux. They are made with `POST /legacy-badges/v1/universes/{universeId}/badges` as `multipart`, always with `expectedCost` 0, which Roblox refuses if it would cost anything. Scope: `legacy-universe.badge:manage-and-spend-robux`.
- They are in English only. Names and descriptions can be translated with `PATCH /legacy-game-internationalization/v1/badges/{badgeId}/name-description/language-codes/{languageCode}`.
- A badge that has been given out cannot be taken back, and its number is in the game. Change the words of one rather than making another.

---

## Genre and subgenre

From Roblox's current published taxonomy ([Genres](https://create.roblox.com/docs/production/publishing/experience-genres)):

- **Recommended Genre:** **Survival**
- **Recommended Subgenre:** **1 vs All**

Roblox defines **Survival** as *"Games where the objective is for players to survive, escape, or defeat something that is threatening them"* and **1 vs All** as *"Games where players have different roles and a win condition. Typically one player is 'it' and the others need to escape or defeat them."* That matches Kaiju Citybreakers' asymmetric 1-kaiju vs up to 4-commanders core loop directly, which lowers the risk of Roblox reclassifying the genre on audit.

**Alternative to consider:** **Action** → **Battlegrounds & Fighting** (*"Games focused on combat between two or more characters. They often feature a variety of different combat mechanics"*). That sort has heavier traffic, though most entries are PvP brawlers rather than asymmetric city-defence games. Because genre changes carry a **30-day cooldown**, commit to **Survival → 1 vs All** first; *hypothesis*: Survival / 1 vs All converts better for asymmetric monster-chase players than competing head-to-head in Action battlegrounds (measure via Charts / Acquisition traffic and D1 retention).

---

## Icon and thumbnails review

### What versions 38 and 39 change

- **Icon:** `icon.png` is drawn now: Maelgrim over a street at night, a bus in its jaws, two jets. The scripts are in [assets/blender/icon](../assets/blender/icon/README.md). The bus is empty, nobody is hurt and no gun points at anybody.
- **Picture 4 (on the page since version 39):** `thumb-4-jets.jpg`, FLY A JET!, in the place of NEW TREASURES: a jet pulling away from Brontide over the city at sunset. The words are put on by [words.swift](../assets/store/words.swift).
- **Video:** 27 seconds of the running game with its own sound: a tower falls, the beam, a jet flying at Brontide, the dome bursts and floods, a jet on the island and one on The Moon. The camera is free in some shots, which Roblox [recommends](https://create.roblox.com/docs/production/publishing/thumbnails); the aiming cross is painted out, and nothing else is changed. No voice, no claims, nobody's name in the picture. It is not in the repository. **Only the owner can upload it**, once version 38 is live, as it shows what is new there: [creations](https://create.roblox.com/dashboard/creations) → Kaiju Citybreakers → Configurations → Places → the start place → Videos. Three uploads a month, and refused ones count. PlayStation and Xbox do not show it.

### The set for version 37

Every picture is the running game. Three have two or three words on them, because most people see them at the size of a stamp. `icon.png` is 1024 by 1024, the rest 1920 by 1080 and under 3 MB.

| Order | File | What it is there to say |
| --- | --- | --- |
| Icon | `icon.png` | A huge face, and somebody tiny flying at it. |
| 1 | `thumb-1-jetpack.jpg` | One commander on a jetpack against a giant between the towers: the whole game in one look. |
| 2 | `thumb-2-climb.jpg` | CLIMB IT! The thing to do that other kaiju games do not have. |
| 3 | `thumb-3-monster.jpg` | BE THE MONSTER. You can play the other side. |
| 4 | `thumb-4-treasure.jpg` | NEW TREASURES. What this version adds. |
| 5 | `thumb-5-maelgrim.jpg` | The Deep: another world, and another monster. |
| 6 | `thumb-6-moon.jpg` | A dome on the moon bursting. The critic's favourite of the lot. |

They replace four that repeated the icon, hid the kaiju's face or showed it standing about. Still worth making one day: a tank or gunship picture.

**Home Page thumbnail personalisation:** Upload 3–4 distinct candidates (under 3 MB each) to the **Home Page** tab and keep them all active together so Roblox can match each player segment (for version 37: 1, 2, 5 and 6). Add plain **alt text** on each detail-page thumbnail for accessibility.

---

## Update notes, Promotional Text, events, and social links

### Update announcement (limit: 60 characters, max once every 3 days)

- `New map The Moon! Leap over whole cities as the grey alien!` *(59 / 60)*
- `Everything looks new! Plus The Moon, moon rovers & Perigon!` *(59 / 60)*
- `Low gravity! Drive moon rovers & cable the kaiju down!` *(54 / 60)*

### Promotional Text (beta field in Game Details)

`New map: The Moon, low gravity & a grey alien kaiju!` *(52 chars)*

### Experience Event draft (Engagement → Events & Updates)

- **Title:** `The Moon Is Open!`
- **Subtitle:** `New map, new kaiju, low gravity and moon rovers`
- **Description:** `Jump to The Moon, our newest map! Leap over whole cities as Perigon, the grey alien, and lift cars and tanks into the air. Or defend four domed cities with moon rovers, hoppers and gunships that cable the kaiju to the ground. Works solo or with friends.`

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
- **Description (997 / 1,000):**

```text
¡Juega como un monstruo gigante que destruye ciudades o únete como Comandante con jetpacks, tanques y bombardeos para detenerlo!

SÉ EL KAIJU
Arrasa Storm Island con Brontide o Tecton, sumérgete en The Deep con Maelgrim o salta por la Luna con Perigon, el alien gris. Destroza edificios por energía, dispara tu rayo, lanza rocas, llama a tu manada y evoluciona. Rompe todos los núcleos para ganar.

SÉ COMANDANTE
Elige tu ciudad y defiéndela desde los tejados con tu jetpack. Coloca cañones, fabrica tanques, helicópteros, submarinos y rovers lunares, y pilótalos tú mismo. Desbloquea rifle, cohetes y láser para llamar bombarderos. ¡Apunta a los puntos brillantes!

DATOS ÚTILES
- Solo en cualquier bando o hasta 6 jugadores (1 kaiju vs hasta 4 comandantes)
- 3 mapas: Storm Island, The Deep y la Luna (poca gravedad)
- 2 modos: Ataque al núcleo o Destrucción total
- Partidas de hasta 19 minutos
- Móvil, tablet, PC y consola
- Abre "Cómo jugar" en el lobby para ver la guía visual
```

### Portuguese — Brazil (`pt`)

- **Name (39 / 50):** `Kaiju Citybreakers: Batalha de Monstros`
- **Description (990 / 1,000):**

```text
Jogue como um monstro gigante destruindo cidades ou vire Comandante com jetpacks, tanques e ataques aéreos para detê-lo!

SEJA O KAIJU
Invada Storm Island com Brontide ou Tecton, mergulhe em The Deep com Maelgrim ou salte pela Lua com Perigon, o alienígena cinza. Destrua prédios por energia, dispare seu raio, lance pedras, chame sua matilha e evolua. Quebre todos os núcleos para vencer.

SEJA COMANDANTE
Escolha sua cidade e defenda os telhados com seu jetpack. Coloque canhões, fabrique tanques, helicópteros, submarinos e veículos lunares, e pilote você mesmo. Desbloqueie rifle, foguetes e laser para chamar bombardeiros. Mire nos pontos brilhantes!

BOM SABER
- Solo em qualquer lado ou até 6 jogadores (1 kaiju contra até 4 comandantes)
- 3 mapas: Storm Island, The Deep e a Lua, com pouca gravidade
- 2 modos: Ataque ao núcleo ou Destruição total
- Partidas de até 19 minutos
- Celular, tablet, PC e console
- Abra "Como jogar" no lobby para o guia rápido com imagens
```

### French (`fr`)

- **Name (39 / 50):** `Kaiju Citybreakers : Combat de Monstres`
- **Description (997 / 1,000):**

```text
Incarne un monstre géant qui détruit des villes, ou défends-les en Commandant avec jetpack, chars et frappes aériennes !

SOIS LE KAIJU
Fonce sur Storm Island avec Brontide ou Tecton, plonge dans The Deep avec Maelgrim ou bondis sur la Lune avec Perigon, l'alien gris. Détruis des immeubles pour ton énergie, tire ton rayon, lance des rochers, appelle ta meute et évolue. Brise tous les cœurs pour gagner.

SOIS COMMANDANT
Choisis ta ville et défends-la depuis les toits avec ton jetpack. Pose des tourelles, fabrique chars, hélicos, sous-marins et rovers lunaires, puis pilote-les. Débloque fusil, roquettes et laser pour appeler les bombardiers. Vise les points brillants !

BON À SAVOIR
- Solo des deux côtés ou jusqu'à 6 joueurs (1 kaiju vs 4 commandants max)
- 3 cartes : Storm Island, The Deep et la Lune
- 2 modes : Attaque des cœurs ou Destruction totale
- Manches jusqu'à 19 minutes
- Mobile, tablette, PC et console
- Ouvre « Comment jouer » au lobby pour le guide illustré
```

### German (`de`)

- **Name (36 / 50):** `Kaiju Citybreakers: Monster-Schlacht`
- **Description (999 / 1,000):**

```text
Spiel als Riesenmonster und zerstöre ganze Städte, oder halte es als Kommandant mit Jetpack, Panzern und Luftschlägen auf!

SEI DER KAIJU
Zieh als Brontide oder Tecton über Storm Island, tauch als Maelgrim in The Deep ab oder spring als Perigon, das graue Alien, über den Mond. Zerstöre Gebäude für Energie, feure deinen Strahl, wirf Felsen, ruf dein Rudel und entwickle dich weiter. Brich alle Kerne zum Sieg.

SEI KOMMANDANT
Wähl deine Stadt und verteidige sie per Jetpack von den Dächern. Bau Geschütze, fertige Panzer, Helis, U-Boote und Mondrover in deiner Fabrik und steuere sie selbst. Hol dir Gewehr, Raketen und Laser für Bomber. Ziel auf die leuchtenden Stellen!

GUT ZU WISSEN
- Solo auf beiden Seiten oder bis zu 6 Spieler (1 Kaiju gegen bis zu 4 Kommandanten)
- 3 Karten: Storm Island, The Deep und der Mond
- 2 Spielarten: Kernangriff oder Totale Zerstörung
- Runden bis 19 Minuten
- Handy, Tablet, PC und Konsole
- Schau in der Lobby bei „So geht's“ in die Bildanleitung
```

### Italian (`it`)

- **Name (39 / 50):** `Kaiju Citybreakers: Battaglia di Mostri`
- **Description (993 / 1,000):**

```text
Gioca come un mostro gigante che distrugge città, oppure fermalo da Comandante con jetpack, carri armati e raid aerei!

SII IL KAIJU
Scatenati su Storm Island con Brontide o Tecton, tuffati in The Deep con Maelgrim o salta sulla Luna con Perigon, l'alieno grigio. Distruggi edifici per avere energia, spara il raggio, lancia rocce, chiama il branco ed evolvi. Distruggi tutti i nuclei per vincere.

SII COMANDANTE
Scegli la tua città e difendila dai tetti con il jetpack. Piazza cannoni, costruisci carri, elicotteri, sottomarini e rover lunari, poi pilotali tu stesso. Sblocca fucile, lanciarazzi e laser per chiamare i bombardieri. Mira ai punti luminosi!

DA SAPERE
- Solo su entrambi i lati o fino a 6 giocatori (1 kaiju vs fino a 4 comandanti)
- 3 mappe: Storm Island, The Deep e la Luna, a bassa gravità
- 2 modalità: Assalto ai nuclei o Distruzione totale
- Round fino a 19 minuti
- Telefono, tablet, PC e console
- Apri "Come si gioca" nella lobby per la guida illustrata
```

### Polish (`pl`)

- **Name (34 / 50):** `Kaiju Citybreakers: Bitwa Potworów`
- **Description (990 / 1,000):**

```text
Graj jako wielki potwór niszczący miasta albo zatrzymaj go jako Dowódca z plecakiem odrzutowym, czołgami i nalotami!

BĄDŹ KAIJU
Ruszaj na Storm Island jako Brontide lub Tecton, zanurkuj w The Deep jako Maelgrim albo skacz po Księżycu jako Perigon, szary kosmita. Burz budynki po energię, strzelaj promieniem, ciskaj głazami, wzywaj stado i ewoluuj. Rozbij wszystkie rdzenie miast, by wygrać.

BĄDŹ DOWÓDCĄ
Wybierz miasto i broń go z dachów z plecakiem odrzutowym. Stawiaj działa, buduj czołgi, śmigłowce, łodzie podwodne i łaziki księżycowe w fabryce, a potem sam je prowadź. Odblokuj karabin, wyrzutnię rakiet i laser do wzywania bombowców. Celuj w świecące punkty!

WARTO WIEDZIEĆ
- Solo po obu stronach albo do 6 osób (1 kaiju kontra do 4 dowódców)
- 3 mapy: Storm Island, The Deep i Księżyc ze słabą grawitacją
- 2 tryby: Atak na rdzenie lub Totalne zniszczenie
- Rundy trwają do 19 minut
- Telefon, tablet, PC i konsola
- Sprawdź „Jak grać” w lobby, by zobaczyć poradnik
```

### Turkish (`tr`)

- **Name (38 / 50):** `Kaiju Citybreakers: Dev Canavar Savaşı`
- **Description (952 / 1,000):**

```text
Şehirleri yıkan dev bir canavar ol ya da jetpack, tank ve hava saldırılarıyla onu durduran bir Komutan!

KAIJU OL
Brontide veya Tecton ile Storm Island'ı sars, Maelgrim ile The Deep'e dal ya da gri uzaylı Perigon ile Ay'da zıpla. Enerji için binaları yık, ışınını ateşle, kaya fırlat, sürünü çağır ve evrimleş. Kazanmak için tüm şehir çekirdeklerini kır.

KOMUTAN OL
Şehrini seç ve jetpack'inle çatılardan savun. Toplar yerleştir, fabrikanda tank, saldırı helikopteri, denizaltı ve ay aracı üretip kendin sür. Tüfek, roketatar ve bombardıman uçağı çağıran lazeri aç. Kaiju'nun parlayan noktalarına nişan al!

BİLMEN GEREKENLER
- İki tarafta da tek başına ya da 6 kişiye kadar oyna (1 kaiju, en fazla 4 komutan)
- 3 harita: Storm Island, The Deep ve düşük yerçekimli Ay
- 2 oyun modu: Çekirdek saldırısı veya Tam yıkım
- Turlar en fazla 19 dakika sürer
- Telefon, tablet, PC ve konsol
- Kısa resimli rehber için lobide "Nasıl oynanır"a bak
```

### Indonesian (`id`)

- **Name (39 / 50):** `Kaiju Citybreakers: Pertarungan Monster`
- **Description (987 / 1,000):**

```text
Jadilah monster raksasa penghancur kota, atau hentikan ia sebagai Komandan dengan jetpack, tank, dan serangan udara!

JADI KAIJU
Hancurkan Storm Island sebagai Brontide atau Tecton, selami The Deep sebagai Maelgrim, atau lompati Bulan sebagai Perigon, si alien abu-abu. Runtuhkan gedung untuk energi, tembakkan sinar, lempar batu, panggil kawananmu, lalu berevolusi. Hancurkan semua inti kota untuk menang.

JADI KOMANDAN
Pilih kotamu dan bertahanlah dari atap dengan jetpack. Pasang meriam, buat tank, helikopter, kapal selam, dan kendaraan bulan di pabrik, lalu kemudikan sendiri. Buka senapan, peluncur roket, dan laser pemanggil pengebom. Bidik titik bercahaya kaiju!

INFO PENTING
- Solo di kedua sisi atau hingga 6 pemain (1 kaiju vs hingga 4 komandan)
- 3 peta: Storm Island, The Deep, dan Bulan bergravitasi rendah
- 2 mode: Serangan inti atau Hancurkan semua
- Ronde hingga 19 menit
- HP, tablet, PC, dan konsol
- Cek "Cara bermain" di lobi untuk panduan bergambar
```

### Japanese (`ja`)

- **Name (29 / 50):** `Kaiju Citybreakers：巨大モンスターバトル`
- **Description (501 / 1,000):**

```text
巨大モンスターになって街を破壊するか、ジェットパックや戦車、爆撃で街を守る司令官になるか！

カイジュウ側
Storm IslandではBrontideやTecton、海底マップ「The Deep」ではMaelgrim、重力の弱い月では不気味な灰色エイリアンPerigonで大暴れ。建物を壊してエネルギーを集め、ビームや岩投げ、雷・地震・渦潮、大ジャンプを発動。仲間を呼び出して進化し、すべてのシティコアを破壊すれば勝利！

司令官側
守る街を選び、ジェットパックで屋上へ。砲台を制圧・設置し、工場で戦車・ガンシップ・攻撃潜水艦・月面車を作って自分で操縦しよう。ライフルやロケット、爆撃機を呼ぶレーザーポインターも解禁可能。光る弱点を狙え！

プレイ情報
・どちら側でもソロOK！最大6人対戦（カイジュウ1対司令官最大4人）
・3マップ：Storm Island、海底ガラスドーム都市 The Deep、重力の弱い月
・2つのモード：コアアタックと全面破壊
・1ラウンド最大19分
・スマホ、タブレット、PC、ゲーム機対応
・ロビーの「遊び方」でイラストガイドを確認できます
```

### Korean (`ko`)

- **Name (29 / 50):** `Kaiju Citybreakers: 거대 몬스터 배틀`
- **Description (600 / 1,000):**

```text
도시를 부수는 거대 몬스터가 되거나, 제트팩과 탱크, 폭격으로 도시를 지키는 지휘관이 되어 보세요!

카이주 플레이
Storm Island에서는 Brontide나 Tecton, 해저 맵 The Deep에서는 Maelgrim, 중력이 약한 달에서는 으스스한 회색 외계인 Perigon이 되어 싸우세요. 건물을 부숴 에너지를 모으고, 빔과 바위 투척, 천둥·지진·소용돌이, 거대한 도약을 쓰며 무리를 불러 진화하세요. 모든 도시 코어를 부수면 승리합니다.

지휘관 플레이
지킬 도시를 고르고 제트팩으로 옥상에서 방어하세요. 포탑을 점령·배치하고 공장에서 탱크, 건십, 공격 잠수함, 월면차를 만들어 직접 조종하세요. 소총, 로켓 런처, 폭격기를 부르는 레이저 포인터도 열 수 있어요. 빛나는 약점을 노리세요!

알아 두기
- 어느 진영이든 솔로 가능, 최대 6인 플레이(카이주 1 vs 지휘관 최대 4)
- 3개 맵: Storm Island, 유리 돔 해저 도시 The Deep, 중력이 약한 달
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
