# Asset register

City buildings and kaiju bodies are the project's own Blender work (see City kit and Kaiju bodies below); locomotion uses Roblox's built-in R15 avatar system. Four free Creator Store turret models are present as **provisional sanitized visual shells**, not as trusted gameplay packages. They must pass the turret system's physical-device and performance gates before production adoption.

Every external, Creator Store, commissioned, generated, or permissively licensed asset must be registered **before** it is added to the game source.

## Required fields

| Asset key | Type | In-game purpose | Creator/owner | Source URL or Roblox asset ID | Licence/permission | Cost | Local source | Modifications | Script/security inspection | Performance review | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| _Example only_ | Model | _What it solves_ | _Name_ | _URL/ID_ | _Exact terms_ | `£0` | _Path or N/A_ | _Summary_ | _Date/result_ | _Date/result_ | Candidate/Adopted/Removed |
| `turret_machine_gun_12380482817` | Model | Machine-gun turret silhouette | `ohloolookfanclone5` | [Roblox asset `12380482817`](https://create.roblox.com/store/asset/12380482817) | Creator Store listing reported public-domain/free; Open Use runtime availability verified; no purchase, subscription, royalty, revenue share, or earnings-triggered fee disclosed | `£0` | `src/world/KaijuFeelLab.rbxmx` | Removed imported behaviour; split the actual shell into body and gun groups; added an anchored-root `Motor6D` yaw/pitch rig, moving visual muzzle, capture contract, tag, and attributes | 2026-08-02: all imported executable/network/audio content stripped; `0` scripts/remotes/sounds remain | 28 body and 27 gun visual parts in a validated anchored-root assembly; physical-phone profiling pending | Retired in version 34: no gun uses it, though it is still in the captured world file |
| `turret_cannon_9448695191` | Model | Cannon turret silhouette | `flavietto2018` | [Roblox asset `9448695191`](https://create.roblox.com/store/asset/9448695191) | Creator Store listing reported public-domain/free; Open Use runtime availability verified; no purchase, subscription, royalty, revenue share, or earnings-triggered fee disclosed | `£0` | `src/world/KaijuFeelLab.rbxmx` | Removed imported behaviour; split the actual shell into body and gun groups; added an anchored-root `Motor6D` yaw/pitch rig, moving visual muzzle, capture contract, tag, and attributes | 2026-08-02: legacy seat/remotes unsuitable; all imported executable/network/audio content stripped; `0` scripts/remotes/sounds remain | 13 body and 37 gun visual parts in a validated anchored-root assembly; physical-phone profiling pending | Retired in version 34: no gun uses it, though it is still in the captured world file |
| `turret_minigun_6995846555` | Model | Minigun turret silhouette | `xXtroxlerXx` | [Roblox asset `6995846555`](https://create.roblox.com/store/asset/6995846555) | Creator Store listing reported public-domain/free; Open Use runtime availability verified; no purchase, subscription, royalty, revenue share, or earnings-triggered fee disclosed | `£0` | `src/world/KaijuFeelLab.rbxmx` | Removed imported behaviour; split the actual shell into body and gun groups; added an anchored-root `Motor6D` yaw/pitch rig, moving visual muzzle, capture contract, tag, and attributes | 2026-08-02: all imported executable/network/audio content stripped; `0` scripts/remotes/sounds remain | 7 body and 36 gun visual parts in a validated anchored-root assembly; physical-phone profiling pending | Retired in version 34: no gun uses it, though it is still in the captured world file |
| `turret_rocket_12381351019` | Model | Rocket turret silhouette | `ohloolookfanclone5` | [Roblox asset `12381351019`](https://create.roblox.com/store/asset/12381351019) | Creator Store listing reported public-domain/free; Open Use runtime availability verified; no purchase, subscription, royalty, revenue share, or earnings-triggered fee disclosed | `£0` | `src/world/KaijuFeelLab.rbxmx` | Removed 35 legacy/template scripts and other imported behaviour; split the actual shell into body and gun groups; added an anchored-root `Motor6D` yaw/pitch rig, moving visual muzzle, capture contract, tag, and attributes | 2026-08-02: all imported executable/network/audio content stripped; `0` scripts/remotes/sounds remain | 29 body and 31 gun visual parts in a validated anchored-root assembly; physical-phone profiling pending | Retired in version 34: no gun uses it, though it is still in the captured world file |
| `env_skyscraper_modular_a` | Model (`.blend`/`.glb`) | Hero modular city skyscraper (4 tiers, lobby colonnade, helipad roof) | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_Skyscraper_Modular_A.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 2,636 tris total (Base 456 / Mid 792 / Upper 792 / Roof 596), 146 KB `.glb`, Studio import pending | Ready for Studio import |
| `env_district_tower_b` | Model (`.blend`/`.glb`) | Terraced mid-rise with planted shelves and rooftop solar panels | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_DistrictTower_B.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 732 tris total, 46 KB `.glb`, Studio import pending | Ready for Studio import |
| `env_city_core_reactor` | Model (`.blend`/`.glb`) | Iconic Arc Turbine City Core landmark | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_CityCore_Reactor.blend` | Built, fixed tilted conduit alignment, visually inspected 2026-12-23 | N/A (geometry only, zero scripts) | 1,396 tris total (Base 500 / Core 896), 78 KB `.glb`, Studio import pending | Ready for Studio import |
| `env_bridge_pylon_a` | Model (`.blend`/`.glb`) | Cable-stayed coastal highway bridge pylon | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_BridgePylon_A.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 372 tris, 22 KB `.glb`, Studio import pending | Ready for Studio import |
| `env_city_tree_a` | Model (`.blend`/`.glb`) | Stylized park/avenue tree | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_CityTree_A.blend` | Built 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 104 tris, 9.8 KB `.glb`, Studio import pending | Ready for Studio import |
| `env_city_prop_streetkit` | Model (`.blend`/`.glb`) | Streetlamp, rooftop water tower, transit shelter, bollard | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/ENV_CityProp_StreetKit.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 456 tris combined (80 / 236 / 84 / 56), 30 KB `.glb`, Studio import pending | Ready for Studio import |
| `def_recon_transport_a` | Model (`.blend`/`.glb`) | 6×6 fast armored recon transport shell | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/DEF_ReconTransport_A.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 892 tris, 50 KB `.glb`, Studio import pending | Ready for Studio import |
| `def_arcade_heli_a` | Model (`.blend`/`.glb`) | Twin-turbine arcade helicopter shell (separate rotor pivots) | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (no external meshes/textures) | `£0` | `assets/blender/environment/DEF_ArcadeHeli_A.blend` | Built, fixed skid tips/swept fin/tail rotor tips, visually inspected 2026-12-23 | N/A (geometry only, zero scripts) | 960 tris total (Body 752 / MainRotor 132 / TailRotor 76), 56 KB `.glb`, Studio import pending | Ready for Studio import |
| `kj_tecton_blockout` | Model (`.blend`/`.glb`) | Original playable Kaiju roster blockout (*Tecton*, armored seismic quadruped) | Original project asset (procedural `bpy` via Blender MCP) | Original local source | Original project creation (100% original silhouette, zero franchise likeness) | `£0` | `assets/blender/kaiju/KJ_Tecton_Blockout.blend` | Built & visually inspected 2026-12-23 in Blender 5.3.1 | N/A (geometry only, zero scripts) | 548 tris, 36 KB `.glb`, rigging/animations pending | Superseded by Kaiju bodies below; never used in the game |

## Bendable cars

All rows: the traffic meshes below with bones added by `assets/studio/bend_cars.luau`, so that a car can crumple. Nothing else is new in them, and they use the same textures. Uploaded 2026-12-25 to the owner's Roblox account as private Mesh assets with Studio's `AssetService`; `£0`; no scripts can be contained in a mesh. Loaded by `PropKit.LoadBent`, and shown only when a car is thrown or trodden on, 14 trodden at most. Performance: seen only in Studio on a Mac, **not measured on an iPad**. Status: Adopted, provisional.

| Asset key | Mesh ID |
| --- | --- |
| `Taxi` | `79284044191107` |
| `Hatchback` | `83953577747025` |
| `TealSedan` | `96686823251828` |
| `Pickup` | `124083308006187` |
| `CreamCar` | `80856260065833` |
| `Sedan` | `130140757662251` |
| `OrangeVan` | `100455045801814` |
| `RedCar` | `109720127240546` |
| `Van` | `123291440472572` |
| `RedTruck` | `70957183368308` |
| `Bus` | `137743544244023` |

## Generated meshes (living island)

All rows: made for this project with Roblox Studio's built-in mesh generation (`generate_mesh`, December 2026) from original written prompts that name no brand, film, game or real vehicle; `£0`; owned by the generating Roblox account; no scripts can be contained in a mesh or texture. Each result was looked at in Studio before adoption. A sports coupe that resembled a real supercar and a mislabelled "station wagon" were rejected. Local source: the asset IDs in `src/shared/World/PropKit.luau`; the prompts were not archived. Performance: seen only in Studio on a Mac, **not measured on an iPad**. Status: Adopted, provisional.

| Asset key | Purpose | Mesh ID | Texture ID |
| --- | --- | --- | --- |
| `Hatchback` | Street traffic and parked vehicle | `116584887586455` | `80599901545860` |
| `Taxi` | Street traffic and parked vehicle | `124949599231809` | `81849872458894` |
| `Pickup` | Street traffic and parked vehicle | `73632426462487` | `120731061695790` |
| `Sedan` | Street traffic and parked vehicle | `96108089945810` | `91064165676643` |
| `Van` | Street traffic and parked vehicle | `127343086938340` | `70732677170209` |
| `RedCar` | Street traffic and parked vehicle | `104637287129407` | `129127412145273` |
| `TealSedan` | Street traffic and parked vehicle | `123326608481380` | `91034270116873` |
| `OrangeVan` | Street traffic and parked vehicle | `107295647567989` | `113406093551146` |
| `CreamCar` | Street traffic and parked vehicle | `78561160435065` | `110574142711663` |
| `RedTruck` | Street traffic and parked vehicle | `78320869157913` | `77257074691976` |
| `Bus` | Street traffic and parked vehicle | `72263804102852` | `134412478979179` |
| `Broadleaf` | Park and countryside tree | `96625328809801` | `87904335980323` |
| `Palm` | Harbour palm | `85802540320324` | `70417289135198` |
| `Pine` | Upland tree | `87062153773398` | `126411084876084` |

## City kit

All rows: original work for this project, generated by the Blender scripts in `assets/blender/citykit/` (procedural geometry and procedural textures, no outside meshes, photos or textures), December 2026; `£0`; uploaded to the project owner's Roblox account; no scripts can be contained. The game loads them through `src/world/CityKitMeshes.rbxmx` (189 meshes, each ID listed in `assets/blender/citykit/mesh_ids.json`) and `src/world/CityKitSheets.rbxm` (12 surface sheets). Rebuild with `package.py`, then `template.py`. The shipping container (`container.py`, model `129831115332619`, mesh `80565834495587`) is loaded through `PropKit`. Status: adopted; measured on a MacBook only, not on an iPad.

| Sheet | Upload ID | Window glow image | Texture pack |
| --- | --- | --- | --- |
| `Brick` | `111793015417479` | `120088341648317` | `96340257684337` |
| `Brutal` | `85990081426707` | `138307360887395` | `81419375584662` |
| `Deco` | `133642920407552` | `110540433031318` | `134326402421129` |
| `Factory` | `85848675620079` | `123907477892694` | `84998572899243` |
| `Office` | `140468010078632` | `101313419196579` | `130813968153139` |
| `Roof` | `112574302572870` | none | `133795024936082` |
| `Siding` | `74963779827511` | `140097355647368` | `107566028643013` |
| `Stucco` | `84346156708866` | `100901282012809` | `106612832848679` |
| `Tiles` | `76898045799204` | none | `81433934666440` |
| `Trim` | `75504441340755` | none | `128585596094603` |
| `Glass` | `75882160055727` | `117439174286460` | `93761411199368` |
| `Street` | `133090578752580` | `123685353508422` | `93756911404560` |

Mesh source uploads: Street `71637158193700`, PanelsA `71178077775608`, PanelsB `100885762083070`, Parts `105794215176922`, Boxes `101659745832198`. Shared prop swatch texture: `133335611291786`.

## Kaiju bodies

All rows: original work for this project, sculpted and painted by the Blender scripts in `assets/blender/kaiju/` (shapes, textures and glow are all computed; no outside meshes, photos, textures or characters), December 2026; `£0`; uploaded to the project owner's Roblox account; no scripts can be contained. The game loads them through `src/world/KaijuMeshes.rbxmx` (each ID listed in `assets/blender/kaiju/mesh_ids.json`) and `src/world/KaijuSheets.rbxm`. Rebuild with `run.py`, then `template.py`. About 34,000 triangles and two 1024-pixel sheets per kaiju. Status: adopted; seen in Studio on a MacBook only, **not measured on an iPad**.

| Sheet | Colour | Normal | Roughness | Glow image | Texture pack |
| --- | --- | --- | --- | --- | --- |
| `Brontide_Upper` | `109844245689585` | `126186794736520` | `138499192908220` | `79032747075048` | not stored yet: Roblox's upload limit refused it |
| `Brontide_Lower` | `105507966645585` | `128163592392633` | `125708758489845` | `87895003074329` | `90930905645707` |
| `Tecton_Upper` | `109710238848215` | `76279942418248` | `110382376201221` | `75169400520143` | `84278891222268` |
| `Tecton_Lower` | `84943846000879` | `75599020371294` | `105986196589055` | `139279661816263` | `125885829101333` |
| `Maelgrim_Upper` | `104895469447893` | `77116215089143` | `118863921987062` | `139384889481260` | not made |
| `Maelgrim_Lower` | `103037893569134` | `115374984773188` | `128592802829633` | `106518697305198` | not made |
| `Perigon_Upper` | `125462803428133` | `85147532681487` | `97766473797457` | `112690865783082` | not made |
| `Perigon_Lower` | `121997640735495` | `118546630834077` | `120692039618709` | `135273493891618` | not made |

Mesh source uploads: Brontide `131483479972282`, Brontide chest and head `100911894749874` (replaces those two meshes of the first), Tecton `125489293861927`, Maelgrim `118030917377252`, Perigon `91640694216842`.

## Props, weapons and creatures

All rows: original work for this project, modelled and painted by the Blender scripts in `assets/blender/props/` (geometry and textures are computed; no outside meshes, photos or textures), December 2026; `£0`; uploaded to the project owner's Roblox account. The meshes are kept in `src/world/Props.rbxm`. Not yet profiled on a physical device.

| Upload | Pieces (mesh IDs) | Textures |
| --- | --- | --- |
| `116783619266095` Citybreakers hero props | Stormwing `83058026653904`, glow `105255969977221`, right wing `94782431074073`, glow `107992448505235`, left wing `129113789383195`, glow `116736185174656`; Rumbler `79111846754460`; Jetpack `91196620213912`, glow `87082058156139`; GunWreck `124214912013217`; RolePad `117439702318447`, glow `90971421518796`; InfoBoard `138460328770441`, glow `120512024383371`; ButtonStand `126870889354436`, cap `112821145077818`; Stand `133451482449873`, glow `120297191432544` | `84355814408808`, `75193767470421`, `136853528473660`, `108712580845017` |
| `80595674855758` Citybreakers commander weapons | Blaster `133418099750531`, glow `120444481265017`; Longshot `70376041446613`, glow `120319237193769`; Launcher `70526545910065`, glow `129850235916305` | `75758409791823`, `78946847257875`, `80006258317509`, `92331103932774` |
| `88750322175741` Kaiju Citybreakers Arsenal | Buggy `78081574123055`, glow `94629856495267`; BuggyWheel `77168590424733`; GunArmour `122889053894192`, glow `83855607889067`; GunCoils `117319751682683`, glow `94951656707461`; GrowthFist `78889145763299`, glow `74887530582504`; GrowthCrystal `94126355091760`, glow `127506575520224`; GrowthPlate `91738955022913`; GrowthCore `137701956834113`, glow `113712681064846`; GrowthSpur `104031316976628`, glow `103439369291723`; GrowthRod `76461462813816`, glow `104967976198613`; Bomber `107351671294436`, glow `102653296501625`; Bomb `116281668788947` | `140245322381094`, `110528524595393`, `103398848393146`, `120875947147759` |
| `110468256203973` Kaiju Citybreakers Quarry machines | HaulTruck `108140497760392`, glow `84192987356058`; Excavator `96953470362869`, glow `131072253954361`; RockCrusher `90321939063336`, glow `121214868565413`; RockPile `106821236108910`; CutStone `110111152117394`; BrokenSlab `132737876755833` | `71611494616772`, `109824760765661`, `136071359583432`, `97986386325452` |
| `86991500115394` Kaiju Citybreakers Lobby | PlayGate `129142744918022`, glow `121819713919410`; ViewScope `106707435234732`, glow `101815788241342`; DeckSofa `118985804290283`; Planter `90290939799204`; DeckLamp `140407850077681`, glow `78139079678248`; BigScreen `83148949259325`, glow `140703425592870` | `91911163685725`, `90310730427700`, `137603421412055`, `129019144510262` |
| `84929054209725` Kaiju Citybreakers Harbour | ContainerShip `101170911316139`, glow `119550590540136`; DockCrane `131769881713670`, glow `83405113954898`; Tug `102663794437666`, glow `110135783442597`; Yacht `138754529244168`; Lighthouse `134337195188733`, glow `112476708303891`; Buoy `81475373812299`, glow `124860803477082` | `76871341702436`, `89425771956426`, `105520239876803`, `121881091444442` |
| `80269138401100` Kaiju Citybreakers Wildlife | Bird `111864337014144`, left wing `114192574268686`, right wing `139576223204260`; ReefFish `75806992416201`; DartFish `121402768087255`; Turtle `99815183704286`; Ray `78553929668168`, left wing `139212497087606`, right wing `76122319711427`; Jelly glow `107793036801189`; Whale `123350339107177`, tail `98188520789102` | `122414821893725`, `80425800860153`, `84322111746929`, `121881091444442` |
| `126980172082849` Laser pointer | Designator `96061295834303`, glow `133240295427548` | `86116377926247`, `106868206536038`, `91673181409974`, `128402232243478` |
| `98846447399939` Kaiju Citybreakers fleet | Skylark `99690613598918`, glow `138356778164597`; Gunship `136109113346820`, glow `94260539464534`; HeliBlades `109081589503177`; TailBlades `99319432370192`; Drone `92399440430613`, glow `122378495459505`; DroneBlades `74743471008888`; TankBody `78076916245777`, glow `115872423350133`; TankTop `135141478394035`; SiegeTop `71735211767378` (TankGun `119465271604869` and SiegeGun `116519868336961` are not used: their muzzles were closed) | `94078961549860`, `129528832193150`, `108047625368802`, `140733213446211` |
| `115675781768046` Kaiju Citybreakers yard | TankGun `125744995551077`; SiegeGun `119309771167496`; Maple `99685268874183` (loaded through `PropKit`) | `85445429920095`, `100306453057693`, `91321372750393`, `129561064095600` |
| `87383181256149` Kaiju Citybreakers Reef | CoralBrain `83028856313358`; CoralBranch `88501969003401`; CoralFan `70576171695823`; CoralTable `91830716395960`; CoralTube `125988645139822`; DomeCrown `135375509197931`, glow `129034991245249`; DomeFrame `127489618696280`; DomePane_A `131929291672666`; DomePane_B `125299336769776`; DomePane_C `74575100979275`; DomeSill `126970707868180`, glow `121347773133184`; ForgeCore `71533273739538`, glow `98234244109575`; HabPod `102521776007980`, glow `96701745561403`; KelpShort `129915539175394`; KelpTall `93216532545810`; LabCap `87032287330369`, glow `92784194193508`; LabDrum `119523435284683`, glow `133661952543982`; LabFoot `128494596688565`, glow `131239214208113`; PearlCore `77946382739626`, glow `100213722717380`; SeaGate `81645141524774`; SeaGate_Curtain `138951311748059`, glow `90433151390021`; SeaLamp `127729982882190`, glow `117438152612362`; Shipwreck `86269955303868`; Vent `112044305124562`, glow `137023166072151` | `105922523610205`, `100657056943145`, `98905383663290` |
| `98555525831128` Kaiju Citybreakers submarines | SeaBus `117587739561614`, glow `124835551509277`; SeaHawk `129148918401700`, glow `118192866538702`; SeaManta `139122411639549`, glow `127307461841983`; SeaScout `130383416495635`, glow `100243969176538`; SeaScrew `83095779097693` | `84064624775509`, `99186443028477`, `109708355905682` |
| `115749285600916` Kaiju Citybreakers sea floor rocks | ReefRock `78319110414647`; RiftRock `108127322460471` | `117827379674632`, `79578918621572`, `114493778005936` |
| `78660129738157` Kaiju Citybreakers landmarks | PylonCore `128138421270747`, glow `98842712311419`; SailCore `81609391240319`, glow `118687345636910`; ReactorCore `75986143666104`, glow `111865108303236`; LanternCore `114848752028867`, glow `139991450232234`; BastionCore `131061000553401`, glow `112692553799630`; CoolingTower `96526452377899`; Radome `138934138005460`, glow `74399986192586` | `78685282741418`, `115246508664755`, `101416747096800`, `91413982085981` |
| `130324563956135` Kaiju Citybreakers Forms (`SET=forms`) | BrontideFormA `88129273482675`, glow `86388242377017`; BrontideFormB `132905292664272`, glow `112740002660977`; BrontideFormC `119450620731851`, glow `140551032635991`; TectonFormA `126692819028989`, glow `101795097298041`; TectonFormB `89001614113943`, glow `80965733086430`; TectonFormC `129021131969124`, glow `91078325854239`; MaelgrimFormA `125009099934468`, glow `90962728902719`; MaelgrimFormB `95827572899738`, glow `128947092951510`; MaelgrimFormC `105602222474498`, glow `80544318221209` | `104184977688199`, `119251396215827`, `70939282606517`, `74728873491160` |
| `128979418962387` Kaiju Citybreakers Power Station (`SET=power`) | PowerStation `100494752708391`, glow `138949647776871` | `85700889680331`, `95825616312931`, `84131334198987`, `76841686629808` |
| `111298809178552` Kaiju Citybreakers Brood (`SET=brood`) | Cragling `103265301498224`, glow `126955539607170`; CraglingArm `100979086839384`, glow `121447171971514`; CraglingElder `90942452976114`, glow `84035578708718`; CraglingLeg `123173685055460`; RayElder `100883574826771`, glow `105977596127308`; RumblerElder `82144216188142`, glow `125534054743705`; Snapling `122674810496326`, glow `127525157500316`; SnaplingClaw `87487639999028`, glow `72753729085416`; SnaplingElder `79360068302775`, glow `132028452571814`; SnaplingLeg `73411008122363`; StormwingElder `116905320482854`, glow `110438468578566`; Zapling `127479629824723`, glow `127388134109514`; ZaplingElder `105977050127800`, glow `135646738066320`; ZaplingLeg `95395023700116` | `99161060249708`, `126389519577290`, `113081038514729`, `73118373286395` |
| `102466314026391` Kaiju Citybreakers Wild Places (`SET=wild`) | CoralArch `96675694602967`, glow `133067688316320`; Deer `87744298202826`, glow `140389372429208`; DeerLeg `124094673386347`; Flowers `133368941728412`, glow `138122786933253`; GiantAnemone `90695698512156`, glow `112427778005765`; GreatLily `116075045972522`, glow `86384850836903`; HeartTree `80950977601702`, glow `121978922807850`; LilyPads `93501525415503`, glow `79527214907117`; SmallAnemone `131730607471722`, glow `77060492018352`; StandingStone `80928247738679`, glow `116198918645675`; StoneGate `129746275438610`, glow `99606196113003`; WarshipBow `90085956287373`, glow `102826794927387`; WarshipStern `89626215367296`, glow `114154284105317` | `129983291926748`, `140130301692833`, `82888571359134`, `126389519577290` |
| `87080626195254` Kaiju Citybreakers battery (`SET=battery`) | AutoCannonBarrel `94185698591960`, glow `118387498158339`; AutoCannonCradle `129957948640061`, glow `107681712029706`; AutoCannonDrum `83303424040867`; AutoCannonTop `106245502975253`, glow `135384697775707`; FlakGun `122536091650634`, glow `139216422311060`; FlakTop `93855392043291`, glow `92119759430929`; GunBaseA `129627994856401`; GunBaseB `81279692745571`, glow `91046345841820`; GunBaseC `115812526886804`, glow `139519028975760`; HowitzerBarrel `126393741395375`; HowitzerCradle `71731154951124`; HowitzerTop `122295045505294`; LongGunBarrel `128670794144771`; LongGunCradle `114476825534503`; LongGunTop `131194981805826`, glow `105662921184013`; PodLauncher `107476129523054`; PodTop `107849244564990`; RackLauncher `123870945117227`, glow `123013030551046`; RackTop `128745668911758`, glow `104858631336203`; SentryGun `96549487667657`; SentryTop `76837338390549`; SiloBlock `126289560692092`, glow `97180829603966`; SiloHatch `112881635456064`; StormBarrels `107283041112494`; StormGun `126259869034453`, glow `97526758134784`; StormTop `93653625783670`, glow `99230060109324`; TwinGun `98842656996800`, glow `70857782400867`; TwinTop `87970091639767`, glow `134495836429543`; TwinWhirlGun `140510396456490`, glow `103417108772019`; TwinWhirlTop `133149124090674`, glow `138549985564485`; WhirlBarrels `114859086980524`; WhirlGun `91433802595161`; WhirlTop `81080151128681` | `77342788510733`, `134161971995872`, `126624928055973`, `76175894097533` |
| `123921010242200` Kaiju Citybreakers Moonbase (`SET=moonbase`), houses, domes and gates | MoonDomeCrown `137471974807506`, glow `126390501366242`; MoonDomeFrame `137475338666952`; MoonDomeSill `115272103530364`, glow `137610206538454`; MoonGarden `116419367877802`, glow `70394574612665`; MoonGarden_Glass `91731788555504`; MoonGate `133021952818083`, glow `91149789662317`; MoonGate_Curtain `111582258203745`; MoonHome `105616846939500`, glow `121196774877708`; MoonLamp `132835260143200`, glow `93000809457439`; MoonRocket `131692716480267`, glow `139781238599316`; MoonShed `80804556529164`, glow `96701103211074`; MoonTanks `139605858977734`, glow `136125624579482`; SpireCap `118014116419116`, glow `128621095420327`; SpireDrum `120793330259279`, glow `136991506944987`; SpireFoot `84642177308636`, glow `94098498316962` | `127044150129348`, `93966321083307`, `127818798369320`, `128808453034732` |
| `139122111996486` Kaiju Citybreakers Mooncity (`SET=mooncity`), the four cores and the power station of the moon | DishCore `99062909454939`, glow `115525383052302`; DrillCore `108767885209664`, glow `120688243000123`; GardenCore `117276938976967`, glow `82205668899807`; GardenCore_Glass `101116345988418`; GravityEngine `119942333978631`, glow `102820645116258`; RocketCore `113135436611543`, glow `86176703690647` | `124517364009075`, `133034284894379`, `113426391855269`, `128808453034732` |
| `88861086914997` Kaiju Citybreakers Moonfleet (`SET=moonfleet`), what commanders drive and fly there | Hopper `115217770824990`, glow `98327395490917`; MoonBomber `82936491966756`, glow `128604928612053`; MoonDrone `133666637940514`, glow `80052836189106`; MoonRover `138098796739644`, glow `80150372725133`; MoonTankBody `118733554420656`, glow `73334843024530`; MoonWheel `127790960829053`; TetherShip `119893153618900`, glow `106203919985229` | `78465404960147`, `123595944756282`, `126808604085831`, `128808453034732` |
| `86129024486294` Kaiju Citybreakers Strike Craft (`SET=strike`), what a laser pointer calls in The Deep and on The Moon. `MoonBomber` and `SeaManta` above are no longer used | StrikeSub `131677328860375`, glow `127890922465838`; OrbitShip `99382802743941`, glow `105014539926719`; OrbitGun `95636982798481`, glow `134713087970403` | `79182100454294`, `109592775882159`, `112627072528544`, `94595820009050` |
| `108924080108653` Kaiju Citybreakers Moonkin (`SET=moonkin`), what grows on Perigon, and its young | Gloamling `95725731388318`, glow `140551134576199`; GloamlingElder `105845166721692`, glow `113568271131788`; Greyling `127026059996642`, glow `109170966272910`; GreylingArm `135325222056406`; GreylingElder `76165504961178`, glow `80370469641462`; GreylingLeg `108104531951368`; PerigonFormA `108155936845778`, glow `104728531681513`; PerigonFormB `96150221102124`, glow `116776934225728`; PerigonFormC `85603555384217`, glow `107386842515887` | `133528670128573`, `99708813184795`, `89450823883260`, `128808453034732` |
| `106699303239422` Kaiju Citybreakers Moonwild (`SET=moonwild`), rocks, crystals and wrecks | AlienPillar `107991611735510`, glow `137410995498562`; FallenShip `72077051605365`, glow `131858079976122`; MoonBoulder `115036945792661`; MoonCrystal `117976055714013`, glow `122097634443170`; MoonCrystalSmall `80395474118490`, glow `99322282296313`; MoonPillar `81168866091828`; MoonSlab `121622762049041`; OldLander `114829249902451`, glow `98815784095714`; OldProbe `129863015411365`, glow `101594731922732`; Slinger `128986354841823`, glow `123845975988054` | `138875527890812`, `90623684997583`, `86587406440615`, `128808453034732` |
| `129235787351578` Kaiju Citybreakers Moonstreet (`SET=moonstreet`), traffic, cargo and the vehicle works | MoonFactory `104373641705990`, glow `114365267524443`; MoonCargo `110723138031902`; MoonBuggy `138115879840481`, with bones `81371982907579`; MoonCab `94966294643702`, with bones `102400974111009`; MoonHauler `73086012658586`, with bones `135510007195714`; MoonTruck `117299538517546`, with bones `97659819101478`; MoonBus `133495693854842`, with bones `119803357470583` (vehicles and cargo loaded through `PropKit`; the bones from `assets/studio/bend_cars.luau`) | `115573425768931` (its alpha says where the paint is), `119832810945408`, `95056830794266`, `131634702967249` |
| `131054311369757` Kaiju Citybreakers Works (`SET=works`), the machines in the factories | WorksArmBase `83428850681893`; WorksArmFore `87898050002205`, glow `139485137875619`; WorksArmUpper `123795128992203`; WorksBelt `119484509162791`; WorksCrate `112371978691799`; WorksHall `117828518941611`, glow `73570131044042`; WorksHallMoon `127964193891693`, glow `73622880622794`; WorksHook `82801127331104`; WorksPress `84785631690450`, glow `100354424278381`; WorksPressHead `87221578480085`; WorksSlat `118173389249899` | `97023205104773` |
| `93405994086590` Kaiju Citybreakers Helmets (`SET=helmets`), worn on the moon and in The Deep | HelmetDive `138611090657019`, glow `90744793258439`; HelmetDiveGlass `99619724754854`; HelmetMoon `126944853419118`, glow `118337811570779`; HelmetMoonGlass `121102781260212` | `137263457481637` |
| `81974736561378` Kaiju Citybreakers Airbase (`SET=airbase`), the airfields and their jets | AirDart `89614818851219`, glow `73337934130286`; AirDartScrew `98164461774115`; AirFighter `108946790450560`, glow `137145442148686`; AirHangar `122346653159079`, glow `93898529635910`; AirRadar `87757457816396`; AirRadarDish `75900983444582`; AirSock `92563718298384`; AirStar `76064588234097`, glow `86796466818569`; AirTower `120203703503698`, glow `114420152329668`; LaunchBay `80647535077449`, glow `139941948857227`; SubPen `74031732187441`, glow `91088489107261` | `100742948589987` |
| `129589542822812` Kaiju Citybreakers Finds (`SET=finds`), crash sites, aliens and treasures | ColossusHand `117437484143820`; ColossusHead `72881194939320`, glow `74654697795692`; GuardianArm `80952560142419`; OldGuardian `134683993175401`, glow `77658530933116`; PlaneNose `126011606000322`; PlaneTail `120502712875986`; SunkenGate `122149226282173`; WhaleBones `97591113064565`; WreckHeart `130577742787670`, glow `123402081080358`; WreckPod `84665642409464`, glow `80348154944580`; WreckRing `136276328568913`, glow `100013427499773`; WreckShard `79663134008608`, glow `78311653257133` | `92783293687483` |
| `89841986902158` Kaiju Citybreakers Relics (`SET=relics`), old stones, bones and helpers | HelperGuardian `81716013264278`, glow `114221655097958`; HelperPod `103338038107127`, glow `72652657252763`; HelperRay `71509336398531`, glow `84076474018321`; Railgun `99483899584467`, glow `97622958880133`; RayGun `133053259755992`, glow `110759296441034`; RelicStone `117831338526579`, glow `100093267333343`; Trident `112319791571078`, glow `101499329916618` | `99212163116736` |
| `109912856355767` Kaiju Citybreakers Mood (`SET=mood`), what makes each special place its own | AlienConsole `102016072642333`, glow `79036362863162`; AlienEggs `73831830221432`, glow `132519894875792`; AlienLamp `78170319578438`, glow `116825050812727`; AlienSuit `110861315770650`; CampFire `112348468578615`, glow `106157058299882`; CampLantern `120372335254192`, glow `127805092100895`; CampTent `109862755095577`; GlowShrooms `107904302402145`, glow `132126831355189`; GuardianHeart `120514387784617`, glow `134159178009439`; OldDiver `137458022732076`, glow `77015302147094`; SeaLantern `101642990315251`, glow `83661035780306`; SleeperPod `101119687765895`, glow `71979784056945`; SleeperPodOpen `84036620099429`, glow `85097653140823`; TempleColumn `137708673600721`; TempleColumnDown `85100919581852`; TempleFire `116709252405602`, glow `113984989318661`; TempleStatue `81727487776569`, glow `91648742032988` | `92389161712225` |
| `99462571221887` Kaiju Citybreakers Nest (`SET=nest`), the kaiju's sky nest and what hatches there, from version 38 | Razorwing `78747028051816`, glow `110216487119878`; RazorwingWingLeft `84806451373583`, glow `115585385067722`; RazorwingWingRight `86725120775780`, glow `97616203161530`; SkyEgg `95770830667294`, glow `74818490154251`; SkyEggBroken `110475511540737`, glow `132618613142841`; SkyNest `126668236415716`, glow `74682940578470` | `91572203372075`, `106114846796283`, `136154775421257`, `131233483990417` |

The vehicles of `Moonstreet` are a second set, from upload `107155600608571`: the first drove backwards. Not used any more: `73312155508108`, `84468910704723`, `127868450303825`, `80688817761031`, `88498349086809`, `79820176672048`, `131437698978580`, `122017817687723`, `124708012304323`, `98266655323225`, and the second set's cargo `95633538197842`.

Of `Moonkin`, `PerigonFormA` and its glow are a later pair with smaller stones in front of the chest, from uploads `78610170279994` and `76028277065753` (made from the first pair by `assets/blender/props/perigon_stones.py`). Not used any more: `79668233115378`, `136765982325005`, `96053856056232`.

Uploaded and not used: `84910944324943` Kaiju Citybreakers Sea Wave, made for a first version of the flood in The Deep.

## Shapes and icons of the interface

| Sheet | Image ID | Made from | Licence |
| --- | --- | --- | --- |
| `assets/ui/shapes.png` | `81319064250296` | Computed by `assets/ui/shapes.py`: torn paper, painted plates, claw marks. Original work, December 2026 | the project's own, `£0` |
| `assets/ui/icons.png` | `75496095668838` (replaces `71210999928258`) | Icons from [game-icons.net](https://game-icons.net) by Lorc, Delapouite, Sbed, Skoll and Quoting, put on one sheet in white by `assets/ui/build_ui.py`. The files are in `assets/ui/icons/`, each named after who drew it | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), `£0`, commercial use allowed. The credit is in the game's settings and in the README |

## Pictures on the chooser

Captured from the running game in Studio on 2026-12-24 with the interface hidden. Sources are in `assets/store/cards/`.

| Picture | Image ID |
| --- | --- |
| `brontide.jpg` | `71723431381047` |
| `tecton.jpg` | `127112991074900` |
| `island.jpg` | `127057173807594` (retaken on 2026-12-27 with the new land; replaces `128249776985899`) |
| `deep.jpg` | `138200636969785` (retaken on 2026-12-27 in the reef garden; replaces `120528606324500`) |
| `maelgrim.jpg` | `131295317982182` |

The city pictures were captured the same way on 2026-12-25.

| Picture | Image ID |
| --- | --- |
| `city-arc.jpg` | `109565466025849` |
| `city-central.jpg` | `99649253685025` |
| `city-azure.jpg` | `92371693172317` |
| `city-titan.jpg` | `78653921513057` |
| `city-pearl.jpg` | `115252854244987` |
| `city-vent.jpg` | `129563150051180` |
| `city-lantern.jpg` | `130419467248405` |
| `city-fathom.jpg` | `86121944212361` |

The moon's pictures were captured the same way on 2026-12-26.

| Picture | Image ID |
| --- | --- |
| `moon.jpg` | `98906717537702` (retaken on 2026-12-27 with the new ground and the photograph of the Earth; replaces `112764789648618`) |
| `perigon.jpg` | `130345343423826` |
| `city-gardens.jpg` | `94054096441107` |
| `city-dig.jpg` | `80183485499103` |
| `city-rocket.jpg` | `74461564677857` |
| `city-echo.jpg` | `108758978003264` |

## The Earth over the moon

A photograph by NASA, darkened on one side by `assets/sky/planet.py`: "'EPIC' View of Africa and Europe from a Million Miles Away", taken by the EPIC camera of the DSCOVR satellite. NASA's pictures are not under copyright ([NASA media guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/)); the game does not say or suggest that NASA has anything to do with it. December 2026, `£0`.

| Picture | Used for | Image ID |
| --- | --- | --- |
| Earth (`exports/models/sky/planet.png`) | The planet in the moon's sky | `116865558258476` (replaces the drawn planet `139196524885931`) |

## The sky over the moon

Made by `assets/sky/moon_sky.py` from two of NASA's measurements: the heights round Taurus-Littrow, where Apollo 17 landed ([LOLA gridded data](https://pds-geosciences.wustl.edu/missions/lro/lola.htm), `LDEM_256_00N_90N_000_180`), and the stars of the [Deep Star Maps 2020](https://svs.gsfc.nasa.gov/4851). NASA's pictures are not under copyright (see above), and the game does not say or suggest that NASA has anything to do with it. The small craters are made up. December 2026, `£0`.

| Picture | IDs |
| --- | --- |
| Moon sky: Ft, Bk, Rt, Lf, Up, Dn | `84938206281340`, `121981860836194`, `131694804487460`, `77788830628629`, `109464978668588`, `105418375968130` |

## Ground, sky, trees and reefs from photographs

Made on 2026-12-27 from photographs on [Poly Haven](https://polyhaven.com/license), all CC0: free for any use, sold games included, with no credit owed. Changed by the scripts named below. `£0`. The originals and the finished pictures are not in Git; the scripts make them again from the names in this table.

| Used for | Photographs | Script |
| --- | --- | --- |
| Ground | `marble_cliff_06`, `marble_cliff_04`, `aerial_rocks_02`, `aerial_rocks_04`, `forrest_ground_01`, `aerial_grass_rock`, `aerial_ground_rock`, `aerial_beach_01`, `coral_ground_02`, `lichen_rock`, `dark_rock_02`; the moon's is computed, no photograph | `tools/landform/ground.py` |
| Sky over the island | `kloofendal_48d_partly_cloudy_puresky` by day, `kloppenheim_06_puresky` at sunset and at night | `assets/sky/day_sky.py` |
| Leaves and bark | `fir_tree_01`, `pine_tree_01`, `island_tree_01` | `assets/blender/trees/leaves.py` |

| Ground (`src/materials`) | Picture | Bumps |
| --- | --- | --- |
| Cliff | `140667102134718` | `139517836134804` |
| Strata | `117087229953469` | `106175973907879` |
| Moss rock | `116872875918553` | `126545293768163` |
| Heath | `91170871045691` | `74136144961667` |
| Grass | `77707802615061` | `97324384930269` |
| Scree | `81951188591950` | `107523136420827` |
| Sand | `127532161012186` | `76306755394911` |
| Coral | `94144419243751` | `101727231067201` |
| Reef | `110232760186393` | `100920145124257` |
| Basalt | `134396292164765` | `72779200858178` |
| Moon, and moon stones | `72996124950269` | `76050923280642` |

| Thing | IDs |
| --- | --- |
| Day sky: Ft, Bk, Rt, Lf, Up | `101100145150429`, `95132755084592`, `139936386395671`, `73933151506477`, `83494116746092` |
| Evening sky: Ft, Bk, Rt, Lf, Up | `140293638923020`, `96701237666268`, `94343142451198`, `98573580730241`, `109892246989526` |
| Night sky: Ft, Bk, Rt, Lf, Up | `100966586515172`, `125563422476034`, `129968044738800`, `97234126368659`, `133225871318805` |
| Leaves; whole trees for far woods | `95712656426035`; `89446439818044` |
| Trees (`assets/blender/trees/trees.py`, original models) | Model `103299795652507`: Broadleaf `83106374978131`, BroadleafWide `130757746855150`, Maple `114365862908542`, Palm `77675995470182`, Pine `78621533168974`, PineTall `131683940876378`, Bush `114343655951706`, WoodLeaf `114300453586697`, WoodMixed `135570017930576`, WoodPine `73445805126905`. The Heart Tree of Whispering Wood is `118817858104186` in the later model `113050574206885`; its glow is still the one from `props.py` |
| Reef (`assets/blender/reef`, original models and pictures) | Picture `91106482187118`, bumps `78438166395060`, model `128436034243949`: ReefRock `100469767419234`, KelpShort `100014925398582`, CoralFan `105586630613933`, CoralTube `132954512568042`, KelpTall `76815726998479`, CoralTable `98470996982286`, CoralBranch `75333031612564`, CoralBrain `101720655399679` |
| Maps on the screen (`tools/landform/map.py`, original) | Island `134168277145582`, The Deep `127597794623523`, The Moon `91644030481555` |
| Distant land (`tools/landform/far.py`, `far_glb.py`, original) | Model `105343538938481`; its meshes are listed in `src/client/World/FarPieces.luau`. Pictures: island `107220341540830`, moon `102355466651635`, isles `79365307982396`, cities by night `134724110085000` |
| Distant moon bases (the same tools, original), from version 38 | Model `103971322950938`; its meshes are listed in `src/client/World/FarPieces.luau`. Colours `82931091798292` |

Uploaded on the way and no longer used: far land `106508621300680`, `88256375242285`, `116737620907747`, `132501173759826`, `81848442101551`, `81531025111238`, `122811870718172`, `122490608179620`, `106542245621799`, `132646299280322`; far pictures `72015237530769`, `83825345061980`, `133045583732057`, `132136989571975`, `91739667239821`, `107271346334218`, `75458656848971`, `110162061882615`, `108878366524390`, `118455994388877`, `138039062622530`, `84865434780549`; far trees `136737639745273`; maps `94574177536242`, `93961742338449`, `79751143744190`; moon ground `126514259125821`, `119945375596133`, `87496095644977`.

## Light and water in The Deep

Original work: every pixel is computed by `assets/sky/sea_sky.py`. No photos or outside images. December 2026, `£0`.

| Picture | Used for | Image ID |
| --- | --- | --- |
| Sky, up | The surface seen from below | `117202782948542` |
| Sky, sides | Open water all round | `114199742520391` |
| Sky, down | Darkness below | `126377638203875` |
| Light shaft | Sunlight coming through the water | `111704995833487` |
| Speck | Drifting plankton | `101964117264922` |
| Bubble | Bubbles from vents and wrecks | `97802141678799` |
| Sea foam (`assets/sky/sea_foam.py`) | The top of the water when a dome floods | `71379803221196` |

## Store page pictures

All of them but the icon are the running game in Studio, at 1920 by 1080, with the interface hidden and the kaiju, commander and camera placed by script. They follow Roblox's rules for icons and thumbnails: no crosshair, and no gun pointed at anybody. Sources are in `assets/store/`.

| Picture | Captured | Changed afterwards | Image ID |
| --- | --- | --- | --- |
| `icon.png` | 2026-12-28, version 38 | Not a picture of the running game: drawn from its own model of Maelgrim by [assets/blender/icon](blender/icon/README.md). The bus, the towers and the jets are made there too; nothing in it comes from anybody else | `108598947755295` |
| `thumb-1-jetpack.jpg` | 2026-12-24 | Nothing | `99814114919724` |
| `thumb-2-climb.jpg` | 2026-12-27 | Aiming cross painted out, words added | `115682051414396` |
| `thumb-3-monster.jpg` | 2026-12-27 | The same | `117894389524427` |
| `thumb-4-jets.jpg` | 2026-12-28, version 38 | The same | `122740927385428` |
| `thumb-5-maelgrim.jpg` | 2026-12-25 | Nothing | `78707050778741` |
| `thumb-6-moon.jpg` | 2026-12-27 | Aiming cross painted out | `94851421231545` |

All but the icon and the jet picture went on the store page with version 37, on 2026-12-28. The icon followed with version 38 and the jet picture with version 39, the same day.

The words are set in Londrina Solid (OFL 1.1), as in the game. Older pictures, still on Roblox and no longer used: icon `136808568109686`, `130111491188744` (version 37), `119570498776117` (`thumb-4-treasure.jpg`, version 37), `121562130022946`, `114690381857766`, `137741199321602`, `98131169524244`, and the old lobby `128445304472352`.

Four of them were uploaded again as home-page pictures, which Roblox stores separately: `131404314836867` (jetpack), `126585206945554` (climb), `107276973499449` (Maelgrim) and `119047311898773` (moon). All are approved, and active since version 37. No longer active: `105911601144778`, `124769193611948`, `139033195990691`.

## Badge pictures

`exports/models/badges/badge_*.png`, 512 by 512, December 2026, £0. Drawn from this game's own models by [assets/blender/badges](blender/badges/README.md) (Blender and Python); nothing in them comes from anybody else. Roblox stores each with its badge; the numbers are in [STORE_LISTING.md](../docs/STORE_LISTING.md).

## Tutorial pictures

Screenshots of this game taken in Studio, December 2026; `£0`; used by the boards on the command deck and the tutorial (`TutorialRules`).

| Picture | Image ID |
| --- | --- |
| Smash | `106941394410113` |
| Break the core | `89525026338855` |
| Beam | `97470266143156` |
| Pack | `87130578638171` |
| Evolve | `135293890315953` |
| Capture | `99859871752161` |
| Shop | `135169634378719` |
| Jetpack | `126649713654482` |
| Shoot | `118663989924054` |
| Hold the core | `111263537086940` |
| Stay hidden | `111237169344462` |
| On the moon | `92057713212957` |

Evolve, shop, stay hidden and on the moon were taken on 2026-12-27. The first two replace `96121636305335` and `139674791518963`, which showed the old look. The aiming cross was painted out of the evolve and moon ones.

## Audio

All rows: free Creator Store audio published by Roblox's licensed library accounts, `£0`, played by asset ID and unmodified apart from volume and speed at run time. Sounds from `rbxasset://sounds/` ship with Roblox itself. Only these two publishers are allowed; a new publisher needs its own review. **Nobody has listened to the mix yet**: the choices were made from titles, descriptions, lengths and measured loudness, so they are provisional.

| Asset ID | Title | Publisher | Use |
| --- | --- | --- | --- |
| `9118617342` | Rock Impact Large Hit Scrape 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9118617344` | Rock Impact Large Hit Scrape 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9118617328` | Rock Impact Large Hit Scrape 3 (SFX) | ProSoundEffects | Sound effect layer |
| `9116272374` | Lightning Flashes Quick Electrical Bursts 7 (SFX) | ProSoundEffects | Sound effect layer |
| `9116277062` | Lightning Flashes Quick Electrical Bursts 23 (SFX) | ProSoundEffects | Sound effect layer |
| `9116277954` | Lightning Flashes Quick Electrical Bursts 32 (SFX) | ProSoundEffects | Sound effect layer |
| `9113980319` | Creature Mix Giant Crab Monster Roar Growl 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9113980512` | Creature Mix Giant Crab Monster Roar Growl 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9114221752` | Earthquake Debris 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9118770617` | Sand Silt 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9119845261` | Synth Tone Constant Big Pulsing Low Pitch 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9113417360` | Bell Huey Helicopter Hover Hovering Fly By 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9112786418` | Gas Powered Cart 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9112908684` | Zamboni Ice Surfacer 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9119663854` | Submarine Vertical Thruster 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9125767745` | Pod Idle Or Cruising Medium Speed Constant T (SFX) | ProSoundEffects | Sound effect layer |
| `9125390323` | Bell Huey Helicopter Wind Ups Whine Fast Ris (SFX) | ProSoundEffects | Sound effect layer |
| `9125345489` | 1987 Jeep Wrangler Engine Start Cu Short Idl (SFX) | ProSoundEffects | Sound effect layer |
| `9112914966` | 1934 Packard Car Door Opening Closing 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9120311324` | Underwater Bubbles Med 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9112752570` | Bubbles Dribble Small Bloops 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9112812185` | Landing Craft Interior 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9113073742` | Air Raid Siren Old Fashioned 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9113176321` | Assault Rifle 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9113176384` | Assault Rifle 3 (SFX) | ProSoundEffects | Sound effect layer |
| `9113176480` | Assault Rifle 4 (SFX) | ProSoundEffects | Sound effect layer |
| `9113980507` | Creature Mix Giant Crab Monster Roar Growl 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9114361755` | Explosion Oxyacetylene Gas 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9114363398` | Explosion Soft Crack 8 (SFX) | ProSoundEffects | Sound effect layer |
| `9114524356` | Force Field Constant Sci Fi 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9114776377` | Harbor Background Constant Machine Idle 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9116302323` | Lion Roar Short Blast Attack Angry Sharp 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9116302511` | Lion Roar Short Blast Attack Angry Sharp 4 (SFX) | ProSoundEffects | Sound effect layer |
| `9116546593` | Metal Crash 4 (SFX) | ProSoundEffects | Sound effect layer |
| `9116546968` | Metal Crash 8 (SFX) | ProSoundEffects | Sound effect layer |
| `9117876319` | Power Explosions Big Heavy Searing Boom 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9117876706` | Power Explosions Big Heavy Searing Boom 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9118792577` | Sci- Fi Weapon 11 (SFX) | ProSoundEffects | Sound effect layer |
| `9118792593` | Sci- Fi Weapon 12 (SFX) | ProSoundEffects | Sound effect layer |
| `9118793089` | Sci- Fi Weapon 16 (SFX) | ProSoundEffects | Sound effect layer |
| `9118795907` | Sci- Fi Weapon 9 (SFX) | ProSoundEffects | Sound effect layer |
| `9118795909` | Sci- Fi Weapon 11 (SFX) | ProSoundEffects | Sound effect layer |
| `9119414082` | Spaceship Interior Rocket Engine Constant 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9120021237` | Thunder Rumbling 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9120021794` | Thunder Sharp Booming Strikes Rumbling 4 (SFX) | ProSoundEffects | Sound effect layer |
| `9120387061` | Vehicle Impact 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9120479801` | Wall Crash 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9120479831` | Wall Crash 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9125404769` | Boomy Footsteps Giant Thumpy Dinosaur Footst (SFX) | ProSoundEffects | Sound effect layer |
| `9125404774` | Boomy Footsteps Giant Thumpy Dinosaur Footst (SFX) | ProSoundEffects | Sound effect layer |
| `9125445726` | Comet Pass By Intense Fiery Whoosh By Sizzli (SFX) | ProSoundEffects | Sound effect layer |
| `9125466463` | Creature Bite Pterodactyl Crunch Flying Bug  (SFX) | ProSoundEffects | Sound effect layer |
| `9125466992` | Creature Bite Pterodactyl Crunch Flying Bug  (SFX) | ProSoundEffects | Sound effect layer |
| `9125467223` | Creature Bite Pterodactyl Crunch Flying Bug  (SFX) | ProSoundEffects | Sound effect layer |
| `9125693640` | Missile Pass Bys Rizzy Buzzy Synth Fly By Zo (SFX) | ProSoundEffects | Sound effect layer |
| `9125738421` | Pigeon Surges Sudden Bursts Of Birds Flying  (SFX) | ProSoundEffects | Sound effect layer |
| `9126009951` | Super Animal Rocket By Hissing Jet Whooshes  (SFX) | ProSoundEffects | Sound effect layer |
| `9126010171` | Super Animal Rocket By Hissing Jet Whooshes  (SFX) | ProSoundEffects | Sound effect layer |
| `9126073001` | Synth Sparkle Tone High Pitch Bell Tone Ding (SFX) | ProSoundEffects | Sound effect layer |
| `9126073026` | Synth Sparkle Tone High Pitch Bell Tone Ding (SFX) | ProSoundEffects | Sound effect layer |
| `9126073318` | Synth Sparkle Tone High Pitch Bell Tone Ding (SFX) | ProSoundEffects | Sound effect layer |
| `9112835056` | Neighborhood Birds 1 (SFX) | ProSoundEffects | Place: open country |
| `9112889917` | Underwater Ambience 1 (SFX) | ProSoundEffects | Place: The Deep |
| `9114590265` | Glass Break 2 (SFX) | ProSoundEffects | Sound effect layer |
| `9113966327` | Crash Wood Glass 3 (SFX) | ProSoundEffects | Sound effect layer |
| `9126210261` | Whale Vocal Underwater Talk With Sea Creatur (SFX) | ProSoundEffects | Sound effect layer |
| `9126210253` | Whale Vocal Underwater Talk With Sea Creatur (SFX) | ProSoundEffects | Sound effect layer |
| `9126210358` | Whale Vocal Underwater Talk With Sea Creatur (SFX) | ProSoundEffects | Sound effect layer |
| `9120549564` | Waterfall Background Water Roar 1 (SFX) | ProSoundEffects | Sound effect layer |
| `9120610532` | Wave Crash 3 (SFX) | ProSoundEffects | Sound effect layer: the sea breaking into a dome |
| `9120559990` | Water Gush 2 (SFX) | ProSoundEffects | Sound effect layer: the dome filling |
| `9046497002` | The final Battle | APMOfficial | Music: nearly over |
| `1835248722` | Stalking the Prey 60 | APMOfficial | Music: lobby and results |
| `9119661511` | Sub Boom Slapback Element 1 (SFX) | ProSoundEffects | Low layer under blows, collapses and throws |
| `9119661508` | Sub Boom Slapback Element 2 (SFX) | ProSoundEffects | Low layer under blows, collapses and throws |
| `9125484367` | Deep Hits Big Reverberant Booms Rumbling Tai (SFX) | ProSoundEffects | Low layer: slams, last blows, evolving, a city falling |
| `9125484743` | Deep Hits Big Reverberant Booms Rumbling Tai (SFX) | ProSoundEffects | Low layer: slams, last blows, evolving, a city falling |
| `9118614998` | Rock Impact 3 (SFX) | ProSoundEffects | Sound effect layer: slams and last blows |
| `9114224721` | Earthquake Explosion 1 (SFX) | ProSoundEffects | Sound effect layer: evolving, a city falling |
| `9116892199` | Metal Tank Impact Deep Metallic Boom 2 (SFX) | ProSoundEffects | Sound effect layer: a blow on a core |
| `9125486009` | Destroy Building Long Bursts Of Destruction  (SFX) | ProSoundEffects | Sound effect layer: a city falling |
| `9125667610` | Metal Duct Groan Deep Humming Creaks Clatter (SFX) | ProSoundEffects | Now and then in the Sunken Fleet |
| `9116638410` | Metal Groans Twisting Creaking Movement 2 (SFX) | ProSoundEffects | Now and then in the Sunken Fleet |
| `9114057128` | Desert Wind Whistley Light Gusts 2 (SFX) | ProSoundEffects | Place: hills, high up, fallen cities |
| `9126201834` | Waves Long Rolling In Constantly Heavy Surf  (SFX) | ProSoundEffects | Place: the coast |
| `9112832311` | Morning Forest Birds 3 (SFX) | ProSoundEffects | Place: forest |
| `9112762614` | Crickets And Cicadas 2 (SFX) | ProSoundEffects | Place: the country at night |
| `9126147254` | Underwater Movement Gurgly Mysterious Cu Boa (SFX) | ProSoundEffects | Place: Sunken Fleet |
| `9112889907` | Underwater Ambience 2 (SFX) | ProSoundEffects | Place: Coral Gardens and Jelly Garden |
| `9112775414` | Eerie Ambience 2 (SFX) | ProSoundEffects | Place: Sunken Temple and Giant Bones |
| `9112780462` | Fireplace Constant Burning Flame 4 (SFX) | ProSoundEffects | Place: Crashed Plane |
| `9125360862` | Alien Ship Ambience Static Crackles Air Chuf (SFX) | ProSoundEffects | Place: Alien Wreck and Alien Nest |
| `9125446564` | Command Room Tone Deep Air Conditioning Hum  (SFX) | ProSoundEffects | Place: outside the domes on The Moon, as next to nothing |
| `9125767429` | Pod Idle Or Cruising Low Speed Constant Tone (SFX) | ProSoundEffects | Place: under the domes on The Moon |
| `9112772101` | Distant Traffic 2 (SFX) | ProSoundEffects | Place: a city that still stands |
| `9040419520` | Calm Before The Storm D | APMOfficial | Music: nobody near a city |
| `9045942549` | Secret Warrior | APMOfficial | Music: the kaiju in a city |
| `1837951360` | Vigilante Sting | APMOfficial | Short piece: the round starts |
| `1837950656` | Brute Force Sting 3 | APMOfficial | Short piece: the kaiju evolves |
| `1837950427` | Imminent Turmoil Sting | APMOfficial | Short piece: a city falls |
| `94590027038118` | Victorious Journey Sting | APMOfficial | Short piece: won |
| `1835142334` | Accepting Defeat StingB | APMOfficial | Short piece: lost |

## Rejected candidates

| Asset key | Type | Intended purpose | Source | Cost claim | Inspection | Rejection reason | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `rejected_mire_godzilla_candidate` | Rigged model | Smaller enemy kaiju | Creator Store Toolbox result labelled `Mire Godzilla (Kaiju...)`; listing/asset ID was not retained | Listed free | 119 MeshParts, 77 `Motor6D`s, 44 weld constraints, four scripts/modules and multiple particle/trail effects; quarantined before Play, then removed | It is an obvious Godzilla fan asset. A free or royalty-free listing cannot license third-party protected IP; it also exceeded the current mobile and script-trust budget. No geometry or code remains in source. | Removed |

## Rules

- `£0` is mandatory but not sufficient. Adoption also requires commercial use in a monetised Roblox experience with no royalties, revenue share, subscription, future earnings-triggered payment, or usage fee, plus compatible permission, provenance, originality, safety, maintenance, and performance.
- Creator Store models are inspected in a disposable place. Unknown scripts, remotes, telemetry, monetization, and unnecessary dependencies are removed or the model is rejected.
- Protected entertainment IP and confusingly similar fan assets are rejected even when listed as free.
- Original Blender sources live in `assets/blender/`; reviewed game exports live in `exports/` and are not committed when covered by `.gitignore`.
- Generated assets record the generator, prompt/reference provenance, date, terms, and human review. Paid or quota-dependent generation cannot become required for implementation.
- Audio records attribution text when its licence requires it.

The official Roblox Modular Building Kit candidate remains documented in `docs/REUSE_AUDIT.md`; it is not adopted and therefore is not listed as an active asset here. Creator Store searches performed for the first visual pass produced no kaiju model that passed the originality, relevance, provenance, inspection, and mobile-fit gates.
