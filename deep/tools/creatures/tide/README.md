# Water line

Run from deep/ using Blender 4.5, Godot 4.7.2, Python 3 with Pillow and NumPy, and DejaVu Sans.
The files in game are ready to play. The costly intermediate meshes live only in the cache.
Use a clean cache per checkout. A rebuild needs the previous GLB as a rig and animation donor.

```sh
export CREATURE_CACHE="$HOME/.cache/lev-scratch/new_skin/B"
S="$CREATURE_CACHE"
T=tools/creatures/tide
M=game/models/creatures
export XDG_DATA_HOME="$S/data" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
export SHEETS="$S/evidence"
mkdir -p "$S" "$SHEETS"
cp "$M/host.glb" "$M/skitter.glb" "$S/"
tools/run.sh import
```

When starting a **new** conversion, record the actual game measurements on the original imports before altering the meshes. Use the exclusions and protected head bone in RigHitboxes. In this trial the original GLBs are in commit 6e9fbf4b. Keep the original outlines in the engine's body_sizes.json. Its standard capture omits smaller enemies with spherical hits, so ragdoll.py adds the skitter's physical bones. Skip this step when rebuilding these two replacement skins.

```sh
tools/run.sh headless --script "$PWD/$T/reference.gd" -- "$S/reference.json"
python3 "$T/ragdoll.py" "$S"
"$T/photos.sh" host "$SHEETS" old
"$T/photos.sh" skitter "$SHEETS" old
```

Only the host needs the CC0 bundle and cloth simulation. Reuse the base and suit grid for subsequent sculpts.

```sh
url=$(sed -n '3s/Download \(.*zip\),/\1/p' tools/creatures/base_extract.py)
curl -fsSL "$url" -o "$S/base.zip"
unzip -jo "$S/base.zip" '*.blend' -d "$S"
tools/run.sh blender tools/creatures/base_extract.py "$S/human_base_meshes_bundle.blend"
tools/run.sh blender "$T/drape.py"
```

Build one creature at a time. The wrapper runs separate jobs for each stage. Supply a second argument to resume at a specific stage, for example `host_parasite-first`, `host_parasite`, `host_body-colour`, `skitter-relief` or `finish`. To bake a single channel, use `tools/run.sh blender "$T/forge.py" host bake host_parasite 4096 normal`. A change to the cage requires baking every channel again. A change to neighbouring geometry also invalidates the shared occlusion field. Delete the cached *_light_*.npy files then.

```sh
for id in host skitter; do
    "$T/build.sh" "$id"
    python3 "$T/validate.py" "$S/$id.glb" "$M/$id.glb"
    tools/run.sh blender "$T/fit.py" "$S/$id.glb" "$M/$id.glb"
    tools/run.sh blender tools/creatures/verify.py "$id" turn
    python3 "$T/compress.py" "$id"
    tools/run.sh import
    "$T/photos.sh" "$id" "$SHEETS" new
done
```

For a third creature, implement a recipe with its existing rig and a list of lib.build.Piece entries in atlas order. Keep each removable mesh in its own object. Give each piece a local SDF, relief, material masks, density and an attachment transform with weights. Put instances sharing UVs in the same piece. Budget the triangles **after** instancing. Register the atlas in forge.recipe, channels and build.sh. Use a few centimetres of overlap under moving joints. Check against the original with fit.py. This measures vertex to nearest triangle in both directions on each mesh in bind pose. It does not measure the whole animated envelope. Inspect the moving silhouette in verify.py and proof.gd, especially the contact frame and floor clearance.

The mesh recipe smooths and reduces the base before the last fine carving pass. Sculpt attributes supply signed curvature and material blends. The cage and sources move apart for projection, then the restored assembly supplies 40 occlusion rays and one inward thickness ray per unique vertex. The auxiliary channels modulate ambient occlusion, colour and emission. The projection also writes a low-frequency tissue mask per material for the engine's shared living shader. This adds one texture fetch at close range and no geometry pass. Host masks are 1024 square and the skitter mask is 512 square. Run build.sh with the masks stage to refresh them from the sculpt.

## Review and timing

Keep the reference images and reference.json in the cache when swapping assets. The paired comparison puts the donor GLBs into the loader cache for one process, so the old and new balance samples use the same engine and gun seed. To make a fresh reference.json, run reference.gd with the original imports at 6e9fbf4b.

```sh
# After the replacement. Prepare the original imports, then compare.
"$T/paired.sh" prepare
tools/run.sh import
"$T/check.sh" all
"$T/paired.sh" run host
"$T/paired.sh" run skitter
"$T/paired.sh" clean
```

The final photo suite uses the game imports. For a faster look during iteration, pass a draft GLB as the last argument of proof.gd after `quick`. That preview loads at runtime and skips the LOD import. Use the full imports for all timing and LOD checks. The six-metre reference at the end uses the raw donor in CREATURE_CACHE. Every other original frame comes from the original imported scene.

For a new animal, add its material corrections to tailor.py and check whether mirrored charts can share the pattern. Allow for symmetry when using world coordinates on a chart repeated on several limbs. Extra geometry in the host finish pass is defined in rider.py. finishes.py draws the matching channel strip. Keep the border size and UV remap together. If the appearance of a limb changes across a seam, look first at the local mask and second at island coverage. Inspect the mouth and the bases of claws before committing any new atlas.
