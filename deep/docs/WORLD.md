# Building levels

A level is one Python file, `deep/game/levels/<id>/layout.py`. It carves rock, places station rooms, props, lights,
water, effects and gameplay nodes. The build turns it into a scene. **Do not edit the generated files** (`rock.scn`,
`geo.scn`, `nav.res`, `<id>.tscn`); level logic goes in `deep/game/levels/<id>/<id>.gd` (extends `Level`), which the
build attaches when it exists.

```
cd deep/tools/world
./build.sh setup              once per checkout: Python environment
./build.sh level <id>         everything, about a minute       ./build.sh level <id> dress   keep the rock, seconds
./build.sh views <id> [pat]   render the views in the layout   ./build.sh check <id>         reachability, floating props, leaks
./build.sh bench <id> [23]    frame times at 1440p per tier    ./go.sh <id> dress [pat] [columns]   build, render, contact sheet
./build.sh kit | materials | textures    after changing kit.py, library.gd or adding pictures
```

Pictures land in `.tools/build/<id>/views/`; `go.sh` also writes `.tools/sheet.jpg`. The map of every floor goes to
`deep/docs/levels/<id>_<floor>.png`. Start from `deep/game/levels/example/layout.py`, which shows each idea once.

## Coordinates

Metres, +Y up, north is -Z. Yaw is Godot's: 0 faces -Z (north), 90 west, 180 south, -90 east. Rooms sit on a 4 m grid:
their corners are multiples of 4 and walls are 4 m wide and 4 m tall, so doors are centred at 2 mod 4.

## Rock

Everything starts solid. Each call carves (or fills, with the calls marked so) in order, and shapes closer than `blend`
melt into each other. Noise then adds beds, blocks and cracks, except on flat floors and near station boxes.

| Call | Makes |
| --- | --- |
| `chamber(pos, (rx, ry, rz), floor=y)` | ellipsoid cave with flat ground at `floor` |
| `hall(pos, half_size, floor=y, yaw=, round=)` | box cave with soft corners |
| `tunnel([(x, y, z[, r]), ...], radius=1.8)` | passage; points are on its **floor**. `floor=None` for a round bore |
| `shaft(x, z, radius, y0, y1, top_radius=)` | vertical pit; 60 m is fine |
| `ledge(a, b, width=2, thick=1.2)` fills | shelf whose top runs from a to b |
| `pillar(x, z, y0, y1, radius=)`, `arch(a, b, rise, radius=)` fill | column, natural bridge |
| `terrain((x0, z0, x1, z1), height)` | open sky above a numpy function `height(x, z)` |
| `carve_box(lo, hi)`, `fill_box(lo, hi)` | exact boxes with no noise |

Any of them takes `blend` (1.0), `rough` (1.0; 0.4 calm, 1.4 wild), `wet`, `flesh`, `mineral` (each 0 to 1). `flesh` is how
far the rock has turned into something alive: 0.15 shows a few veins, 0.5 is unsettling, 1.0 is tissue that breathes. The
rock changes shape with it, not just colour. `mineral` puts glowing amber seams in patches.

Keep walkable slopes under 40 degrees, tunnels at least 1.6 in radius (2.2 where fights happen), and 1.5 m of rock between
spaces that must not join; the noise can eat 1 m. Look at the map: it shows what really joined.

## Station

`room(name, x0, z0, x1, z1, y=0, h=4, wall=, floor=, ceil=)` lines a box with kit pieces; `wall` and the others take a
name or `{name: weight}`. `h` is a multiple of 4. `door(x, z, axis, y=, kind=)` cuts an opening through the wall segment
centred there; `axis` is the way the wall runs. Rooms that share an edge both get the opening; towards rock it goes `depth`
metres in. Kinds: `door` 2.4 x 2.8, `open` 3.2 x 3.2, `window`, `broken` (torn hole), `gap` (no wall). `leaf="door_leaf"` or
`"blast_door"` adds a working `Door`, with its fields as keywords. `kind="hole"` or `"skylight"` leaves out a floor or
ceiling tile.

Pieces and props are functions in `kit.py` (see their sizes with `python kit.py`). `name@theme` repaints one:
green, mustard, teal, red, orange, raw, white. `piece(name, x, y, z, yaw, scale=, tilt=(x, z), collide=)` places one; origin is
at the feet, front faces -Z. When the kit artist's models land in `res://models/kit/`, a model of the same name replaces ours.
For one-off shapes (pipes, cables, stairs, walkways) build a `solids.Mesh` in level space and pass it to `mesh()`.

## Dressing

- `scatter(prop, density, lo=, hi=, up=(-1, 1), align=, scale=, mask=("wet", 0.4), cluster=, collide=)` spreads a prop over
  rock by the slope and masks of the surface. It keeps clear of marks, doors and rooms.
- `decal(kind, x, y, z, (w, h), facing=, roll=)`: any picture in `textures/decals`. `facing` is the way it is thrown.
- `effect(kind, x, y, z, size=, amount=)`: rain, rain_column, drip, spores, steam, sparks, embers, fog, shaft, haze, waterfall.
- `water(x0, z0, x1, z1, y, kind)`: water, sea, brine, acid, tidal. It makes the wading or hazard volume too.

## Light

`light(kind, x, y, z, yaw, pitch, group=, energy=, reach=, color=, shadow="on"|"off", style=, priority=)`. Kinds: caged, tube, emergency,
flood, desk, mast, amber, bio, blood, shaft, spot, screen, fill. Styles: steady, flicker, dying, alarm, breathe. A `group` is a circuit:
dark until `WorldFx.current.set_power(group, true, cascade_seconds, from)`.

The tier limits how many lamps cast shadows at once (High: 9); the nearest win, `priority` helps one win from afar. Aim for pools of
light with dark between: one warm lamp, one cold accent, and a dim `fill` in big caves so shapes read. Every hub needs a
landmark that is lit. If a route or an enemy cannot be read in a `views` picture, light the wall *behind* it.

`L.settings["environment"]` names the look (storm, station, station_lit, flooded, cave, workings, cistern, fever, engine in
`world/environments/looks.gd`); `look(preset, lo, hi)` eases to another inside a box. `L.settings["fx"]` sets `WorldFx`: `interval` and
`strength` of the pulse, `breath_period`, `tide_period`, `tide_height`, `dust`. `L.settings["rock"]` picks a rock material.

Shaders read `pulse`, `breath`, `tide` and `gloom` as global parameters; scripts read `WorldFx.pulse` and so on, or connect
`WorldFx.current.beat`. Tide moves every node in group `tidal`: put floating platforms there.

Tiers: `Quality.set_tier(0..3, get_tree())`. Target on High at 1440p is 11 ms on the RTX 3090.

## Play

`start`, `zone(name, lo, hi, title, ...)`, `encounter(name, lo, hi, waves, spawns, residents, ...)`, `checkpoint`, `secret`, `pickup`, `log`
make the classes in `core/level` and mark the map. Anything else: `node("ClassName", pos, yaw, name=, field=value...)`; `"@Name"`
in a field refers to another node by name, `children=[dict(type=..., pos=...)]` nests, `mesh="kit_piece"` gives it a model. Node
names are save keys, so keep them stable. `mark(label, x, y, z)` adds a point the check must be able to walk to.

The navigation mesh is baked from collision, ignoring doors. `link(a, b, both=False)` adds a drop or jump; drops between 0.7
and 5.5 m along open edges are found by themselves.

`settings["level"]` sets exported fields of the `Level` itself (theme, first_objective, intro_cutscene...).

## Before you call it done

1. `build.sh check` has no problems, and the map shows no joins you did not mean.
2. A view at eye height (1.65 m) in every room and in both directions of every route. Look for: black holes, blown
   lights, repeated textures, props that float or sink, empty walls, scale, light coming through walls.
3. `build.sh bench` on High: mean under 9 ms, worst under 11.

## Known limits

- Water is a rectangle: it shows in any cave that crosses its height inside it.
- There is no separate navigation mesh for walls. Skitters climb by their own rays (core).
- Rebuild the rock after any change to carving, scatter rules, rooms or doors; `dress` ignores those.
