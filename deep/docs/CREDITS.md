# Credits

Every third-party asset: name, source URL, licence, where used.

Creatures `skitter`, `host`, `spitter`, `corpse_miner`: original, sculpted, textured and animated by the scripts in
`tools/creatures/`.

- Human Base Meshes v1.4.1 (realistic male body, realistic skull), by Blender Studio and contributors.
  <https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip>, linked from
  <https://www.blender.org/download/demo-files/>. CC0. Used for the anatomy inside `host.glb` and `corpse_miner.glb`:
  re-posed, re-proportioned and re-textured by `tools/creatures/basemesh.py`.
- Voices: AI-generated with ElevenLabs (`eleven_v4`) from the project's own script, using stock voices River, George, Sarah, Jessica and Callum. Treatment in `tools/voice/make.py`. Disclosed in the game's credits.

## World textures (`deep/game/world/textures`), all CC0 1.0

| Folder | Asset | Source |
| --- | --- | --- |
| `rock_slate` | Dark Rock 02 | https://polyhaven.com/a/dark_rock_02 |
| `rock_strata` | Rock030 | https://ambientcg.com/a/Rock030 |
| `rock_ground` | Rocks Ground 02 | https://polyhaven.com/a/rocks_ground_02 |
| `rock_rubble` | Gray Rocks | https://polyhaven.com/a/gray_rocks |
| `concrete` | Concrete042A | https://ambientcg.com/a/Concrete042A |
| `paint` | PaintedMetal004 | https://ambientcg.com/a/PaintedMetal004 |
| `metal` | Metal046A | https://ambientcg.com/a/Metal046A |
| `rust` | Rust004 | https://ambientcg.com/a/Rust004 |
| `tread` | DiamondPlate006C | https://ambientcg.com/a/DiamondPlate006C |
| `wood` | Planks012 | https://ambientcg.com/a/Planks012 |
| `fabric` | Fabric030 | https://ambientcg.com/a/Fabric030 |

`flesh`, `noise`, `decals` and `signs` are original (`deep/tools/world/textures.py`). Signs are set in Noto Sans and DejaVu Sans
(SIL OFL and Bitstream Vera licences), rendered to pictures.

## Interface

- Lettering: Aileron by Sora Sagano, CC0 1.0, https://dotcolon.net/fonts/aileron (`deep/game/ui/fonts`).
