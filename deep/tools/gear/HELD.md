# First-person finishes

Start in `deep` with imported first-person models. The source is each shipped GLB, including its embedded JPEG bakes. The geometry, original lights, cuff, markings, clip tracks, sights, muzzle and reload timing come from that file and the existing weapon code. No gameplay script reads the bake tools.

The bake reads triangles, split normals and packed UVs directly. It puts positions back in the right glove or the tool maker's coordinate system using the rest transforms. The two gloves use the same texels, so only the right side needs sampling. The back, palm and sleeve get different finishes. The bellows keep the original five rolls. The new finish adds scuffs and shallow dents to the rubber. The clamp, depth gauge and latch stay clear of the wear masks. On metal, the angle between adjacent faces identifies projecting edges for abrasion and inside corners for oil. This survives UV cuts. Short cuts have a bright raised lip, and the back of the rivet gun has concentric tool marks. A three-dimensional noise field cuts chips into the primer across the bevels. Wear follows the hammer slots, the crank and the rubbed rails of the spanner. Oil settles below screws and behind the cable drum. The gauge uses the same coordinate frame as the original dial, so the extra grime stops at the rim and the needle keeps its original material. No new lettering is drawn.

The three maps store colour, tangent normals and packed occlusion, roughness and metal. The arm set is 4096². The original bakes are interpolated once and the new stitches, dents, dirt, twill and grain are calculated in the full 4096² grid. Tool bakes match their original resolution, 2048² for long tools and 1024² for the flare and injector. Post-import assigns the maps to duplicates of the imported materials on the existing meshes. The original JPEGs extracted by Godot are still in the tree. They supply the comparison in the timing tool and the original emission. Use the inventory from check_held.py to count loaded surface sets, distinct from the size of the source tree.

## Build

Use Blender 4.5 with its bundled NumPy and system Python 3 with Pillow. The shell script runs the bakes and two Godot imports. On a CPU build machine that has only the sources, run the Blender lines there, copy back the wear directory and run the import steps on the machine used for capture. The first import creates texture metadata. The second assigns BC7 with mipmaps and applies the shared materials.

```bash
tools/gear/make_wear.sh
# To rebuild only one surface
tools/gear/make_wear.sh breacher
```

## Compare

Set `old_game` to an absolute path to the unmodified, imported game and `out` to a new folder. Capture both sides with the same Godot version and GPU. For exclusive timings on a shared workstation, set RUN to the absolute path of the slot wrapper before the bench and paired commands, then unset it afterwards.

```bash
for size in 1920x1080 3840x2160; do
    GAME="$old_game" SIZE="$size" tools/gear/held.sh "$out/old"
    SIZE="$size" tools/gear/held.sh "$out/new"
    GAME="$old_game" SIZE="$size" tools/gear/held.sh "$out/other/old" extras
    SIZE="$size" tools/gear/held.sh "$out/other/new" extras
    tools/run.sh python timeout 600 python3 tools/gear/held_extras.py "$out/other" "$size"
done
tools/run.sh check
tools/run.sh test held_finish rules smoke pad pad_reload climbs
tools/run.sh headless --fixed-fps 60 --script res://tests/run_all.gd -- ladders
python3 tools/gear/check_held.py "$old_game" "$out"
tools/run.sh python timeout 600 python3 tools/gear/held_sheet.py "$out"
tools/run.sh python timeout 600 python3 tools/gear/held_finish.py "$out"
GAME="$old_game" tools/gear/held.sh "$out/old_cost" bench
tools/gear/held.sh "$out/new_cost" bench
tools/gear/held.sh "$out/paired" paired
python3 tools/gear/held_cost.py "$out"
```

The camera, weapon and idle frame are fixed in the canteen. The stage uses the game's actual near clip, FOV, fill light, lamp, sight alignment and held-low transform. Breathing offset is set to zero for both pictures. Holding aim leaves the spanner in its resting pose. The three-column sheet crops the lower part of each frame and pairs the original above the new one. The last two pairs use pixels at 1:1. The other sheet shows the arc lance at rest and aimed, the three borrowed items at rest, and the use animation of the empty hand. The last proof places the two versions side by side in native 1080p crops. Its three sleeve measurements use the same boxes in both frames. Full frames stay alongside the logs.

The bench gives GPU render time and renderer memory counters for one build. The paired test measures only the GPU change from the maps. Both sets stay loaded. For each pose it times the original, replacement, replacement and original again with the lamp on. Each sample discards 40 frames and takes the median of 80. Three repetitions give the median of the three differences. This reduces errors from clock drift within a run. Neither test includes presentation, startup or active combat.
