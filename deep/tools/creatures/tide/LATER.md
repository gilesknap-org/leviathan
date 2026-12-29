# LATER · The two exposed crews

All commands assume the deep directory. Use the build cache in [SHIFT.md](SHIFT.md). The ten fits, the original template and the amber comparison set must be available. Leave the three damage groups, the animation, the base atlas, the order of the original looks and the JSON hit records alone. These two treatments have no independent equipment. Each vertex can move up to 77 mm from the corresponding fitted worker. A conservative emission mask locks faces that could touch the lit parts of the head. A second test checks the actual exported triangles against the accepted ten.

The extra coordinate set belongs only to the mineral finishes. The first component stores salt. The second stores a negative lateral coordinate for downward streaks on the exposed crew, or a positive ore dose for the mill crew. The shared 512-pixel tile stores two normal components and a fractured height pattern. The original surface supplies occlusion and pigment under the deposits. The salt has narrow dark gaps, rust along the margins, a damp underlayer and a fine clearcoat glint. The press flattens the free edges of the shoulder and opens the outer forearm along a crooked slot. The dust on the cloth catches in creases and over the knees. The actual hook and the elbow still follow the same bones.

For another treatment, start with a fitted worker. Select the intended slots in late.py and append zero-weight rows referring to their original cuts. Keep a one-to-one mapping between the original vertices and the changed surface. Taper offsets to nothing at the joints and around the luminous charts. Reuse the fitted skin weights. Update the slot and coverage assertions for the new crew. Recheck the run, both falls and the weak points afterwards.

## Build and check

Use Bash and an isolated Godot data directory. Complete the close-light build in SHIFT.md and the ordinary crew retake in [READABILITY.md](READABILITY.md) first. Start all fourteen fits with the archived wardrobe palette. Copy the current late.py over the archived finish pass before generating the clothes. This keeps the mill crew unchanged and applies the washed grey denim to the six outdoor fits. The outdoor pass changes only body vertex colours. Its alpha suppresses the shared dirt pattern on the thighs and leaves heavier deposits at the cuffs. The script archive does not change the checkout. Running late.py with the same rows leaves the manifest unchanged.

```bash
set -euo pipefail
T=tools/creatures/tide
M=game/models/creatures
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
export XDG_DATA_HOME="${CREATURE_CACHE:?set the prepared cache}/data"
src=$(mktemp -d "$CREATURE_CACHE/late-XXXXXXXX")
git archive a9b749506b95f1dbcfbdd3e58370d055c6d51e22 "$T" | tar -x -C "$src"
cp "$T/late.py" "$src/$T/"
read -ra group <<< "$(tools/run.sh python python3 "$T/late.py")"
cp "$M/host.looks.json" "$CREATURE_CACHE/shift/"
tools/run.sh python python3 "$T/crust.py"
tools/run.sh python python3 "$src/$T/shift.py" "${group[@]}"
for id in "${group[@]}"; do
    cmp "$CREATURE_CACHE/shift/miner_$id.glb" "$M/miner_$id.glb"
done
cp "$M"/miner_*.glb "$CREATURE_CACHE/shift/"
while pgrep -x StationNine.x86; do sleep 5; done
tools/run.sh import
tools/run.sh python python3 "$T/verify_late.py"
tools/run.sh python python3 "$T/verify_amber.py"
tools/run.sh python python3 "$T/verify_shift.py"
tools/run.sh blender "$T/pressure.py"
tools/run.sh headless --script "$PWD/$T/routes.gd"
tools/run.sh headless --script "$PWD/$T/check_shift.gd" -- plain {1..10} "${group[@]}"
```

## Images and cost

Set L to a separate LATER output directory. The camera uses worker 5, the same mark, light and scene for both cuts. The second six-metre angle has an obstruction in front of the outdoor subject. Use the first for the whole shape. The studio test isolates the two changes over the ten existing outfits. Six miners are frozen at the same offsets in a run cycle. A block contains 20 warm-up frames and 48 samples. The printed times are GPU median, 95th percentile and maximum in ms, followed by draw calls and primitives. Memory is total renderer allocation after each line is added, with the first line still resident. These timings exclude AI and level rendering.

```sh
: "${L:?set L to a LATER output directory}"
for trade in storm stamp; do
    while pgrep -x StationNine.x86; do sleep 5; done
    SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync \
        --script "$PWD/$T/canteen.gd" -- "$PWD/$T/shore.gd" "$L/detail" "$trade" detail
done
for mode in six side; do
    tools/run.sh python python3 "$T/shore_sheet.py" "$L/detail" "$mode"
done
tools/run.sh python python3 "$T/motion_sheet.py" "$L/detail"
while pgrep -x StationNine.x86; do sleep 5; done
SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync \
    --script "$PWD/$T/canteen.gd" -- "$PWD/$T/bench_late.gd"
```


For the full comparison set a dedicated timing folder and supply a renderer
that reserves the workstation. The clock script mounts an isolated copy of
the two original skins from 6e9fbf4b for the duration of this process, then
removes the temporary link. It refuses to replace an existing donor link.

```sh
export RENDER_RUNNER="$HOME/.cache/lev-scratch/alone.sh"
"$T/clock_late.sh" "$L/timing"
```

The room uses the actual Station canteen and the player lamp. The four
groups are the original game mesh on this engine, the ten-worker wardrobe,
the salt finish and the ore finish. They share the same six positions and
run phases. The five common cuts are 5, 4, 8, 3 and 2. The sixth position
reuses 5. The camera is fixed for each distance. Four balanced orders switch
which group is visible. For each, 24 warm frames precede 48 timed frames.
The report uses the median of the four block medians, median of block p95
values and worst individual frame. This is the cost of changing the art
in a frozen scene. The comparison includes current engine changes on every
group. The script then clears the room for the separate LOD test.
