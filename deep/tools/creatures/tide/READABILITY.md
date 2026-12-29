# Miner visibility

Work from deep/ on a machine with Godot, NumPy, Pillow and DejaVu Sans.
The game directory must have its imports. Set CREATURE_CACHE to an isolated
directory outside the game. The donor archive is the original at 6e9fbf4b.
Use a disposable data folder for all photographs.

## Material build

Follow SHIFT.md to populate the fitting cache. For a change to crew.py
alone, copy the current host.looks.json into the existing cache and rebuild
only the vertex colours and outfits.
After the build, verify_dye.py checks that each complete GLB differs from
the film cut only in the byte ranges occupied by COLOR_0.

```bash
set -eu
T=tools/creatures/tide
S=${CREATURE_CACHE:?}
export XDG_DATA_HOME="$S/data" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
mkdir -p "$XDG_DATA_HOME"
cp game/models/creatures/host.looks.json "$S/shift/"
bash "$T/shift.sh" wardrobe {1..10}
cp "$S/shift/"miner_{1..10}.glb game/models/creatures/
tools/run.sh python python3 "$T/verify_dye.py"
```

The shared atlas stores the local colour and material masks. The garment
carries linear RGB as a dye and alpha as a fraction of retained original
fabric. The revised shader uses the baked cloth mask, original value and
the vertex dye to keep folds readable. The same variable darkens the cloth
in sheltered creases. No change to the rig, UVs, clips or emission map is
needed. A change to the shader alone needs no outfit build.

## Camera check

The baseline named ref2 is the first film wardrobe at c6ee34f3. Capture
it before installing the new clothes. To assess just one version, use the
same directory as ref2 and as the final run, with the matte option on the
first capture. The baseline and revised suits must have identical outlines
to reuse the same silhouettes. Use a fresh cache for a different set.

```bash
T=tools/creatures/tide
S=${CREATURE_CACHE:?}
export XDG_DATA_HOME="$S/data" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
bash "$T/paired.sh" prepare
trap 'bash "$T/paired.sh" clean' EXIT
tools/run.sh import
capture_miners() {
    local sample=$1
    shift
    while pgrep -x StationNine.x86; do sleep 5; done
    SIZE=1920x1080 LIMIT=550 tools/run.sh render --fixed-fps 60 --disable-vsync \
        --script "$PWD/$T/canteen.gd" -- "$PWD/$T/meter.gd" "$S/$sample" "$@"
    tools/run.sh python python3 "$T/meter.py" "$S/$sample" "$S/ref2"
}
capture_miners ref2 matte
# Install the revised wardrobe and shader here, then refresh imports.
tools/run.sh import
capture_miners fitted
while pgrep -x StationNine.x86; do sleep 5; done
SIZE=1920x1080 LIMIT=200 tools/run.sh render --fixed-fps 30 --disable-vsync \
    --script "$PWD/$T/canteen.gd" -- "$PWD/$T/march_pair.gd" "$S/proof/fitted"
tools/run.sh python python3 "$T/read_sheet.py" "$S" "$S/proof" fitted
```

The first three scripts take the photographs, measure them and reproduce
the film mark on the same skeleton pose. The last writes march.jpg,
eight.jpg, film.csv, faded.csv and table.md into the proof directory.
The table describes the metric, background and window boundaries. The
camera near plane suppresses intervening scenery and does not remove water
or lamp shadows. A single frozen walk pose and the head window are
approximations. The per-view CSV includes exceptions to the medians.
