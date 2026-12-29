# LATER • The Mother

A Blender build from the original locations of the neck, claws and jaws. The pieces use +Y forward and +Z up, in metres. The body holds all four slings. The amber, its folded knee impressions and its veins follow the four original sac bones. The generator reads the donor to retain all nodes, binds, clip samples and hierarchy. It needs no other source.

## Build

Start in deep/ with Blender 4.5, Godot 4.7.2 and Python 3 with Pillow and NumPy. Use the build machine for the model, textures, import and tests. Use an isolated imported project and scratch area. Keep the original imported scene and maps available separately on the photo machine to make the comparison.

```sh
S="$HOME/.cache/lev-scratch/new_skin/D"
mkdir -p "$S"/{before,after,data,cache,temp}
export XDG_DATA_HOME="$S/data" XDG_CACHE_HOME="$S/cache" TMPDIR="$S/temp" OPENBLAS_NUM_THREADS=1
git show caf1f923:deep/game/models/creatures/brood.glb >"$S/brood.glb"
tools/run.sh blender tools/mother/damson.py "$S"
tools/run.sh python python3 tools/mother/bloom.py "$S" 4096
tools/run.sh python python3 tools/foreman/check.py "$S/brood.glb" game/models/creatures/brood.glb
tools/run.sh python python3 tools/mother/envelope.py "$S/brood.glb" game/models/creatures/brood.glb
tools/run.sh import
tools/run.sh python python3 tools/foreman/compress.py brood_damson
tools/run.sh import
```

The intermediate assembly.bin is a pickle. Read only the file just generated locally. Delete it after the bake. Use 2048 for faster proofs. The same script that compacts the suit atlases writes the Mother's atlas. The normal, ORM and emission maps stop at 2048.

## Checks

```sh
tools/run.sh check
tools/run.sh test smoke climbs rules brood_parts foreman_parts
tools/run.sh headless --script res://tests/creature_reference.gd -- "$S/after"
tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/l5_engine/test/pair_engine.gd delay=40 loss=2 most=490 rooms=fight
```

Run creature_reference on the original import first, with the before folder as its argument. Compare hits.txt and creature_rigs.json. The hit shapes use the original frozen BodyMap. The check in envelope.py reports a different measurement, the change in the six extremes of each drawn and posed mesh in millimetres. The input comparison checks the clips and hierarchy first.

## Pictures

Use the graphics machine when the game is closed. For the donor, import a temporary second copy under game/tests/brood_donor or pass its original external imported scene with its maps mounted. The two share the existing skeleton and lights in each shot. The test alternates meshes between draws without advancing physics. The wake and birth shots use the in-game cameras. Pose studies seek the original clips. The live fight uses an invulnerable player and scripted damage.

```sh
export SIZE=3840x2160
O="$(git rev-parse --path-format=absolute --git-common-dir)/../_claude/new_skin/LATER/D"
mkdir -p "$O/raw"
for take in all heart live bench; do
    while pgrep -x StationNine.x86; do sleep 10; done
    tools/run.sh render --fixed-fps 30 --disable-vsync --script res://tests/brood_film.gd -- "$O/raw/$take" "$take" res://tests/brood_donor/brood.glb
done
for take in all heart live; do
    tools/run.sh python python3 tools/mother/proofs.py "$O" "$take" "$take"
done
tools/run.sh python python3 tools/mother/proofs.py "$O" all details
```

Use first for a shorter take of the wake, the six and fifteen metre views, both sides, the rear and the empty slings. The benchmark measures two 71-frame medians per view after warming each costume. Both models remain resident for the test.
