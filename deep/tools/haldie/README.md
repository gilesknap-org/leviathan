# Happy Haldie

Run from `deep/` with Blender 4.5 and Godot 4.7.2. Build and test on a machine with its own imported project. Use a fresh directory for each shoot.

```sh
scratch="$HOME/.cache/lev-scratch/new_skin/D"
mkdir -p "$scratch"/{temp,data,cache,plates}
export XDG_DATA_HOME="$scratch/data" XDG_CACHE_HOME="$scratch/cache" TMPDIR="$scratch/temp"
tools/run.sh blender tools/haldie/haldie.py
tools/run.sh import
tools/run.sh test haldie_flinch haldie_parts smoke
tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://levels/heights/test/pair_hatch.gd delay=40 loss=2 most=400 rooms=all
```

The Blender file is built entirely in memory. `press.py` converts Y-up metres facing −Z to Blender coordinates and casts short hemispheres per vertex for occlusion. Keep one material-less mesh per original pivot. The only extra part is the flywheel, a child of the engine. Its rotation follows the drill and stops with it. The GLB has no skeleton, animations or collision. Preserve the original gameplay measurements in `haldie_model.gd`.

In the GLB, COLOR_0 stores sRGB numbers as linear data. TEXCOORD_0 stores roughness and metalness (2 for the hot core). TEXCOORD_1 stores edge exposure and openness. Godot generates the LODs at import. The shared opaque shader projects the game's existing CC0 wear map in each part's local coordinates. The damaged joint instances get their settings from the existing phase. Induction figures always use the initial state.

The original movable pieces in the Heights layout and the legacy induction scene remain as photo references. Neither supplies the runtime skin. The illustrated posters and height boards have their own artwork.

## 4K contact sheets and paired timings

On the rendering workstation, after import, run each job separately when the game is idle. The picture script switches geometry on the same joints before advancing time. It saves original and rebuilt frames, and uses the project FOV. The one-metre close-up is measured from the face of the drum, about two metres from the actor origin. The other distances are from the origin.

```sh
export SIZE=3840x2160
for task in comparison live induction bench; do
    while pgrep -x StationNine.x86; do sleep 10; done
    folder=$task
    if [ "$task" = comparison ]; then folder=final; fi
    tools/run.sh render --fixed-fps 60 --disable-vsync --script res://tests/haldie_film.gd -- "$scratch/$folder" "$task"
done
tools/run.sh python python3 tools/haldie/sheets.py "$scratch" "$scratch/plates" 4 6 8 10
```

The last four arguments select zero-based frames from the live take. Choose them after checking the log for the jump and attacks. A shorter shoot accepts `round`, `survey` or `studio`. The bench alternates old, new, new, old with 94 warm-up frames per block, then reports 71 viewport GPU samples. Both generations stay resident throughout. Those totals include level and camera resources.
