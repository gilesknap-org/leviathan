# Scanned assets

Everything here is from Poly Haven and is CC0 1.0 (public domain): no credit, account or payment is needed. The licence was read off each asset's own page on
2026-12-25. `deep/tools/world/scans.py fetch` downloads them all again and stops if a page no longer says CC0. The downloads themselves are not in the repository.

| Folder in `deep/game/world/textures` | Asset | Page | Licence | Date | Used for |
| --- | --- | --- | --- | --- | --- |
| `scan_cliff` | marble_cliff_05 | https://polyhaven.com/a/marble_cliff_05 | CC0 1.0 | 2026-12-25 | rock shader, the whole cliff |
| `scan_rock` | rock_face_03 | https://polyhaven.com/a/rock_face_03 | CC0 1.0 | 2026-12-25 | rock shader, the cracked face |
| `scan_stone` | seaside_rock | https://polyhaven.com/a/seaside_rock | CC0 1.0 | 2026-12-25 | grain close to, on rock and boulders |
| `scan_pebbles` | ganges_river_pebbles | https://polyhaven.com/a/ganges_river_pebbles | CC0 1.0 | 2026-12-25 | shingle |
| `scan_sand` | damp_beach_sand_02 | https://polyhaven.com/a/damp_beach_sand_02 | CC0 1.0 | 2026-12-25 | sand and silt |
| `scan_slab` | dirty_concrete | https://polyhaven.com/a/dirty_concrete | CC0 1.0 | 2026-12-25 | concrete |
| `scan_enamel` | green_metal_rust | https://polyhaven.com/a/green_metal_rust | CC0 1.0 | 2026-12-25 | painted steel (repainted) |
| `scan_lino` | linoleum_brown | https://polyhaven.com/a/linoleum_brown | CC0 1.0 | 2026-12-25 | linoleum (recoloured) |
| `scan_timber` | wood_table_worn | https://polyhaven.com/a/wood_table_worn | CC0 1.0 | 2026-12-25 | wood |
| `scan_wear` | rusty_metal_04, dirty_concrete, concrete_floor_worn_001 | https://polyhaven.com/a/rusty_metal_04 https://polyhaven.com/a/dirty_concrete https://polyhaven.com/a/concrete_floor_worn_001 | CC0 1.0 | 2026-12-25 | where paint chips, stains, rust runs, scratches |
| `scan_boulder_e` | namaqualand_boulder_04 | https://polyhaven.com/a/namaqualand_boulder_04 | CC0 1.0 | 2026-12-25 | sea boulders, fallen rock |
| `scan_boulder_b` | boulder_01 | https://polyhaven.com/a/boulder_01 | CC0 1.0 | 2026-12-25 | stones, fallen rock |
| `scan_boulder_d` | namaqualand_boulder_06 | https://polyhaven.com/a/namaqualand_boulder_06 | CC0 1.0 | 2026-12-25 | small stones, pebbles |
| `scan_coastal_cliff_02` | coastal_cliff_02 | https://polyhaven.com/a/coastal_cliff_02 | CC0 1.0 | 2026-12-25 | Station Nine's west and east cliffs |
| `scan_namaqualand_cliff_01` | namaqualand_cliff_01 | https://polyhaven.com/a/namaqualand_cliff_01 | CC0 1.0 | 2026-12-25 | the crag over the cave |
| `scan_namaqualand_cliff_02` | namaqualand_cliff_02 | https://polyhaven.com/a/namaqualand_cliff_02 | CC0 1.0 | 2026-12-25 | the cliff behind the station |
| `scan_pier_planks`, `scan_pier_poles` | modular_wooden_pier | https://polyhaven.com/a/modular_wooden_pier | CC0 1.0 | 2026-12-25 | jetty deck and posts; `scan_board` and `scan_seat`: crates, benches, the reception counter |
| `scan_boots` | rubber_boots | https://polyhaven.com/a/rubber_boots | CC0 1.0 | 2026-12-25 | boots |
| `scan_chair` | SchoolChair_01 | https://polyhaven.com/a/SchoolChair_01 | CC0 1.0 | 2026-12-25 | chair (repainted red) |
| `scan_desk` | metal_office_desk | https://polyhaven.com/a/metal_office_desk | CC0 1.0 | 2026-12-25 | office desk |
| `scan_boulder_c` | namaqualand_boulder_03 | https://polyhaven.com/a/namaqualand_boulder_03 | CC0 1.0 | 2026-12-25 | fallen rock (`rock_c`) |
| `scan_rack` | worn_metal_rack | https://polyhaven.com/a/worn_metal_rack | CC0 1.0 | 2026-12-25 | store shelves |
| `scan_box` | cardboard_box_01 | https://polyhaven.com/a/cardboard_box_01 | CC0 1.0 | 2026-12-25 | boxes on the shelves |
| `scan_case` | vintage_suitcase | https://polyhaven.com/a/vintage_suitcase | CC0 1.0 | 2026-12-25 | suitcases on the shelves |

The meshes made from them are `deep/game/world/kit/{boulder,rock_a,rock_b,rock_c,pebbles,jetty_deck,jetty_post,boots,chair,chair_fallen,desk,shelf,crate_*,bench,table_*,reception_desk,shroud}.res` and
`deep/game/levels/l1_station/{crags_*,strand}.res` (`deep/tools/world/scan_models.py`). The desk keeps the typewriter, tray and cups of the artist's own.
Walls, tables, the serving counter, the cooker and its hood, rubble and tarpaulins are our own shapes (`deep/tools/world/{fittings,openings,overhead,passages,tiling,stores,smalls,joinery,steelware,broken,settle}.py`), with the scanned boards above on seats, crates and
the reception counter.
