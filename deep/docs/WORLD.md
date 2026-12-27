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
./build.sh kit | adopt | materials | textures    after changing kit.py, new models, library.gd or adding pictures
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
| `core(x, z, y0, y1, radius=)` late fill | makes a broken pillar whole, or closes a cleft: laid after all cuts |
| `terrain((x0, z0, x1, z1), height)` | open sky above a numpy function `height(x, z)` |
| `carve_box(lo, hi)`, `fill_box(lo, hi)` | exact boxes with no noise |

Any of them takes `blend` (1.0), `rough` (1.0; 0.4 calm, 1.4 wild), `wet`, `flesh`, `mineral` (each 0 to 1). `flesh` is how
far the rock has turned into something alive: 0.15 shows a few veins, 0.5 is unsettling, 1.0 is tissue that breathes. The
rock changes shape with it, not just colour. `mineral` puts amber veins in patches of the walls; add `scatter("amber_lump", 0.25, mask=("mineral", 0.75), align=0.9)`
and an `amber` light at the brightest.

Keep walkable slopes under 40 degrees, tunnels at least 1.6 in radius (2.2 where fights happen), and 1.5 m of rock between
spaces that must not join; the noise can eat 1 m. Look at the map: it shows what really joined.

## Station

`room(name, x0, z0, x1, z1, y=0, h=4, wall=, floor=, ceil=)` lines a box with kit pieces; `wall` and the others take a
name or `{name: weight}`. `h` is a multiple of 4. `door(x, z, axis, y=, kind=)` cuts an opening through the wall segment
centred there; `axis` is the way the wall runs. Rooms that share an edge both get the opening; towards rock it goes `depth`
metres in. `kind="hole"` or `"skylight"` leaves out a floor or ceiling tile.

| kind | clear | `leaf=` adds a working `Door`, its fields as keywords |
| --- | --- | --- |
| `door` | 2.0 x 2.6 m | `"door_bulkhead"`: two sliding leaves, lamps show locked or open, dark without power |
| `big` | 3.6 x 3.2 | `"door_blast"`: two swinging leaves, toward -Z of `yaw=` |
| `open` | corridor throat, 3 x 3 | |
| `window` 2.6 x 1.5, `broken` 1.6 x 2.2, `crawl` 1.2 x 1.2 at the floor, `gap` no wall | | |

**The artist's kit is in use.** `build/adopt_kit.gd` bakes `res://models/kit/*.glb` (docs/KIT.md) under our piece names, moved to our
origins; its `TABLE` is the map between the two, and one line there adds a model. Kinds of piece: walls `wall_panel`, `wall_pipe`,
`wall_concrete`, `wall_tile` (its doors are tiled too); floors `floor_plate`, `floor_concrete`, `floor_grate`, `floor_white`; ceilings `ceil_panel`,
`ceil_light`, `ceil_pipe`, `ceil_beam`. Any model not in the `TABLE` comes in under its own file name, so every prop in `docs/KIT.md` works with
`piece()`. `wall_cable`, `floor_lino`, `ceil_broken` and a few props are still from `kit.py`. After new models arrive: `build.sh adopt`.

**Scans.** `build.sh scans <folder>` (after `scans.py fetch`) lays scanned CC0 pieces over the kit's of the same name: rocks, jetty, boots, chair, desk, shelves, crates
(`scan_models.py`), and our own pieces: walls, tables, counters, cooker (`fittings.py`), doorways and hatches (`openings.py`), ceilings, corners and steel or concrete floors (`overhead.py`), corridors (`passages.py`), tiles and lino (`tiling.py`),
crates, drums, gas bottles, sandbags, pipes (`stores.py`), mugs, bottles, toolbox (`smalls.py`), rubble (`broken.py`) and tarpaulins (`settle.py`, a cloth simulation in Blender). Many have variants (`_b`, `_c`): `MIX` in `cavekit.py` deals them out so that no two alike stand side by side, and a variant stops the player exactly as the piece it stands in for. Shapes and
`kit.json` stay as they are, so levels need no new build, but run it again after `build.sh kit` or `adopt`, which put the old pieces back. A name with a level in it
(`l1_station/crags_west`) is that level's own dressing, from its `scans.py`, placed with `L.crag()`. Run those again when the ground changes. How to use all this: [LOOK.md](LOOK.md).
Walls come three ways, `wall_panel`, `wall_panel_b`, `wall_panel_c`; rooms take them in turn, so a layout only names the first. `contact.gd` gives what stands on floors a
soft shade round its foot (a surface named "contact"): `gloom` is light from nowhere and no lamp's shadow takes it away.
Wear, stains and rust runs lie over painted and poured surfaces in world space (`age.gdshaderinc`), so two of the same piece never look alike. The tide's line and the wet
near the sea come from `shore.gdshaderinc`; `WorldFx` finds the sea by itself. List and licences: [ASSETS.md](ASSETS.md).

- **Walls are 0.4 m deep** at the ribs, measured inward from the grid line. A prop against a wall has its *back* 0.4 m from the line.
- Ceilings leave 3.45 m clear; hang lamps at 3.4 or lower. Above 4 m, walls continue in `wall_upper`.
- Walls have a plain poured back, for rock that stops short of a door frame and for rooms that stand free. Ceilings and floors have none:
  a room one can look down on wants a roof of its own (`office_shell` in the Workings). `run.sh test backs` looks through the kit for holes.
- **No two surfaces in one plane.** Two unlike faces less than half a millimetre apart flicker as one walks: a lining flush with a filling, a deck flush with its
  beams. Leave 2 mm or more. `build.sh kit`, `scans` and `level` end with `apart`, which sets the lesser of two such faces back by 1 mm, and
  `DOUBLED=<level> run.sh test doubled` lists what a player can still see of them; what scripts build (`Mold`, `Build`) has to keep the rule itself.
  It counts what lies within 0.4 mm. A picture shows less: 0.05 mm apart nothing flickers, from 1 to 100 m and at any slant. `STAGE=k2` takes another visit,
  `EVERY=1` also what is hidden, `FOR_TWO=1` two players. It does not look at rock, scatter, whoever fights, or things while they move.
- **Posters and signs lie wholly in front of their wall**, on one even face of it. Walls are not flat: panels, posts and bolts stand up to 0.1 m proud of the
  face, and a poster has no thickness to spare. A poster's lowest point goes 3 mm in front of the proudest place under it; if that is a seam, a pipe or a post,
  move it along to an even one. Over a kit door, `names.over` takes `back=0.33, deep=0.09`, in front of the frame. `POSTERS=<level> run.sh test posters` finds what
  is behind something, stands off its wall or lies over an edge; `Hung.places` finds the nearest free places.
- **A desk lamp is one thing.** `L.light("desk", ...)` brings its own; a `lamp_desk` piece within 0.3 m of it is taken for the same one, and only the light stays, in the piece's place.
- **`ceil_light` brings its own lamp.** `room(..., circuit="power", lit=0.6, lamp=dict(style="flicker"))` ties them to a circuit, says how many work
  and passes `LightFixture` fields.
- `floor=` may be a function `(i, k) -> (piece, yaw)` of the cell, for paths and borders. Floor tiles are never turned at random.
- A `crawl` that opens into a cave needs `through=(x, y, z)`: where you can stand up again. Crawls are open to the player only, so **never put an
  enemy's spawn behind one**; the check reports it.
- `corridor((x, z), (x, z), ..., y=, theme=, pipes=, circuit=, lit=)` lays narrow corridor through cell centres (2 mod 4); turns, tees and crossings
  choose themselves. Call it again to branch. Where it meets a room, `door(..., kind="open")` or a door kind. `flight(x, z, yaw, y=, ramp=)` climbs a storey in two cells.
- `stairs(a, b, width)`, `deck(x0, z0, x1, z1, y, legs=)`, `rail(p, q, ...)`, `pipe(points, r)`, `cable(a, b, sag)` are built to measure, with collision.

Props are functions in `kit.py` (sizes: `python kit.py`). `name@theme` repaints a piece: green, mustard, teal, red, orange, raw, white.
`piece(name, x, y, z, yaw, scale=, tilt=(x, z), collide=)` places one; origin at the feet, front faces -Z.
For other one-off shapes build a `solids.Mesh` in level space and pass it to `mesh()`; keep it in your level's folder.

## Dressing

- `scatter(prop, density, lo=, hi=, up=(-1, 1), align=, scale=, mask=("wet", 0.4), cluster=, collide=)` spreads a prop over
  rock by the slope and masks of the surface. It keeps clear of marks, doors and rooms.
- **`litter(lo, hi, amount=1, plants=1, rocks=1)`** is the usual cover of a cave floor in one call: rubble, stones and stalagmites banked against the walls, pebbles, growth where it is
  damp. For your own, `scatter(..., edge=1)` gathers at the foot of walls and big rocks. Everything on the ground thins out on worn paths.
- **`path(p, q, r..., width=1.4)`**: where feet go. The floor is worn smooth and pale there and stays clear. Every tunnel brings its own; draw the lines that join them
  across a chamber. Apart from paths, floors now change by themselves between broken stone, bedrock and silt, with coarser stone at the walls.
- **Sets.** `set(sets.tea_break, x, y, z, yaw)` puts down a group that says who was here (`import sets`). In `sets.py`: tea_break, half_done, stores, plant_wall, watch, resting,
  track_end for the station; survey_camp, fallen, garden for caves. Add `ground=True` on rock: each piece finds the floor by itself. Like a kit piece, a set has its back against +Z and
  faces -Z at yaw 0. Your own is a function of a `Spot`: `s.piece(name, x, z, yaw, y=, loose=)`, `s.on(table, x, z, yaw, "mug", ("papers", dx, dz, yaw))`,
  `s.heap(x, z, big, mid, small, radius)`, `s.light`, `s.decal`, `s.cable`, `s.effect`, `s.chance(0.3)`, `s.pick(...)`. Put good ones in `sets.py` for everybody.
- `decal(kind, x, y, z, (w, h), facing=, roll=)`: any picture in `textures/decals`. `facing` is the way it is thrown.
- **Names** (`import names`): `names.over(L, "CANTEEN", x, z, "n")` hangs an enamel plate over a door for somebody walking north, `names.hung` a board across a
  corridor, `names.post` one on two legs. The words are the Zones' titles in capitals, the same as on the map. Name both sides; name places and do not lead. None in living parts.
  A new plate: `build.sh textures`, `build.sh materials`, then the level again.
- `effect(kind, x, y, z, size=, amount=)`: rain, rain_column, drip, spores, steam, sparks, embers, fog, shaft, haze, waterfall.
- `node("Spinner", pos, yaw, mesh="fan_blades", axis=(0, 0, 1), speed=3, circuit="main")` turns a part; `node("WorldEffect", ..., kind="beam")` is a lamp's
  long cone in the air.
- `water(x0, z0, x1, z1, y, kind)`: water, sea, brine, acid, tidal. It makes the wading or hazard volume too.

## Light

`light(kind, x, y, z, yaw, pitch, group=, energy=, reach=, color=, shadow="on"|"off", style=, priority=)`. Kinds: caged, tube, strip, corridor, emergency,
flood, desk, mast, amber, bio, blood, shaft, spot, screen, fill. Styles: steady, flicker, dying, alarm, breathe. A `group` is a circuit:
dark until `WorldFx.current.set_power(group, true, cascade_seconds, from)`.

The tier limits how many lamps cast shadows at once (High: 9); the nearest win, `priority` helps one win from afar. Aim for pools of
light with dark between: one warm lamp, one cold accent, and a dim `fill` in big caves so shapes read. Every hub needs a
landmark that is lit. If a route or an enemy cannot be read in a `views` picture, light the wall *behind* it.

`L.settings["environment"]` names the look (storm, station, station_lit, flooded, cave, workings, cistern, fever, engine in
`world/environments/looks.gd`); `look(preset, lo, hi)` eases to another inside a box. `L.settings["fx"]` sets `WorldFx`: `interval` and
`strength` of the pulse, `thump_sound` (one of `thump_*`), `breath_period`, `tide_period`, `tide_height`, `dust`. `L.settings["rock"]` picks a rock material. `L.settings["no_shadow"]`: names of kit pieces and
of own meshes that throw no shadows, for what lies flat or hangs on a wall: every lamp with shadows draws all of them again, up to six times.

Living surfaces of the kit (`mat_flesh_healthy`, `mat_flesh_infected`, `mat_membrane`, `mat_cartilage`, `mat_thread_glow`) have their own shaders and use the pieces' UVs; swap
healthy for infected freely. `build.sh pieces out.png name name/180 ...` draws kit pieces side by side (a number turns one).

Shaders read `pulse`, `breath`, `tide` and `gloom` as global parameters; scripts read `WorldFx.pulse` and so on, or connect
`WorldFx.current.beat`. Tide moves every node in group `tidal`: put floating platforms there.

`views <id> "pattern power=1"` renders with every circuit on.

Tiers: `Quality.set_tier(0..3, get_tree())`. Target on High at 1440p is 11 ms on the RTX 3090.

## Play

`start`, `zone(name, lo, hi, title, ...)`, `encounter(name, lo, hi, waves, spawns, residents, ...)`, `checkpoint`, `secret`, `pickup`, `log`
make the classes in `core/level` and mark the map. Anything else: `node("ClassName", pos, yaw, name=, field=value...)`; `"@Name"`
in a field refers to another node by name, `children=[dict(type=..., pos=...)]` nests, `mesh="kit_piece"` gives it a model. Node
names are save keys, so keep them stable. `mark(label, x, y, z)` adds a point the check must be able to walk to.

**The map.** After building a level, `deep/tools/map/map.sh <id>` draws the map the player opens from it, into `levels/<id>/plan.res`, in under a
minute. It takes the floor from the navigation mesh and names from the Zones; rooms that are no Zone get theirs in `deep/tools/map/rooms.py`.
The `map` test fails when zones and map no longer agree.

The navigation mesh is baked from collision, ignoring doors. `link(a, b, both=False)` adds a drop or jump; drops between 0.7
and 5.5 m along open edges are found by themselves (not across a handrail or anything else over 0.4 m; levels built before `02ede411` can still have links through rails, where a chaser stands and pushes: rebuild). `kind="crawl"` makes a link only the player may use (vents, ladders to secrets).
**Enemies cannot climb ladders.** A drop into a place they could not walk out of would strand them, so the builder keeps enemies off such drops (navigation layer value 4). It prints how
many. For your own links say `enemies=False`; `check` reports the ones you missed. A scripted walk that needs these drops asks for `navigation_layers = 5`.

**Quiet puzzles** (`docs/PUZZLES.md`): `puzzle(id, x, y, z, yaw, after=(), lamp=True)`. (x, y, z) is the middle of its door on the floor, `yaw` a quarter turn whose
-Z leads in. It keeps the box free of rock, scatter and other pieces, keeps every enemy's path out of it, marks the map, makes a calm zone `Quiet_<id>` and
hangs the yellow lamp outside. The node `Puzzle_<id>` loads `res://puzzles/<id>/<id>.tscn` when the level starts, so a new version needs no rebuild; until that exists you
get an empty lamplit room with one switch. Either way flag `puzzle_<id>` ends it: hang doors and objectives on that. You bring the way to the door; behind a station wall
put the puzzle 0.8 m beyond the wall line and `door(..., depth=1.0)` in the wall. The build stops if a fight has an entrance or resident within 14 m. If that fight is always over by
then, say `after=["ItsName"]` and lock the door with the fight's `flag_on_complete`.
For the puzzle developer: walls, front wall, floor and ceiling fit in 0.4 m outside the clear size; the door in the front wall is 2 x 2.6 m; an optional `solve()` on the root lets the
scripted walks pass. `test/walk_stage.gd` of level 1 has a `puzzle` step to copy.

**Ladders** need open floor behind the climber's head: `Ladder` faces the edge you climb out over (its -Z), its node 0.6 m from that edge and `size.y` 0.5 m
taller than the climb. Leave 0.35 m of the shaft clear behind the climber, and 1.2 m of floor beyond the edge. With no floor at the top one can only come down again.
`LADDERS=<level> run.sh headless --fixed-fps 60 --script res://tests/run_all.gd -- ladders` climbs every one, both ways, from wherever one can stand.

`settings["level"]` sets exported fields of the `Level` itself (theme, first_objective, intro_cutscene...).

## Before you call it done

1. `build.sh check` has no problems, and the map shows no joins you did not mean. "Rests on nothing" can be a false alarm for things on shelves,
   which have no collision, and things that float on purpose.
   Nothing a player can see hangs in the air: `build.sh float` and `build.sh mend`, see [FLOATING.md](FLOATING.md).
   Nothing is seen from behind, where it has no surface: the test `backs` says so for the kit. For a room of your own there is a tool, not a test: `run.sh headless --script res://world/build/behind.gd -- <id> box=x0,y0,z0,x1,y1,z1`, see the head of that file.
2. **A bot walks it from start to exit with keys and mouse.** Copy `levels/l1_station/test/`: it opens doors by hand, climbs, leaps, throws switches
   and fights, and says where it stuck. Start with `calm=1` (cannot be hurt), then without. Several builders share this machine: to stop a run of yours, match its full
   path (`pkill -f l2_workings/test/walk.gd`), never just `walk.gd`. It finds what the check cannot: missing collision, unwinnable
   fights, steps too high.
3. A view at eye height (1.65 m) in every room and in both directions of every route. Look for: black holes, blown
   lights, repeated textures, props that float or sink, empty walls, scale, light coming through walls.
4. `build.sh bench` on High: mean under 9 ms, worst under 11. `bench <id> 2p` shows what each effect costs. **Do not trust frame rates from
   `film` or `shot`**: the hidden display presents so slowly that the card idles at a quarter of its clock.

## Known limits

- Water is a rectangle: it shows in any cave that crosses its height inside it.
- There is no separate navigation mesh for walls. Skitters climb by their own rays (core).
- Rebuild the rock after any change to carving, scatter rules, rooms or doors; `dress` ignores those.
- A window on to a carved space: put `L.window(lo, hi)` round it, or the rock's occluder hides the view from close up. Rock too.
