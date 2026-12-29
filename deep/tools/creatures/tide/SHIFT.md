# The canteen

The director's near view is a 1 m Station shot with the lamp on. Use the same room and a second shot at 2.5 m for decisions on finish. For a face crop, raise the camera to the surviving eye. For the group, move the camera to 6 m and keep the original room and lamp. Do not change the light to suit any one face.

The work shift uses the existing skeleton, body, head and arm_hook splits. A seam in a material is cheap but a seam between two different animated meshes may open. Put any gear touching an arm entirely on the corresponding sleeve. Blend the top of a boot down to the shin and keep both feet in the grounded chain. Each outfit can differ in cut and head volume with no changes to hit detection. Recycle the two 4K charts. Empty gutters accept swatches of close-grained fabric, lacquer, binding, leather, cut metal, hair and the underside of a folded plate. Keep one tinted vertex layer on the fitted body. The eye and sac use the same emissive pixels as the first miner.

## First fitting

* 7 · Dive tender, 51. A broad-backed woman in a high tarred collar. Rounded chin and cheeks. Damp dark waves turning at the temple. Salt under the turned edge, an old harness keeper. The first growth pulls the shoulder seam tight.
* 4 · Winch, 59. A straight older man with heavier jowls and nose on the same round head pattern. Silver waves and an iron-grey jaw. Ochre bib and a rope-polished forearm, with two lines of shell growing through the braces.
* 3 · Pump fitter, 43. A man with a long narrow skull and bare temples. Bottle green bib, packed rubber knee, dark roots over the opposite hip. A broad back with the shoulder straps riding farther apart.
* 8 · Shaft crew, 24. A young woman with a narrower jaw on the long face, a short crop, plain smoke canvas under a rubbed keeper, two bright rail marks. A lighter harness and a clean black third-stage seam.

Make the long and round pairs distinguishable even with the same cap and under a single warm source. Judge outline and coat at 6 m before inspecting the mouths.

## Near finish

The shoulder plates have four arcs of accretion. Each has its own centre and worn sections. Use the exposed edge and the underside to set the higher gloss and vary the edge itself in the fitted mesh. The face is reweighted locally below the lower lip. Pull the old sliver of chin on the collar back inside the neck. Keep the upper incisors on the skull. The two hands receive about 9,300 triangles between them, up from 5,750. Subdivision and reduction preserve UV seams. Joint warmth, cooler veins, paler nail beds and the grime along each nail follow anatomical landmarks from the original hand grid.

The two painted areas share the base Host UVs. The first contains skin, canvas, hide, nickel, rubber, rope, oilskin, fittings and binding. The second carries the rider, face and new hair strips. All outfits use one set of maps. Dedicated cutters in crew.py consume each row's parts at build time. The live game only selects a three-surface mesh with a vertex dye layer. The base Host remains the source of clips, materials, hitboxes, split points and the two living masks. The inherited geometry in isolation has no texture images. Look at it through CreatureLooks.actor or the actual enemy.

## Rebuild

Run in deep/ in a checkout with the original trial in its history. Use the same CC0 body.npz prepared by base_extract.py as in README.md. NumPy and Pillow are needed for the Python stage. On the build machine use an isolated cache. Only the Blender pass and paint pass depend on the plain trial. To change a pattern or hair, rerun the wardrobe stage and install only the changed rows.

```sh
T=tools/creatures/tide
export CREATURE_CACHE="$HOME/.cache/lev-scratch/new_skin/B"
export XDG_DATA_HOME="$CREATURE_CACHE/data"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
"$T/shift.sh" prepare
"$T/shift.sh" base
"$T/shift.sh" wardrobe 7 4 3 8
tools/run.sh blender "$T/pressure.py"
```

For a separate render machine, copy the resulting shift directory to the corresponding cache. Install the fitted assets and import before looking at the new costumes. Use the game with no player session running.

```sh
"$T/shift.sh" install 7 4 3 8
tools/run.sh import
tools/run.sh python python3 "$T/verify_shift.py"
tools/run.sh headless --script "$PWD/$T/check_shift.gd" -- plain 7 4 3 8
D="$CREATURE_CACHE/proof"
"$T/canteen.sh" "$D/close" common plain
"$T/canteen.sh" "$D/four" 7 4 3 8
tools/run.sh python python3 "$T/roster.py" "$D/four" "$D/four.jpg" 7 4 3 8
```

The first comparison uses the CommonFight camera. The group uses the actual canteen aisle. Each person faces the same direction in the group. Six metres is the depth of the row, so the distance along the diagonal to the outermost people is a little longer. The individual portraits all use the centre mark. There is no exposure adjustment between subjects. The face crops and labels come from roster.py.

The three pose checks in pressure.py apply the resting miner's torso angles, left reach and leg targets to each fitted skin using the host rig. This is a numerical stress test for stretching. Dressing scenery still uses the separate, uninfected corpse_miner asset. These checks do not replace a floor contact test or fit a hook to a human wrist.

## Full shift

The second pass starts with the head shape and the outermost edge of the collar. The four helmets belong to 4, 6, 8 and 10. Number 4 has the broken lamp mounting, 6 wears the brim high. The other six crowns fit underneath the remaining half of the rider. Knit, tied fabric, shorn scalp, ear protection, an oilcloth rain brim and uncovered curls break up the group. Hair and headwear leave with the head. The knot behind the shoulder keeps its emission map. The outer scutes go from one to two to three, and the rear limbs unfurl with them. Keep the roots on the head mesh even where they take spine and chest weights.

Use the original ten parts records in host.looks.json to select patterns. Colour, angle and local body shaping are in crew.py. X runs from the uninjured side to the hook, Y is forward and Z is up. The light layer used to fade the underlying dye is in the fourth component of COLOR_0. One means the original pigment. Zero means take the luminance of the fold and dye it in the new fabric colour. Shading uses the existing pass.

* 1 · Stores, 54. Full waist, oval face, grey hair and knit roll. A flat folded wallet in worn tobacco canvas.
* 2 · Switchboard, 27. A narrow figure, square chin, close curls and a red tied scarf over ink blue. Three bars on the insulated flap.
* 5 · Cutter, 32. The ear defenders and broad slate back read before the pitted sleeve.
* 6 · Timber setter, 38. A high helmet, a fuller square jaw, a clay zip and light lower seams on both knees.
* 9 · Cabinet repair, 46. Uncovered curls, long cheek line and a faded petrol jacket. Two weights of thread in the repair.
* 10 · Cable rigging, 36. Square skull, deep umber collar and a guard smoothed where a cable returns.

Run the earlier prepare and base stages once. For the complete set, substitute these commands from wardrobe onwards.

```sh
set -- 1 2 3 4 5 6 7 8 9 10
"$T/shift.sh" wardrobe "$@"
tools/run.sh blender "$T/pressure.py"
"$T/shift.sh" install "$@"
tools/run.sh import
tools/run.sh python python3 "$T/verify_shift.py"
tools/run.sh headless --script "$PWD/$T/check_shift.gd" -- plain "$@"
D="$CREATURE_CACHE/proof"
"$T/canteen.sh" "$D/ten" "$@"
tools/run.sh python python3 "$T/roster.py" "$D/ten" "$D/ten.jpg" "$@"
tools/run.sh python python3 "$T/roster.py" "$D/ten" "$D/back.jpg" back "$@"
"$T/canteen.sh" "$D/fights" fights
"$T/canteen.sh" "$D/bench" bench
```

The encounter harness sets up two test groups in an instantiated unmodified Station. The player is invulnerable. AI, animation, navigation, the weapon and the lamp run in game. The benchmark instead holds ten poses still and measures ten copies of the single host, then all ten looks, then the reverse order. It reports Godot's GPU time and memory counters. Use these as a comparison of the two wardrobes under the same lighting. The benchmark excludes weapon effects, an active encounter and the cost of AI.

Build details for verification

During base, pressure.py prepare records the three design-space pose transforms in the scratch cache. load_fit.py identifies the hanging sleeve by tracing its connected vertices below the armpit. It then smooths weights across strained edges at UV seams, keeping the four strongest influences. The fitted mesh pressure check reads back the exported GLB. It calculates the largest increase in edge length across each of the three poses. It fails if any edge lengthens by 80 mm. This is a local diagnostic limit for this suit, independent of the gameplay hitboxes.

For the contact sheet choose two captured ticks in each encounter. These are the two pairs used here. The timing samples start after 20 frames and run to frame 219. The two scenes can overlap with other GPU users on a shared machine. Check concurrent utilisation when interpreting them.

```sh
tools/run.sh python python3 "$T/fights.py" "$D/fights" "$D/fights.jpg" 48 124 48 94
SHEETS="$D" tools/run.sh blender tools/creatures/verify.py host turn
tools/run.sh check
tools/run.sh test creature_looks creature_rigs creature_weight creature_skins miner_skins creature_wounds ground_pose smoke lost_enemy lost_target skitter_wall tells backs ambush spit tokens_released hunting quiet_hunted rules coop encounter_reload shut_doors allies far_side pad sleepers whom encounter_doors dead_checkpoint
tools/run.sh headless --script res://coop/puzzles/tests/net.gd -- acts=res://coop/tests/pair_bodies.gd rooms=all delay=40 loss=2
taskset -c 4 "$T/check.sh" balance shift
```

For the original bot control use the donor procedure in README.md. Pin both runs to the same available core. A clean rebuild from the first four through all ten uses the same original skeleton template.

## Close light and the three riders

On art/b-late use the same preparation as above. The plain step writes a fresh
set of shell charts and masks. The ten outfits use them without embedding
additional textures. The warp, weft and alternating thread crossings of the
twill tile are shared. Its relief fades by 2.1 m. The same player lamp include
used in the cast portraits is compiled only for the miner. Keep the shader
identity check on the detached material path when changing it.

From deep/ use the cache and data variables above, plus a folder for the
original ten. The comparison reads the original triangles directly. It covers
the vertices adjoining lit pixels and tests their positions, UVs, joint IDs
and weights. The amber map itself is unchanged.

```sh
T=tools/creatures/tide
M=game/models/creatures
mkdir -p "$CREATURE_CACHE/amber"
for id in {1..10}; do
    git show "942a6896:deep/$M/miner_$id.glb" > "$CREATURE_CACHE/amber/miner_$id.glb"
done
"$T/shift.sh" prepare
"$T/shift.sh" base
python3 "$T/twill.py"
"$T/shift.sh" wardrobe {1..10}
"$T/shift.sh" install {1..10}
tools/run.sh import
tools/run.sh python python3 "$T/verify_amber.py"
tools/run.sh python python3 "$T/verify_shift.py"
tools/run.sh headless --script "$PWD/$T/check_shift.gd" -- plain {1..10}
tools/run.sh blender "$T/pressure.py"
"$T/canteen.sh" "$CREATURE_CACHE/row" {1..10}
tools/run.sh python python3 "$T/roster.py" "$CREATURE_CACHE/row" "$CREATURE_CACHE/backs.jpg" back {1..10}
"$T/canteen.sh" "$CREATURE_CACHE/beam" beam
```

The three profiles use the same saved key as the clothes. The brood has
four non-luminous lobes outside the amber, with the distal leg turned out.
The moult has short dorsal hooks and a spent outer membrane. The fold has a
long ridge and one inward-curled leg. Both sockets stay seated. The fitted
surfaces and the attachment of the entire colony to the head are unchanged.

In a beam capture the suffix 0 means standard creature lighting and 1 means
the shared cast lamp. Both use the new surfaces. A live encounter follows
the static views, with extra captures near frame 124. Live enemy positions
vary slightly from run to run.
