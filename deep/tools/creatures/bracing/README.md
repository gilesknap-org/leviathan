# Spitter and Prop shoe

Run from deep with Blender 4.5, Python 3, NumPy and Pillow. The one-time input is the original spitter GLB. The unmodified rig and clips belong to that donor. Keep its animation JSON and the approved body measurements unchanged.

```sh
export CREATURE_CACHE="$HOME/.cache/lev-scratch/new_skin/C"
export XDG_DATA_HOME="$CREATURE_CACHE/data" OPENBLAS_NUM_THREADS=1
T=tools/creatures/bracing
mkdir -p "$CREATURE_CACHE"
git show 762e83f7:deep/game/models/creatures/spitter.glb > "$CREATURE_CACHE/spitter.glb"
tools/run.sh blender "$T/sculpt.py"
tools/run.sh python python3 "$T/bake.py"
tools/run.sh import
tools/run.sh blender "$T/check.py"
tools/run.sh test creature_rigs creature_looks spitter_skin creature_surface spit
```

The first stage builds the lofts on the original Blender bone frames. It computes two ambient occlusion fields so the ordinary mantle cannot cast onto the prop sockets. The second bakes material, colour, emission, occlusion and normals in each loft's own coordinates. Use DRAFT=1 for half-resolution review. The import extracts the JPEGs. Keep the generated masks and all BC7 import settings. The local skin.pkl intermediate can be removed after the last bake.

The body, mantle and sac make the ordinary animal. A timber look hides the mantle and selects the four joined sockets. The dry deposits select another small mesh on top of the ordinary one. The fixed spawn keys and level defaults are in spitter.looks.json. A plain undressed game actor has the mantle. In Blender the optional meshes are visible together, so hide the unselected pieces before inspecting it.

## Photos

Use a fresh comparison directory. The original scene needs its original import settings and a separate resource path. Remove that temporary directory from the checkout after review. The photography script uses the Workings scene, player lamp settings and a held pose. The timing run with two spitters alternates pairs on identical marks, first old, then new twice, then old again. The animation sheet keeps the sac intact as in a head kill. An extra pose shows the open cup.

```sh
mkdir "$CREATURE_CACHE/bracing_donor"
git archive 762e83f7 game/models/creatures/spitter.glb game/models/creatures/spitter.glb.import 'game/models/creatures/spitter_*.jpg*' | tar -x -C "$CREATURE_CACHE/bracing_donor" --strip-components=3
sed -i '/^uid=/d;s@res://models/creatures/@res://bracing_donor/@g' "$CREATURE_CACHE/bracing_donor/"*.import
ln -sT "$CREATURE_CACHE/bracing_donor" game/bracing_donor
tools/run.sh import
for look in old plain prop_shoe chalk; do
    while pgrep -x StationNine.x86; do sleep 15; done
    SIZE=3840x2160 tools/run.sh render --disable-vsync --script "$PWD/$T/proof.gd" -- "$look" "$CREATURE_CACHE/$look" all
done
for look in plain prop_shoe; do
    while pgrep -x StationNine.x86; do sleep 15; done
    SIZE=3840x2160 tools/run.sh render --disable-vsync --script "$PWD/$T/proof.gd" -- "$look" "$CREATURE_CACHE/$look" paired
done
tools/run.sh python python3 "$T/sheets.py"
unlink game/bracing_donor
```

The mesh comparison samples eight points on every clip and checks bone identity, animation samples, weight sums, UV areas and nearest surfaces. Its exterior estimate casts 26 rays against the original triangles to reject deep interior overlaps. Physical collision, ragdolls, selection and look swaps are checked independently by the game tests.
