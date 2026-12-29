# The scanned look: rock, weather, wear

Station Nine's shore shows it: `docs/levels/l1_station.md`, view `jetty`. It is for stone, metal, wood, water and weather. **Flesh, shell and the
Garden's painted walls stay as they are**, and nothing may give away early what the place is. All of it is CC0 ([ASSETS.md](ASSETS.md)); use nothing else.

## What you get by taking this branch in

| | where | you do |
|---|---|---|
| Rock at three sizes (cliff, cracked face, grain), floors of bedrock, stones, silt, worn paths | `rock.gdshader`, `stone.gdshaderinc` | nothing, if the level uses the shared `rock`; else see below |
| Chips, stains, rust runs, scratches on all painted and poured surfaces, in world space | `station.gdshader`, `kit.gdshader`, map `scan_wear` | run your level's `materials.gd` again if it has one |
| Scanned stones, rubble, jetty, chair, desk, boots | the kit pieces of the same name | nothing: outlines and collision are as before |
| Tide line, weed, wet sand, sorted shingle, torn foam | `shore.gdshaderinc`, `water.gdshader` | `L.water(..., kind="sea")`: `WorldFx` finds it |
| Rain on boards and boulders, puddles that hold the sky | `scan.gdshader` (`rain`) | nothing: on where the environment has a sky; `L.settings["fx"]["open_sky"]` = 0 to 1 overrides |
| Night sky, moon, beam | `storm_sky.gdshader`, `shaft.gdshader`, look `storm` | `L.settings["environment"] = "storm"`, `L.settings["moon"]` |

## Your level's own rock colours

    var m := WorldMaterials.rock({wall_tint = "ac8074", band_tint = "c28a64", brightness = 1.05})     # all the maps, your colours
    var m := WorldMaterials.rock({...}, "res://levels/<id>/my_rock.gdshader")                          # a shader of your own
    var m := WorldMaterials.scan("scan_namaqualand_cliff_02", {tint = "c9a08c", colour = 0.6})         # save as scan_<something>.tres

Never call `_shader("rock.gdshader", ...)` with a list of maps: a map you leave out is white, and white patches lie on the floor. The new rock is
paler than the old, so `brightness` comes down (Workings 1.9 to 1.05, Cisterns 2.7 to 1.7). A shader that is a copy of the old rock
(`cistern_rock`, `engine_rock`, Topside's `ground`) gets the new stone so: include `stone.gdshaderinc` after `biplanar.gdshaderinc`, drop its own
`wall_*` and `band_tint` uniforms, and put `albedo = stone_face(pl, n, macro, mid, away, relief, wn, rh);` where it read the wall's maps.

## Scanned cliffs over your rock

The game's rock is soft and rounded. A scanned face laid over it gives ledges, cracks and broken edges that no shader can. Write `levels/<id>/scans.py`:

    import crags

    def pieces(S):
        L = crags.level("<id>")
        face = lambda asset, tris: S.one(S.scan(asset, "scan_" + asset)).thin(tris)
        return {"crags_hall": lambda: [crags.cling(L, face("namaqualand_cliff_02", 24000), at=(-70, 6.5, 37), yaw=-98, size=(26, 13), reach=20, foot=0.0)]}

`at` is a point in the open before the middle of the patch, `yaw` the way the wall looks (as for kit pieces), `foot` the floor's height: up to 2.3 m
above it nothing stands out more than a hand. It leaves tunnel mouths open and sinks its edges into the rock. For your own colours give the
second argument of `S.scan` as a path: `"../../levels/<id>/materials/scan_red"`. Then, in `layout.py`:

    L.crag("crags_hall")                  # solid, drawn at any distance
    L.crag("shingle", solid=False, far=60)

and build:

    SCANS=<folder> tools/world/.tools/venv/bin/python tools/world/scans.py fetch      # once; not in the repository
    tools/world/build.sh scans <folder> <id>               # or <id>/crags_hall for one
    tools/world/build.sh level <id> dress

| for | use |
|---|---|
| Sea cliffs, quarry faces, 20 to 40 m | `coastal_cliff_02` 25 to 45 thousand triangles; open ground: `S.drape(ground, ...)`, see `l1_station/scans.py` |
| Big cave walls, 10 to 30 m | `namaqualand_cliff_02` (blocky), `namaqualand_cliff_01` (layered), 15 to 25 thousand; `cling` |
| Narrow tunnels, rounded pillars, roofs | the rock shader alone. Patches under 10 m look stuck on |
| Fallen rock at a cliff's foot | `S.lie(ground, "namaqualand_boulder_04", "scan_boulder_e", 500, spots, seed)`; pieces `boulder`, `rock_a`, `rock_b`, `rock_c`, `rubble_rock` (`rubble` is broken concrete with its bars) |
| Stones along a tide line or a wall | `S.lie(ground, "namaqualand_boulder_06", "scan_boulder_d", 90, spots, seed)`, `solid=False` |
| Ledges people stand on | as before: `L.ledge`, `L.hall`. A scan is never a floor |
| Wet stains, soot, puddles, dirt at a wall's foot, worn floor | `L.decal(kind, ...)`: `stain`, `scorch`, `puddle`, `edge_dirt`, `worn` |

Names beginning with `crags` get a collision shape from a coarser level of detail; anything else needs `solid=False`.

## Routes, navigation, nothing in the air

- `L.crag` rock is not in the navigation: it is baked from the level's own rock as before. So it must not stand in a way. Give `foot`, look at
  the "stands out" line `cling` prints, and run the level's walk test and `check_level.gd`.
- What hung on the wall may now be inside it, and a stone laid on ground that was carved away since hangs in the air. After each round:
  `build.sh float <id>` must say 0 ([FLOATING.md](FLOATING.md)); `build.sh mend <id>` and `level <id> dress`, twice, cure most.
- Do not move pickups, doors, lamps or fights to suit a rock. Move the rock.
- After merging staging, never merge built files (`geo.scn`, `rock.scn`, `nav.res`, `.tscn`): take either side and build again.

## What it may cost

The worst view stays **under 15 ms at 4K on High** and Ultra gets no slower than it was. Measure before and after in turns, with nothing else on the card:

    SIZE=3840x2160 tools/run.sh render --script res://world/build/bench.gd -- <id> tools/world/.tools/build/<id> 23

- Lamps are sorted by depth in 32 steps of the camera's reach, so a long reach makes every point ask more lamps. Give a closed level with many lamps its own (`player.view.camera.far` in `_start()`, well past the furthest sight); the bench measures with the player's. Cutscenes, telescopes and table games have cameras of their own, and the bench does not measure those, unless a view gives their reach (`far`).
- Triangles are cheap, layers of texture on a full screen are dear. One large patch costs less than ten small ones; each is one draw with levels of detail.
- Up to about 200 thousand scanned triangles in sight, in ten pieces. Give small stones `far` (40 to 60 m).
- Shadows cost most: small stones and thin things that nobody sees cast one need none. Keep lamps' `reach` as short as the light is.
- Download: a level's own patches take 1 to 8 MB. The maps are shared: reuse the three cliffs before asking for a fourth.

## Mistakes already made

- A level's saved `.tres` keeps the old maps until its `materials.gd` runs. The Kettle's boards were striped and the Workings' floor white from that.
- The wear map must stay uncompressed (`import_settings.py`): compressed, every chip has stepped edges.
- Wear laid along a piece's own UVs repeats on every bay, and one laid in the world shows seams at corners: `adrift` and world space, as the shaders do now.
- Rain shine inside a cave turned planks blue. Hence `open_sky`.
- Foam as an even white band reads as paint. It is a torn veil, and nothing under water shines.
- Scans have the photograph's daylight in them: `colour` 0.3 to 0.6 and your tint, or they stand out from the rock beside them.
- Pictures and benchmarks must run at full resolution, whatever Automatic would choose: `views.gd` and `bench.gd` see to it.
