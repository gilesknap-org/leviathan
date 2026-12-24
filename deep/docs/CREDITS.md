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

## Kit textures (`game/world/textures/`), all CC0 1.0

Resized, recoloured and combined by `tools/kit/textures.py`.

| Source | URL | Used in |
| --- | --- | --- |
| Poly Haven, Concrete Wall 007 | https://polyhaven.com/a/concrete_wall_007 | mat_concrete |
| Poly Haven, Concrete Wall 003 | https://polyhaven.com/a/concrete_wall_003 | mat_bone |
| Poly Haven, Rough Wood | https://polyhaven.com/a/rough_wood | mat_timber |
| ambientCG, PaintedMetal004 | https://ambientcg.com/a/PaintedMetal004 | mat_steel_painted_teal, mat_steel_painted_red, mat_hazard, mat_sign |
| ambientCG, PaintedMetal012 | https://ambientcg.com/a/PaintedMetal012 | mat_steel_painted_cream, mat_steel_painted_grey |
| ambientCG, Metal038 | https://ambientcg.com/a/Metal038 | mat_steel_bare, mat_grating |
| ambientCG, Metal007 | https://ambientcg.com/a/Metal007 | mat_brass |
| ambientCG, Rust006 | https://ambientcg.com/a/Rust006 | mat_rust, mat_grating |
| ambientCG, DiamondPlate008C | https://ambientcg.com/a/DiamondPlate008C | mat_steel_tread |
| ambientCG, Rubber004 | https://ambientcg.com/a/Rubber004 | mat_rubber |
| ambientCG, Rock030 | https://ambientcg.com/a/Rock030 | mat_rock |
| ambientCG, Fabric030 | https://ambientcg.com/a/Fabric030 | mat_fabric |

`mat_tile`, `mat_growth`, `mat_amber`, `mat_home`, `mat_papers`, `mat_crystal`, `mat_flesh_healthy`, `mat_flesh_infected`, `mat_membrane`, `mat_cartilage`, `mat_thread_glow`, all models, signs, posters, handwritten papers, charts and decals are original.

Fonts drawn into the signs, posters, dials and screens by `tools/kit/art.py` (pictures only; no font file is shipped), all from https://fonts.google.com:
Bebas Neue, Barlow Condensed, Lobster, Passion One, Alfa Slab One, Reenie Beanie and VT323 (SIL Open Font Licence 1.1), Special Elite (Apache Licence 2.0).

## Interface

- Lettering: Aileron by Sora Sagano, CC0 1.0, https://dotcolon.net/fonts/aileron (`deep/game/ui/fonts`).
