# Generated exports

Game-ready model and texture exports are generated from source assets in `assets/blender/` and are ignored by Git by default.

## Reproducible Blender -> Roblox glTF export settings

All environment, prop, landmark, and defence-vehicle assets under `assets/blender/environment/` follow `docs/ART_DIRECTION.md`:

- **Units:** Metric (`scale_length = 1.0`). Roblox scale conversion is `1 stud = 0.28 m` (`1 m ≈ 3.5714 studs`).
- **Orientation:** Forward `-Y` in Blender, `+Z` up; exported with `export_yup = True` (`glTF Binary .glb`).
- **Transforms:** Applied on export (`export_apply = True`); grounded pivots sit at `Z = 0` (except spinning sub-parts `DEF_ArcadeHeli_A_MainRotor` and `DEF_ArcadeHeli_A_TailRotor`, whose pivots sit on their rotation axes).
- **Materials:** Principled BSDF solid/metallic/emissive values (zero external image textures, `£0`, consumer-iPad friendly triangle budgets).
- **Studio import:** Import each `.glb` from `exports/models/` using Roblox Studio Asset Manager or `rbx-import-asset`, scaling by `3.5714` to match `0.28 m/stud` (or retargeting to gameplay hitbox dimensions where needed), disabling `CanCollide`/`CastShadow` on non-gameplay trim parts.

## Current generated `.glb` kit

- `ENV_Skyscraper_Modular_A.glb` (2,636 tris, 4 tiers: `Base`, `Mid`, `Upper`, `Roof`)
- `ENV_DistrictTower_B.glb` (732 tris, 3 parts: `Base`, `Terraces`, `Roof`)
- `ENV_CityCore_Reactor.glb` (1,396 tris, 2 parts: `Base`, `Core`)
- `ENV_BridgePylon_A.glb` (372 tris)
- `ENV_CityTree_A.glb` (104 tris)
- `ENV_CityProp_StreetKit.glb` (456 tris: `Streetlamp`, `WaterTower`, `TransitShelter`, `Bollard`)
- `DEF_ReconTransport_A.glb` (892 tris)
- `DEF_ArcadeHeli_A.glb` (960 tris, 3 parts: `Body`, `MainRotor`, `TailRotor`)
- `KJ_Tecton_Blockout.glb` (548 tris, early armored seismic quadruped silhouette under `assets/blender/kaiju/`)

