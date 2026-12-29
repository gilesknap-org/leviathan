# The Foreman

Run from `deep/` with Blender 4.5, Godot 4.7.2 and Python 3 with NumPy and Pillow. The scripts use a private scratch directory and a local copy of the game's imported project. Do the two Blender steps and the texture work on the build machine. The baseline for this rebuild is the model in `d58d785f`.

```sh
S="$HOME/.cache/lev-scratch/new_skin/D"
mkdir -p "$S"/{before,after,data,cache,temp}
export CREATURE_CACHE="$S" XDG_DATA_HOME="$S/data" XDG_CACHE_HOME="$S/cache" TMPDIR="$S/temp"
export OPENBLAS_NUM_THREADS=1
git show d58d785f:deep/game/models/creatures/foreman.glb >"$S/foreman.glb"
```

Use the CC0 Blender human base bundle linked in `tools/creatures/base_extract.py`. The same `base/body.npz` serves the host and the Foreman. Extract it once if the scratch directory has no base.

```sh
tools/run.sh blender tools/creatures/base_extract.py "$S/human_base_meshes_bundle.blend"
tools/run.sh blender tools/foreman/foreman.py "$S"
tools/run.sh python python3 tools/foreman/coat.py "$S" 4096
tools/run.sh python python3 tools/foreman/check.py "$S/foreman.glb" game/models/creatures/foreman.glb
tools/run.sh import
tools/run.sh python python3 tools/foreman/compress.py
tools/run.sh import
```

The scripts use metres, +Y forward and +Z up until the GLB writer. Keep every moving piece in the original skeleton's rest space. The two ends of a hydraulic link are weighted from their pins so each stroke follows the two existing joint transforms. The moving tool heads have their own rigid weights. The operators in the cutscene and on the floor use exactly the same mesh. BodyMap already has frozen dimensions for all four lids. Avoid deriving them from this build.

`assembly.bin` is a temporary Python pickle for the colour pass. Only read a file just written by the Blender step. The writer copies the donor's hierarchy, animation sample buffers and inverse binds. The four maps share one atlas layout and the engine's existing wound and emission path. The procedural face uses the coordinate system in `tools/creatures/basemesh.py`. All other parts are generated from profiles. A quick iteration can use 2048 in place of 4096.

## Tests

```sh
tools/run.sh check
tools/run.sh test smoke foreman_hook foreman_parts haldie_parts
tools/run.sh headless --script res://tests/creature_reference.gd -- "$S/after"
tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l2_workings/test/pair_rooms.gd delay=40 loss=2 most=490 rooms=floor
```

For the physical comparison, run `creature_reference.gd` with the original imports before swapping the model. Compare `hits.txt` and `creature_rigs.json` in the two scratch folders. The first records moving targets. The second includes ragdoll and post-uncover dimensions. Raw skin measurements in the other output are expected to differ.

## Photographs

Load the original as a second, temporary import on the photo machine. An existing copy of its original imported scene with its eight original textures still mounted also works. Do not commit the donor.

```sh
mkdir -p game/tests/foreman_donor
cp "$S/foreman.glb" game/tests/foreman_donor/foreman.glb
tools/run.sh import
export SIZE=3840x2160
for take in "foundry comparison" "portrait round" "combat live" "cost bench"; do
    while pgrep -x StationNine.x86; do sleep 10; done
    tools/run.sh render --fixed-fps 30 --disable-vsync --script res://tests/foreman_film.gd -- "$S/${take% *}" "${take#* }" res://tests/foreman_donor/foreman.glb
done
tools/run.sh python python3 tools/foreman/sheets.py "$S" "$S/plates" 20 155 246 363
```

The last four arguments pick frames from the live run. Select them after reading the phase and clip log. Use `round` for short takes under both lamps and the scene's own camera. The photo script alternates meshes on a shared skeleton without a simulation step. The staged poses use the existing AnimationPlayer. The live test uses the cutting floor encounter with an invulnerable player, scripted damage and hook inputs. The GPU benchmark takes two warmed 71-frame medians per costume and viewpoint.

The dead operator uses the same CC0 head, hollowed at the temples and pulled off centre at the mandible. The lower teeth use a small fraction of the operator bone so they trail the existing head nod. The cords, dry web, eye cluster and veined amber sockets are all part of this one skin. The existing living shader supplies the pulse. For the optional three-way studies, also mount the clean pass from `c8d25041` and record its `round` in `$S/healthy` before the production capture.
