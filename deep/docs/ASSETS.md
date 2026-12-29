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

## Creature art and the living material

Keep the rig, rest pose, clip tracks, contact times, damage meshes and existing JSON of the base creature. Extra decorative bones are fine.
Name loose bones `jiggle_*`, `tendril_*` or `cloth_*` and eye pivots `eye_l` and `eye_r`. Place the origin of each loose bone at its fixed end, +Y down its length.
Use opaque glTF PBR materials. Keep the existing base colour (sRGB), tangent normal (+Y), linear ORM (R occlusion, G roughness, B metal)
and emissive (sRGB, black outside the glow) on UV0. UV1 remains the travelling pulse coordinate for `flow_uv2`.
The optional texture `res://models/creatures/<material>_living.png` uses the glTF **material name**, e.g. `host_body_living.png`.
Import as data, with mipmaps. R is soft skin, G is wet film, B is the solid material (0 shell, 0.5 bone, 1 cloth). Paint G independently
over either hard or soft areas. Metal comes from ORM and suppresses soft shading. No alpha needed. Without a map the shader estimates
these from colour, metal and roughness. Leave glass, cutouts and special shaders on their own materials.

### Finishing the mask

The second pass keeps the same files, channels, bone names and material names. There are no new inputs for the artist.
The damage shader reads the same mask as the intact surface. Keep R high on soft tissue, B near zero on hard shell,
near half on exposed fibres or bone and near one on fabric. Paint G only in wet creases and on exposed liquid.
Keep the rest of the plate and the canvas dry. Use neutral, subdued diffuse colour on the underlying tissue.
The shader adds weave, the wet thread under a puncture, fraying on cloth, chips on shell and scorch edges.
Do not bake these into the colour map. Preserve the emissive footprint. Use a smooth falloff at the edge of the amber
target and retain the existing colour and UV1 flow on cool targets. The shader shapes the highlight and pulse.

### Add a look in five steps

1. Add a uniquely named row to `res://models/creatures/<id>.looks.json`. Omit `levels` to include all levels. Weight defaults to 1, zero means fixed placements only.
2. Supply a sibling GLB stem as `model` to swap meshes. Keep the same named skin binds, rest pose and damage splits. The base GLB supplies the animation.
3. Name optional meshes `piece__slot__choice` on the same skeleton. Use one surface per insert, weighted entirely to its piece. An unselected insert never draws.
4. List selected slots in `parts`, and whole mesh names in `show` or `hide`. Keep damage meshes present. Material overrides and albedo multipliers use the original material name. Size is clamped to 0.96–1.04.
5. For a specific resident or wave, add a level and key to `fixed`. Run `tools/run.sh test creature_looks creature_rigs` from deep.

```json
{"fixed":{"l1_station":{"Play/CommonFight/wave/2/1":"shift","Play/Zone/Resident":"shift"}},
 "looks":[
  {"name":"plain","weight":3},
  {"name":"shift","levels":["l1_station","l2_workings"],"weight":1,"model":"host_shift","size":0.99,
   "parts":{"hair":"crop","cuffs":"sealed"},"show":["badge"],"hide":["cap"],
   "tints":{"host_body":"c1d6cd"},"materials":{"host_body":"res://models/creatures/shift.tres"}}
 ]}
```

Use the resident path relative to the Level. For waves use the zone path followed by `/wave/<wave>/<ordinal>`.
Both numbers start at 1. Count just this kind after co-op scaling.
A final `/*` matches a numbered arrival in that exact group. For instance `Play/FightArcade/wave/1/*` and
`Play/FightParade/extra/skitter/*` cover scaled waves and repeated boss calls. Exact entries take priority.
A release after a miner dies retains its own choice. The host sends the chosen name. Missing names and legacy
survivor records give the plain model. A standalone cutscene can call `EnemyModel.Looks.actor(&"host", "1")` for a dressed scene.
For example `head__hair__crop` leaves with `head`. Split a sleeve guard at `arm_hook`. Use ordinary bone weights for a hidden left arm.
Where practical bake an entire outfit down to the existing pieces. Costumes never supply the measurements in
`enemies/body_sizes.json`. The reference and rig fixtures come from running `tests/creature_reference.gd` on the approved base meshes.

### Skitter shells

Start with an imported project. Keep the original file for the animated fit measurements.
Run in `deep` with Blender 4.5, Godot 4.7 and a fresh scratch directory.

```sh
export CREATURE_CACHE="$HOME/.cache/lev-scratch/skitter-build"
mkdir -p "$CREATURE_CACHE"
export SKITTER_REFERENCE="$CREATURE_CACHE/original.glb"
git show 6e9fbf4b:deep/game/models/creatures/skitter.glb > "$SKITTER_REFERENCE"
tools/creatures/make_skin.sh skitter "$SKITTER_REFERENCE" turn
tools/creatures/make_cases.sh
```

After a shell-only change, keep the cache and pass one or more look names to
`make_cases.sh`. The atlas is always rebuilt as a unit. The four base maps and
tissue mask are shared. Each donor references those images and three shared 1K
maps for the new shell material. Donors have their own skin and two surfaces.
Only the temporary fit copies contain animation. Omit `SKITTER_REFERENCE` to
skip that measurement during work on a shell.

## The people in conversation

The cast uses the original Station Nine meshes, rigs, recordings and atlases. All additional maps come from this
repository's own geometry and procedural painting. No new external sources or scans are required. See PEOPLE_RIG.md
for the rest coordinates. Attach `res://people/portrait_import.gd` as the scene import script on the speaking models.
It replaces materials once on the imported scene so that dialogue, a cutscene double and a network copy see the same
paint. Keep the glTF material and piece names, UVs, eye bones, lashes and mouth shapes.

From deep, with NumPy, SciPy and Pillow available, run

```sh
tools/run.sh python python3 tools/people/complexion_maps.py olwen kit lamb anselm dobbs vance
tools/run.sh python python3 tools/people/tailoring.py olwen kit lamb anselm dobbs vance marlow moss
tools/run.sh python python3 tools/people/whiskers.py anselm dobbs
tools/run.sh import
tools/run.sh test portraits lips
```

Each script accepts a list of model ids. Import the new PNGs first with mipmaps and high-quality VRAM compression,
then reimport the affected GLBs after any changes to the import script. The input is the GLB exported by person.py.
The linear `_detail` map follows the face's UVs, including the expression shapes. Red varies blood colour and green
carries local relief, age marks and occlusion. Blue separates lips, tongue, enamel and the two corneas. On the eye
islands red and green instead hold position across the eyeball. The iris colours come from heads.py and standins.py.
If the eye tessellation changes, update the pole detection in complexion_maps.py. The `_tailoring` map records panel
edges and stitches in red, yarn type in green and a garment mask in blue. The original normal and roughness maps
still supply the cut and weave, the fingers and nails. The near-light response uses the lamp offset in PlayerView.

Olwen's alpha channel softens the change in the cheek normal. The other faces use opaque alpha.
The linear `_hairline` maps for Anselm and Dobbs use red for edge coverage, green for strands and blue to
select hair. Keep Mr Lamb's solid underlayer. The transparent fringe uses its existing strand atlas.
Both suits keep opaque dark glass. Leave their lens surfaces on the original material for the co-op
lamp switch. Tully uses the model's original emission texture. These maps are original procedural work
from the existing models, including the seated figure made by seat.py and the cast's own kit textures.

Include `res://people/lamp.gdshaderinc` for the shared lighting function. Set these varyings in fragment()
before light() runs, keeping the offset in step with PlayerView. Values are in camera space and linear light.

```glsl
to_lamp = normalize(vec3(0.16, -0.14, -0.05) - VERTEX);
dielectric = 0.04;
```

The import step uses `porthole.gd` on the two diving helmets. The profile is in millimetres in
`tools/people/diver.py`. Keep it in step with the brass and glass profiles there. The script splits
angular spans greater than four degrees, projecting the new points back onto the lathe profile and
rebuilding Godot LODs. The red vertex channel is zero on the reshaped brass so it skips the old bevel map. No new surfaces are needed. The bolts, side ports and bones stay where they are.
For wool, carry the stitching in the original garment's normal map. The tailoring shader reads the
relief of those stitches so that they stay aligned with the rows on a fold.

The survey script takes an absolute output directory, then `kettle` or `later`, optionally a directory
of previously imported `<id>.scn` files for same-frame material comparisons, then optional model ids.
Use `line` for speech or `cost` with the originals for the interleaved group and close view. For example

```sh
SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/people_survey.gd -- "$out" kettle "$originals" cost > "$out.log"
tools/run.sh python python3 tools/people/cast_times.py "$out.log"
```

For an acting comparison, run the same `game/tests/people_acting.gd` from both projects. It seeds the room
at 180 and writes one record per actor per tick, including the pre-roll before the first animation update.
The optional `track` flag stops only the test's dummy audio playback so that the original recorded lip data
advances on the simulation clock. The ordinary game follows the audio device. For example, use separate
output folders for the original and revised captures, then compare the traces.

```sh
SIZE=3840x2160 GAME="$project" tools/run.sh render --fixed-fps 30 --disable-vsync --script "$PWD/game/tests/people_acting.gd" -- "$out/poses" id=cs_kettle level=kettle quality=2 resolution=1 moss=1 track at=2.2,3.0,7.6,8.65,11.3,12.5,19.0,21.8 out="$out/f"
tools/run.sh python python3 tools/people/acting.py "$before/poses" "$after/poses"
```
