# Topside (`topside`)

**Feeling.** Relief. Sunrise, wind, gulls, the biggest sky in the game, straight after its deepest dark. You are standing on her back and you know it, so every hill now reads as a shoulder.
The brief's clues here: survey posts that "moved", the settlers' carving of an island with an eye, and she turns a little towards the sun.

![Map](topside_map.jpg) `game/levels/topside/draw_map.py` draws it again from the built land.

## How it plays

1. **The beach.** `cs_topside`: you wake by a tide pool, sneezed. Smoke to the north; the *Nellie* sits on the sand on the way. `dt_camp`.
2. **The camp.** Olwen, Kit, Lamb, Dobbs and Anselm. Breakfast. **Anselm's rope** lies by the fire: it is the one thing you must take. From here two jobs, in either order:
3. **The lighthouse** (east, then north): puzzle `lens` on the gallery. Solve it and the objective says to look outside; the island waits until you do (a minute at most). Then four stones light along the coast; a pause; then the shadows start to move. She turns 30 degrees to face the sun, in 15 seconds.
4. **The drill** (south, then west): the hard fight, then draw the drill out of her. It goes quiet for the first time in the level.
5. With both done **the blowhole opens** (flag `topside_open`). The one way up to it crosses **the saddle**, where a fallen mast has somebody small under it: fight, lift the mast, `cs_biscuit`. Biscuit follows from here.
6. **The blowhole.** She sighs mist as she breathes out. Take the rope while she breathes in (27 s for the whole breath, a bit less than half of it usable). Come early and the lid says what is the matter. Jump in without waiting and she sneezes you out.

Three fights and no more: the yard (four asleep in the sun; walk round them if you like), the saddle, the drill. Everything else is exploring: a loop of paths round the whole island, with the station, the first
houses, the stone ring (puzzle `ring`, optional), Kit's kite, and small things in every far corner.

**Never locked out:** both jobs can be done in any order, the rope can be fetched late (the blowhole says what is missing), every cliff path has a way back, and falling in the sea or down the hole costs nothing but dignity.

## For the puzzle developer: sun, lighthouse, marks

| What | Where (x, y, z) |
|---|---|
| Lighthouse axis | (60, –, -96). The gallery floor is y 41.6; the lamp y 43.5 |
| Door of `lens` | (60, 41.6, -91.5), yaw 0: you go in northwards |
| Door of `ring` | (11, 30, -123), yaw 90: you go in westwards, over the sill; the ring's middle is (3, -123). The turf banks round it can be walked over from every side |
| Sun as you wake | 20 degrees **south** of east, 11 degrees up |
| Sun after the lens | 10 degrees **north** of east, 17 degrees up |
| Mark 1, Cove | (79, 20): south-south-east of the lamp |
| Mark 2, Bluff | (82, -62): south-east |
| Mark 3, Cape | (-18, -125): west-north-west |
| Mark 4, South | (70, 64): almost due south |

The marks are standing stones with a brass disc; nodes `Mark1` to `Mark4` sit on the discs. All four were checked by ray over the built land to be in sight of the gallery. `TopsideLight.towards_sun()` gives the exact direction and
the light is in group `sun`. The level reacts to flag `puzzle_lens` alone: beams, chimes and the turn are its own. The level finds its own nodes by `find_child(name)`, which skips what a puzzle or a person
builds for itself: the lens room has a "Lens" and a "Mark2" too. Without `lens.tscn` a crank on the lantern does the job, and without `ring.tscn` the level's own stones stand there (group `own_ring`).

## What the place is made of

- `land.py` shapes the hills; the rock builder makes them; `ground.gdshader` paints turf, sand, bark-like hide and paths; `topside_meadow.gd` grows about eight kinds of plant round the camera, bending in the wind and away from feet. Only slices of plants that can show are put down, and flowers have simple heads beyond 17 m: grass is the dearest thing in the views over the hills.
- **The cliffs are scans** ([LOOK.md](../LOOK.md)). `scans.py` presses them onto the rock and drops blocks at the foot of the beach cliff; `layout.py` puts them into the level by name (`crags_*`); `materials.gd` writes their own pale gold materials to `materials/`. After changing them: `materials.gd`, `scan_models.py`, `adopt_scans.gd`, dress, mend, dress. The bare ground between them has the same stone from `stone.gdshaderinc`. `topside_light.gd` tints the shared boulders to match, and gives the painted walls less wear: out of doors the shared stains show as level rows.
- **What lies underfoot.** The shelf on the beach is paved with flat slabs cut from one scanned boulder (`scans.py`, `beds` and `paving`; a hand high, not solid, none in sand or pools), and loose stones lie in the yard along the walls (`grit`). `shaders/ground.gdshader` adds cracks within 16 m of the eye and gravel in the yard. It reads the rock scans in patches of two sizes, and gives the hill over the yard pale and dark beds, so that neither shows a repeat. After a rock build run `bake_ground.gd` again: the grass and the swell read the height it measures. The bank west of the saddle is eased to 45 degrees (`land.py`): it was laid with paths that nobody's feet could follow.
- **The houses are clad** in `cladding.py`, over the plain walls of `buildings.py`: weatherboards on the block and the cottage, ribbed sheet on the red shed (with its sliding double door), the workshop, the headframe sheds and the containers, with shutters, sills, eaves, gutters and down pipes. None of it is solid; only gutters and eaves stand out more than a hand from walls that are. Paint is worn at joints, corners and below sills only.
- **She breathes.** Ground, grass and everything that stands on it rise and fall together with a 27 s breath; the sea does the opposite, by 22 cm. The *Nellie*'s winch uses it: haul as the water comes up, three times.
- **Nothing hangs in the air** ([FLOATING.md](../FLOATING.md)). Put things down with `land.floor(L, x, z)`, the height of the rock as built, or `land.lie(L, x, z, d)`, its tilt; `L.land.at` is the plan of the hills and is up to half a metre off. `afloat.json` holds the few exceptions with their reasons. `rests.json` is the mender's and goes by the numbered names of things: after adding a pickup or a piece, mend again.
- **Nobody is left at the foot of the cliffs.** Somebody who has stood more than five seconds low down by the sea, where no way leads back to the beach, is taken by a wave and wakes on the beach (`_mind_the_sea`, `_cut_off`).
- `topside_light.gd` owns sky, sun, sea and air. It moves the camera's far plane to 5 km: the shared one stops at 600 m.
- **Biscuit** is `res://people/biscuit/biscuit.tscn`, for any level: put it down, `set_following(true)`. It looks at `biscuit_likes` markers, points at `biscuit_spot` markers (metadata `flag`: stop when set), steals the wrench, can be stroked,
  curls up in a fight and cannot die. It uses `res://models/people/biscuit.glb` when there is one and a small warden until then.
- `SurvivorMark` puts down `res://people/<name>.tscn` with stage `camp`. What they say about Biscuit waits until there is a Biscuit, then comes first. Mr Lamb has `chatter.measure.camp` (`msr_19` to `msr_23`) once Biscuit is free:
  after the rest, or at once if Biscuit is beside him; afterwards the island and Biscuit are in his register.

## Every word a player can read (reviewed 24 December 2026)

**Zones:** Topside. The Beach Camp. Station Nine. The Lighthouse. The First Houses. Kite Hill. Relief Bore 1. The Blowhole.

**Objectives:** Follow the smoke. / Take the rope by the fire. / Look outside. / Turn the lighthouse lens towards the sun. Stop the west hill drill. / Turn the lighthouse lens towards the sun. / Stop the drill on the west hill. / Follow the cries below the crater. /
Lift the mast. / Go down the blowhole as she breathes in.

**Notices** (off to the side; the objective stays): She moved. Haul again when the water rises (1 of 3; 2 of 3). / The Nellie is afloat.

**Prompts:** Talk to Olwen (Kit, Mr Lamb, Mr Dobbs, Anselm). / Haul on the winch line. / Wait for the water to rise. / Fly Kit's kite. / Peg the string down. / Turn the lens towards the sun. / Draw the drill out of her. / Clear the drill site first. /
Lift the mast. / Stop the west hill drill and turn the lighthouse lens. / Stop the drill on the west hill. / Turn the lighthouse lens towards the sun. / Fetch the rope by the campfire. / Follow the cries to the fallen mast. / Wait for her to breathe in. / Climb down the rope. / Stroke Biscuit.

**Things:** Rope. (The game writes "Take rope".) On the back of Kit's photograph: Our island. K.

**Signs and pages in the scenery:** SERVICE TUNNEL, over the door in the foot of the cliff behind the camp. STATION NINE and RELIEF BORE 1, on posts where the paths come in. The kit's gas warning sign, by the picnic table on the pitch road. An open sketchbook by the first shelter in the camp.

**Secrets:** The Sea's Own Room. / Nothing At All. / Bath With a View. / Somebody's Good Place. / How You Got Here. / The Best Seat.

**Found words**

- *Paper in a bottle.* HELLO. IF YOU FIND THIS I AM ON AN ISLAND. IT IS A GOOD ISLAND. YOU DO NOT NEED TO COME AND GET ME I AM ONLY SEEING HOW FAR THE BOTTLE GOES. / LOVE, KIT (9) / P.S. IT WENT FOUR FEET.
- *Surveyor's field book.* 12 March. Post 7 has moved two metres east. / 13 March. Checked the post. The post has not moved. Checked the hill. / 14 March. I have told Mr Lamb the post moved.
- *Day Shift 3, Night Shift 3.* Match abandoned at 70 minutes. The Night Shift say their goal was over there when they started. / The referee has measured it and the Night Shift are correct. / There will be no more football until somebody can explain the pitch.
- *Keeper's log, the lighthouse.* Head office say we can put the light out. No rocks left, they say. / There never were any rocks. / What the ships hit, in the old days, was always somewhere else by morning.
- *The carved stone.* The island from above. The bay, the long hill, the two horns to the north. / Where the crater is, a closed eye. Under it a row of people holding hands. / Nobody looks worried.
- *Pinned under a stone* (by the kite). Keep the string steep and steady. K.
- *Relief Bore 1: drill record.* 40 m. Good going. Hard, then soft, then hard. / 41 m. Struck water. Water is warm. / 41 m. Water is red. Iron, says Mr Lamb. / 41 m. The hill jumped. All stop. / Mr Lamb says resume. / Mr Lamb was sick behind the generator and
  then said resume.

## Checks

All with `run.sh` (add `--fixed-fps 60` to the headless ones); each script starts with how to call it.

- `test/playthrough.gd`: plays the level with keys and mouse; `calm=1` cannot be hurt, `side=1` goes to the optional places too. The lens is solved with mouse and keys. `honest=1` never moves the walker along or works anything for it. `tour=1` takes the fights away and goes to every pickup, secret and thing to press or read, and solves the ring by hand.
  `seed=N` for other fights. `at=x,y,z` puts the player down there and tries to walk away in twelve directions, with and without jumping: for a place where a walk stuck. The walker leaves a fight that has got nowhere for 20 s and comes back to it later.
- `test/lamp.gd`: in at the lamp room's door, the real puzzle solved, out again, and whether the island turned.
- `test/rules.gd`: objectives, saving, the sea, strays, who says what about Biscuit.
- `test/film.gd`: pictures of the staged moments.

Last measured on 25 December 2026, an average player on Standard: the Biscuit fight is won 8 times in 10 by somebody who arrives with 80 health, and usually by somebody with 30 to 50, because two injectors lie on the path up to it. Frame times on the PC at 1440p on High: 6.3 ms on average, 12.1 ms at the worst view.

## Lines I would like (for the script; the level plays without them)

| Id | When | Who | Words |
|---|---|---|---|
| `dt_turn` | the shadows start to move after the lens | Tully | "The sun is not moving. We are." |
| `dt_drill` | five seconds after the drill stops | Tully | "Listen. Larks." |
| `dt_wreck_1` to `_4` | the first time somebody stands within 15 m of the wreck or the winch, before the first pull, into silence | Marlow, Tully | "I owe that chart an apology." / "She took the jetty three metres with her." / "And the wave?" / "I believe she turned over in her sleep." |
| `dt_afloat` | the *Nellie* floats | Tully | "She floats. I withdraw several remarks." |
| `dt_sneezed` | you fall in the blowhole and are sneezed out | Tully | "Twice in one morning. She will think you are doing it on purpose." |
| `dt_posts` | the first survey post beside its old hole | Tully | "The post has not moved. I would like that noted." |

They would hang on flags the level already sets: `puzzle_lens`, `topside_turned` (the sunrise has been seen; a reload before that shows it), `topside_drill`, `topside_nellie`, `topside_sneezed`.
