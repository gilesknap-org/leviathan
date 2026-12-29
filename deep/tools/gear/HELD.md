# First-person finishes

Start in `deep` with imported first-person models. The source is each shipped GLB, including its embedded JPEG bakes. The geometry, original lights, cuff, markings, clip tracks, sights, muzzle and reload timing come from that file and the existing weapon code. No gameplay script reads the bake tools.

The bake reads triangles, split normals and packed UVs directly. It puts positions back in the right glove or the tool maker's coordinate system using the rest transforms. The two gloves use the same texels, so only the right side needs sampling. The back, palm and sleeve get different finishes. The bellows, hardware and gauge keep their original design. On metal, the angle between adjacent faces identifies projecting edges for abrasion and inside corners for oil. This survives UV cuts. Short cuts have a bright raised lip, and the back of the rivet gun has concentric tool marks. The three surface maps include these changes in the normal, colour and packed occlusion, roughness and metal channels.

## Build

Use Blender 4.5 with its bundled NumPy and system Python 3 with Pillow. The shell script runs the bakes and two Godot imports. On a CPU build machine that has only the sources, run the Blender lines there, copy back the wear directory and run the import steps on the machine used for capture. The first import creates texture metadata. The second assigns BC7 with mipmaps and applies the shared materials.

```bash
tools/gear/make_wear.sh
# To rebuild only one surface
tools/gear/make_wear.sh breacher
```

## Compare

Set `old_game` to an absolute path to the unmodified, imported game and `out` to a new folder. Capture both sides with the same Godot version and GPU. Use the shared workstation's exclusive wrapper for accepted timings by exporting its absolute path in RUN.

```bash
for size in 1920x1080 3840x2160; do
    GAME="$old_game" SIZE="$size" tools/gear/held.sh "$out/old"
    SIZE="$size" tools/gear/held.sh "$out/new"
done
python3 tools/gear/check_held.py "$old_game" "$out"
tools/run.sh python timeout 600 python3 tools/gear/held_sheet.py "$out"
GAME="$old_game" tools/gear/held.sh "$out/old_cost" bench
tools/gear/held.sh "$out/new_cost" bench
tools/gear/held.sh "$out/paired" paired
```

The camera, weapon and idle frame are fixed in the canteen. The stage uses the game's actual near clip, FOV, fill light, lamp, sight alignment and held-low transform. Breathing offset is set to zero for both pictures. Holding aim leaves the spanner in its resting pose. The sheet crops the lower right of each frame and pairs the original above the new one. Full frames stay alongside the logs.

The bench gives GPU render time and renderer memory counters for one build. The paired test measures only the GPU change from the maps. Both sets stay loaded. For each pose it times the original, replacement, replacement and original again with the lamp on. Each sample discards 40 frames and takes the median of 80. Three repetitions give the median of the three differences. This reduces errors from clock drift within a run. Neither test includes presentation, startup or active combat.
