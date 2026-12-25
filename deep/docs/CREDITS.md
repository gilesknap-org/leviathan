# Credits

Every third-party asset: name, source URL, licence, where used.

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

## People and Biscuit (`deep/game/models/people`)

- **Biscuit**: original. Modelled, painted and animated by script (`deep/tools/people/biscuit.py`) on the warden's own tools.
- **Olwen, Kit, Lamb, Dobbs, Anselm, Dr Vance**, their clothes and hand props: sculpted, tailored and painted by script (`deep/tools/people`). The faces start from Blender's **Human Base Meshes**
  bundle 1.4.1 (realistic female and male body, by Dan Ulrich, CC0, https://download.blender.org/demo/asset-bundles/human-base-meshes/), kept as
  `base/face.npz`. Builds under the clothes, hands, skeleton and skin weights start from the **MakeHuman** base mesh and targets
  (CC0 1.0, https://github.com/makehumancommunity/makehuman), kept as `base/human.npz`.
- **Marlow, Moss**, their suits, helmets, bottles and stencil lettering: original, modelled and painted by script (`deep/tools/people/diver.py`) on the same MakeHuman body and skeleton. No face is modelled.

## Interface

- Lettering: Aileron by Sora Sagano, CC0 1.0, https://dotcolon.net/fonts/aileron (`deep/game/ui/fonts`).
