# Matched creature plates

Start in `deep` with the original creature imported. Use the same checkout, engine, screen size and GPU for both runs. The third argument of `portrait.sh` selects a new folder so you can keep additional trials too.

```sh
export CREATURE_CACHE="$HOME/.cache/lev-scratch/new_skin/A/cache"
export TMPDIR="$(dirname "$CREATURE_CACHE")"
export XDG_DATA_HOME="$TMPDIR/data"
mkdir -p "$CREATURE_CACHE" "$XDG_DATA_HOME"
out="$TMPDIR/pictures"
id=skitter
cp "game/models/creatures/$id.glb" "$TMPDIR/original_$id.glb"
tools/run.sh headless --script "$PWD/tools/creatures/measure.gd" -- "$id" "$TMPDIR/${id}_bounds.json"
python3 tools/creatures/inventory.py "$id"
tools/creatures/portrait.sh "$id" "$out" old all
```

Use `measure.gd` once on the shipped skin for a new creature. Keep the resulting bounds file as an independent check. The engine reads its frozen sizes from `enemies/body_sizes.json`. Generate those with `tests/creature_reference.gd` on the approved base. It covers a skeleton with a single outline, including a weak head where present. For an animal with separate breakable plates or sac meshes, first match its exclusions in RigHitboxes and check the separate meshes too.

Once the replacement model is in the Blender cache, run the following. The fit check expects the same scene hierarchy and bones. `import_skin.sh` preserves all clip samples from the reference and compresses only this creature’s generated maps. Keep the JSON clip data in place.

```sh
tools/creatures/import_skin.sh "$id" "$TMPDIR/original_$id.glb"
SHEETS="$TMPDIR" tools/run.sh blender tools/creatures/verify.py "$id" turn
tools/creatures/portrait.sh "$id" "$out" new all
tools/run.sh python python3 tools/creatures/proof.py "$id" "$out"
```

Where the shared living material is installed, the stills use its untinted base look, no wounds and a fixed emission level. Use the companion `res://tests/creature_film.gd` for the live engine including pose adjustments and pulse. The script saves 4K High JPEGs on the hidden display. Studio distances are measured from the focus point. The creature turns under stationary lights. The 1 m view is a detail view, with a higher focus for a person's face. The animation strips sample eight equally spaced times, omitting the duplicate end of a loop. The canteen, workshop and pump hall use the level and its lights, with the lamp at normal energy adjusted for the nearest wall. Stations are fixed in world space. The photos have one model. Only the timing pass adds more, for five small or three human-sized actors total. This measures GPU rendering with fixed poses and excludes AI, networking and combat effects. Visible studio primitive counts include two floor triangles.

The modes are `quick` for the first two distances, `studio` for the full set including strips, `field` for levels only, `bench` for timing only or `all`. Use `sheet` for the same pictures as `all` without timing or group draws. For another level pass a fifth argument giving an absolute path to a JSON file like this one. Set the three names in the same order on `proof.py --sites canteen shop pump`.

```json
{"level":"l1_station","sites":[["canteen",4.8,0,-37.5,0,-25],["shop",31.8,0,-27.6,90,40],["pump",34,-4,-73,0,150]]}
```

Each site gives a short filename, three floor coordinates, the camera yaw and the angle to turn the creature away from the camera in degrees. Inspect the six photos for obstructions when choosing new sites.

Use the following to compare the silhouette at the same six-metre sightline with the lamp off and on. Pass `GAME=/path/to/original/game` to the first capture if the shipped asset is imported in a separate checkout. The comparison uses unscaled central crops. The full frames stay with their respective logs.

```sh
tools/creatures/portrait.sh "$id" "$out" old6 six
tools/creatures/portrait.sh "$id" "$out" new6 six
tools/run.sh python python3 tools/creatures/proof.py "$id" "$out" --six
```

## Small creature comparison

Use `lamp` for matched on and off plates at 1, 2.5 and 6 m from the first location. The eye is lowered for the 1 m shot so the lens can get close to the shell. Use `case` for studio views with the 1 m and 6 m overheads, cling and leap. The `CREATURE_LOOK` environment variable supplies the exact name from the creature's catalogue. Each log records material names, mask use and the selected look. Omit the variable to show the plain GLB.

```sh
tools/creatures/portrait.sh skitter "$out" plain_lamp lamp
tools/creatures/portrait.sh skitter "$out" plain case
CREATURE_LOOK=packing tools/creatures/portrait.sh skitter "$out" packing case
```

Use `lamp` with the same locations JSON to photograph the first site at 1, 2.5
and 6 m, from four angles with the lamp on and off. Use `case` for the standard
studio frames plus overhead views, cling and leap. `CREATURE_LOOK` accepts
the name in the creature's looks file.

```sh
tools/creatures/portrait.sh skitter "$out" new case
for look in packing half; do
    CREATURE_LOOK=$look tools/creatures/portrait.sh skitter "$out" "$look" case
done
tools/run.sh python timeout 600 python3 tools/creatures/case_sheet.py "$out" early_shells new packing half
```

On sloping terrain an optional seventh site value, `true`, places the actor on
the first world surface found from 1.8 m above to 3 m below the stated point.
The actual coordinates are printed in the capture log. The actor in this setup
uses the chosen clip pose. Use the live motion strips to judge foot placement.

After capturing the canteen with `lamp` into `new_lamp`, `packing_lamp` and
`half_lamp`, run `tools/run.sh python timeout 600 python3 tools/creatures/case_sheet.py "$out" working`
for a three-column contact sheet at 1 and 6 m.

### LATER · Mixed skitter wave

The `silhouette` mode takes only the 6 m views, including plan. Pass the names
of the desired columns to `case_sheet.py` after its `silhouette` argument.
For comparison at identical points on the canteen floor, set `old_game` to the
absolute path of a second, imported game folder with the original assets and
scripts. Set `later` to the output directory for late-game pictures.

```sh
GAME="$old_game" tools/creatures/portrait.sh skitter "$later" old_wave wave
tools/creatures/portrait.sh skitter "$later" new_wave wave
```

Check `wave.jpg` in each folder for occlusion before accepting times. The lamp
is on. Ten complete enemies run in place in three staggered rows. The new
build uses two of each shell. On the original build the ten animals are plain.
Animation, bone followers and skinning run every frame. The test holds the
level still and disables the actors' AI to keep the shot repeatable. The WAVE
line reports GPU time over 240 frames after 60 warmups, and the renderer's
texture and total video memory counters. Window presentation and active
combat logic are outside this measurement.
