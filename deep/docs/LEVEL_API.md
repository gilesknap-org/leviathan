# Building levels

Everything here lives in `deep/game/core/level/` and is a plain script you attach to a node (they all have a
`class_name`, so they also appear in "Create Node"). A complete small level to copy is
[`tests/example_level.tscn`](../game/tests/example_level.tscn); `run.sh test level` plays it.

## Start here

1. `res://levels/<id>/<id>.tscn`, root `Node3D` with a script that extends `Level` (or `level.gd` itself).
   Set `level_id` and `title`. Ids and order are in `Game.LEVELS`.
2. A `Marker3D` named `PlayerStart`. The player faces the marker's -Z. The level spawns player, HUD and menus itself.
3. A `WorldEnvironment`. Author it at full quality: quality settings only ever switch effects off.
4. Solid things on **layer 1** (`StaticBody3D`). Say what they are made of: metadata `surface`, or a group
   `surface_stone`, on the collider or any of its first three parents. Kinds: `metal` (default), `stone`, `wood`, `water`, `flesh`, `grate`,
   `dirt`, `glass`, `grass`, `sand`. This drives footsteps, impacts, decals and how far steps carry.
5. A `NavigationRegion3D` anywhere. Left empty, it is baked from the level's static colliders when the level loads. For a
   big level bake it once and save it: `deep/tools/run.sh bake res://levels/<id>/<id>.tscn` (see below).
6. Run it: `deep/tools/run.sh film scene=res://levels/<id>/<id>.tscn out=/tmp/shot at=2,5 place=0,0,4 face=90,0`.
7. When its models change, write its list of what to read ahead: `deep/tools/needs.sh <id>` (into `core/needs.json`, and `core/paints/` for the kinds of paint that scripts make; `run.sh test needs` fails
   when a model or scene is asked for that is not on it, `run.sh test shipped` when a file on it is gone). What scripts `load()` as the level starts is read behind the loading screen that way. What is not on the list still
   works, but holds that screen still. `run.sh render --disable-vsync --script res://tests/loading.gd -- levels=<id> parts=1` tells for how long, and at which nodes. What a level
   builds for longer than a tenth of a second it can spread out: `if Game.placing: await get_tree().process_frame` between the pieces.

Conventions: metres; steps up to 0.42 m are walked up; ledges from 0.45 to 2.15 m can be mantled; the player is 1.8 m tall, 1.12 m crouched,
0.68 m wide; jumps clear about 3.5 m walking, 5.5 m sprinting, 7 m with a dash. Doorways for wardens need 1.8 m, for others 1.0 m.
Moving scenery may be animated per frame (interpolation is off below a `Level`); anything the player can **stand on**
must move in `_physics_process` (use `ElevatorPlatform`, or set `physics_interpolation_mode = ON` on your own body).

## Volumes

`Zone`, `EncounterZone`, `Checkpoint`, `Secret`, `Ladder` and `WindVolume` are `TriggerVolume`s: an `Area3D` with a `size` box centred on the node,
or your own `CollisionShape3D` child instead. Signals `player_entered(player)`, `player_left(player)`; `has_player()`.
A bare `TriggerVolume` is the general-purpose trigger.

| Class | Exports | Signals and notes |
| --- | --- | --- |
| `Zone` | `title`, `announce`, `ambience`, `music` (silence/calm/tense), `direct`, `objective`, `set_flag`, `environment` | First entry shows the title, and lets the map show it; opens Story's 25 s quiet window and asks for the `direct` line. A new `direct` line of Tully's that is a clue needs a place in `core/clues.gd`, which keeps it for Journal, Hints; `test hints` fails on one that is neither there nor among its `REMARKS`. How a control works is said by `hud.teachers` in words from `ui/how_to.gd` only; the same test fails on others. Every entry sets ambience and resting music. `environment` cross-fades fog, ambient and exposure to another Environment. Tile zones so the player is always in one. |
| `Checkpoint` | `size`, `needs_flag`, `restore_health` | Saves once, never during a fight. After a death the player has at least what `Game.RETRY` says, on Nightmare only half health. A child `Marker3D` is where and which way the player returns. `reached` For what is won afterwards, far from the next one, call `level.keep_progress()`: it saves once the fighting is over and heals nobody. `keep_progress(checkpoint)` also moves the way back there. Set the next objective first. |
| `Secret` | `title` | Counted for the end summary. `discovered` |
| `WaterVolume` | `size` (hangs **below** the node; the node's Y is the surface) | Slows, splashes, conducts the arc lance, carries sound. Move the node in `_physics_process` for tides. |
| `WindVolume` | `force` (m/s²), `active`, `blow_time`, `still_time`, `masks_noise` | Pushes the player, and hides their noise while it blows. Up-force above 20 lifts. `blowing(on)`, `strength` |
| `Ladder` | `size` (y is the height), `rungs`, `holds` | Node at the foot, -Z into the wall. Got on with the button at either end or between, never by walking in; `Climbing` moves the body, so nothing on the way can catch it. It climbs out on to the nearest floor across the edge, or beside the hole. For a rope or a ladder of your own set `rungs = false` and `holds` to where the hands go (x and z from the node). |
| `HazardVolume` | `size`, `damage` (per second), `kind`, `active`, `follows_flag`, `hurts_player` | Drills, presses, steam. Hurts enemies too: a weapon for the player to use. |

Rough rock has clefts between steep walls that nobody gets out of. A level where players come to such rock adds `core/level/held_fast.gd` in its `_ready()`, with `where` for the places it is about: whoever pushes all four ways there for four seconds and gets nowhere is put back where they last walked.

## Things to use and take

All are `Interactable`s: `verb`, `hold_time` (0 is a press), `enabled`, `once`, `extra_reach`, `needs_flag`, `in_peace` (not during a fight), `locked_text`; signal `used(player)`. The prompt
appears when the player looks at the node, or at its child `UsePoint`. Use a bare `Interactable` for anything special.
Each builds a decent stand-in model when it has no mesh of its own.

| Class | Exports | Notes |
| --- | --- | --- |
| `Pickup` | `kind` (rivets, shells, injector, flare, amber, weapon, key), `amount`, `item`, `title`, `flag_on_take`, `direct_on_take`, `objective_on_take`, `still`, `not_on_nightmare` | `still`: lies where it was put and does not sway. `not_on_nightmare`: neither seen nor had there. `item` is the weapon id (`rivet_gun`, `breacher`, `arc_lance`, `spanner`, `grapple`) or the key id. A weapon or key already owned removes its other copies on load, so "in whichever spur you do second" is one pickup per spur plus a flag. `taken` |
| `LogEntry` | `recording` **or** `title` + `text`, `flag_on_read` | `recording` takes title, words and voice from `core/script.json` and plays while you walk. Text opens a page. Kept in the journal. |
| `Switch` | `flag`, `doors`, `two_way`, `objective`, `direct`, `sound` | Optional child `Lever` is tilted. `switched(on)`, `throw(on)` |
| `Door` | `size`, `slide`, `swing`, `open_time`, `automatic`, `stays_open`, `needs_key`, `needs_flag`, `needs_power`, `locked_text`, `start_open`, `lets_hunters` | Origin at the floor, middle of the opening. Own model: a child `Panel` holding meshes and an `AnimatableBody3D` on layer 1. `open()`, `close()`, `seal(on)`; `opened`, `closed`, `refused`. Whatever is hunting opens a shut door by hand after 1.5 s (skitters 2.5 s), unless it is locked, sealed, `automatic` or waits on a `puzzle_` flag. Clear `lets_hunters` where nothing should follow, such as a safe room. |
| `UpgradeBench` | | Spends amber. Put one in each safe room. |
| `Breakable` | `health`, `only` ("blast,pellet"), `surface`, `size`, `drops`, `drop_amount` | A `StaticBody3D`. Bursts into its own meshes. `broken`, `smash()` |
| `ExplosiveBarrel` | `radius`, `damage`, `fuse`, `acid` | Burns 0.9 s, then goes. Sets off its neighbours. `exploded` |
| `GrapplePoint` | `enabled` | The hook hauls the player here and tosses them a little further. Leave 1.5 m clear around it and a landing within 4 m. Reach 26 m. `hooked` |
| `ElevatorPlatform` | `size`, `travel`, `speed`, `shuttle_wait`, `needs_flag`, `on_board` | `go()`, `call_to(at_end)`; `departed`, `arrived(at_end)`. Your meshes and shapes as children. |
| `JammedDoor` | as `Door`, and `tool`, `free_flag`, `past_flag`, `jammed_text`, `lever_text`, `lever_time`, `tried_flag`, `tried_objective` | Stuck until somebody with the tool levers it. `past_flag` spares older saves. |
| `ObjectiveMarker` | `active`, `when_flag`, `until_flag`, `hush_flag` | Nothing is drawn. The player presses "Get bearings" for a two-second hint towards the nearest active one, so keep exactly the right ones active. `hush_flag` silences one for as long as the flag is set, such as while something is being carried elsewhere. |

Something that has to be carried somewhere, or a number of them found, belongs in `Carried.KINDS` (`ui/carried.gd`) with its flags and a drawing: it is then shown over the health and on the map, for one and for two. Nothing shows before the first find. Not for what is a secret or tells of what comes later.

## Fights: `EncounterZone`

Marker3D or `SpawnPoint` descendants are entrances. Enemy scenes placed as direct children are **residents**: they are there from
the start, idle, patrolling or `dormant`, and count towards completion. The fight starts when the player enters (`trigger` ON_ENTER), a resident notices the player,
`start_flag` is set (ON_FLAG), or `start()` is called (MANUAL).

| Export | Meaning |
| --- | --- |
| `waves` | One string per wave: `"skitter*3, host"`. Ids: `skitter host spitter stalker warden foreman brood`. |
| `next_when_left`, `wave_delay`, `arrival_gap` | Next wave comes when this many are left, after this long; seconds between arrivals. |
| `lock_doors` | `Door`s shut and sealed until it is over. Leave empty for a fight you can run from. |
| `min_distance` | Entrances nearer to the player are avoided, and entrances in view are used only if there is no other. |
| `wake_residents`, `hunting` | Residents attack on entry; arrivals know where the player is. |
| `flag_on_complete`, `objective_on_complete`, `direct_on_complete` | |

Signals: `started`, `wave_started(index)`, `completed`. A finished encounter stays finished after a reload.

`SpawnPoint` adds `kinds` ("skitter"), `on_surface` (+Y of the marker is the wall or ceiling normal; skitters cling there), `cue` (sound heard half a second before) and
`enabled`. Give every fight **at least three entrances**, no two in one view: vents, holes, doors, ceilings.

Any `Enemy` has `patrol` (a node whose Marker3D children are walked in order), `dormant` (lies still until it hears or sees something, or `wake()`; a host lies face down, can be walked over, and takes two seconds to get up: leave 2 m of floor), and `faction`.
**Bosses.** `foreman` and `brood` are ordinary enemies placed as residents of an encounter, with a health bar and phases. They call for help through that encounter, so give it entrances.
`Brood.perches` is a node whose Marker3D children are the places it moves between. Her blows reach 5.6 m, a neck strike 6.7 m, and a slam's wave 9.4 m (14.4 m in the last phase): beyond that she spits, lays, and after five seconds moves to a perch nearer the player, so spread them round the room. Give her about 7 m of height.
If the perches stand in a ring, put the origin of the `perches` node at its centre: she then goes round whatever is in the middle and not through it. A long way takes her up to 1.8 s more than a short one.

Parasites and wardens fight each other; `Game.set_flag(&"warden_truce")` makes wardens allies. From then on players walk through them (layer `SLEEPER`, as for
somebody asleep), and one that only stands about steps back from whoever comes within 1.5 m, so that nobody is held in a corner. A level need do nothing for it.

**Budget per fight on Standard** (player with rivet gun, half health of slack): easy 2 skitters + 1 host; fair 3 skitters + 2 hosts; hard, mixed 5
including a spitter. A stalker counts as two hosts, a warden as three. Ammunition: one body-shot kill of a host costs 8 rivets, a weak-point kill 3 or 4 and gives 3 back; place about 60 % of
what a body-shot player would need and let accuracy pay for the rest.

**Light.** Skitters stay out of flare light and hesitate in the lamp beam. Stalkers have no eyes: they follow noise. Steps carry 1.4 m crouched, 6 m walking, 15 m sprinting (a third more on metal,
grating and water), guns 35 to 50 m, walls cut that to 60 %.

## Story and flags

- `Game.set_flag(&"name")`, `Game.flag(&"name")`, signal `Game.flag_changed(flag, value)`. Flags are saved. Prefix yours with the level: `l2_fuse_east`.
- `Game.set_objective("Find three fuses")`: shown for five seconds, and again on request.
- `Story.direct(&"d2_hub")`: maybe said, once per game, never in a zone's first 25 s nor within 4 s of a fight; dropped after 45 s of waiting. Usually set on a `Zone` or `Pickup` instead of called.
- `await Story.cutscene(&"cs_pump_four")`: letterbox, lines from `core/script.json`, hold to skip. Enemies stand still and the player is safe meanwhile. A level's opening scene is watched once in a game: after a death before the first checkpoint it goes straight to where it ends.
- `Story.recording(&"iri_03")`: normally through a `LogEntry`.

- `Game.measure(&"olwen")`: Mr Lamb's register of heights takes somebody down. Ids and remarks are in `core/heights.json`. Creatures are measured when a player kills one, wardens at the truce;
  people and the island need the call. The page appears in the pause menu once a person has been measured.

**Staging a cutscene.** Write `res://cutscenes/<id>.gd`, `extends Staging`, and lay the scene out in `_direct()`: shots, moves, sounds and fades are placed with `on(line)` and `after(line)`, so they
stay with the words when a recording changes. Its origin is the level's. `cs_eye.gd` is a scene inside a level, `cs_landing.gd` one with a set of its own. `player_after` is where the player stands
when it is over; whatever has to be true afterwards goes in `act(..., true)` or `_settle()`, which also happen when it is skipped. `Actor` is a model that talks, turns and holds a pose.
A scene may also be a `Cutscene` node in the level with the same `id`, or `res://cutscenes/<id>.tscn`, made of the nodes below. Without any of them, the words play over the player's own view, which
is right for short ones.

| Class | Exports |
| --- | --- |
| `Cutscene` | `id`, `length` (minimum), `stage` (node shown only during the scene), `flag_after`; signals `started`, `line_spoken(id)`, `finished` |
| `CameraShot` (child, in order; plain Marker3D also works) | `travel` seconds from the previous shot, `hold`, `cut`, `fov`, `look_target`, `easing` |
| `CutsceneCue` (child) | `at` seconds, or seconds after `on_line` begins; `target` with `animation`, or `move_to` + `move_time`, or `method`; `sound`; `flag`; `fire_on_skip` |

## Music and sound

`Level.theme` = `&"l2"` plays that level's calm, tense and combat stems in step, joined to the thump when `WorldFx.interval` is 9 s; combat takes over and lets go by itself. A theme named in
`docs/AUDIO.md` (`&"fever"`, `&"reveal"`) works too; `reveal` and `ending` play once. A theme without a stem (`kettle`, `garden`) plays its next calmer one. A boss brings its own music and gives the level's back. `Music.set_state(&"silence")` for the moments
that matter, `Music.sting(&"victory_sting")` over everything.
`Zone.ambience` is one of the `amb_` names in `docs/AUDIO.md`. `Sfx.play(&"name", position)` once, `Sfx.loop(&"name", node)` until the returned player is freed. `phrase_*`, `garden_note` and `sunbeam` always play in tune; ask for one note with `Sfx.play(&"garden_note_3")`. Volume and distance come from the audio
manifest; events without a recording of their own borrow one (the table in `core/sfx.gd`). Missing files are silent, never an error.
Surfaces, as `surface` metadata on a collider: `metal stone wood water flesh grate dirt glass grass sand` (`rock`, `concrete`, `grating` also work).

## Your level script

```gdscript
extends Level

func _start() -> void:          # player, HUD and saved state exist
	$Fuses/East.taken.connect(_on_fuse)

func _on_fuse() -> void:
	Game.set_objective("Two more fuses")

func _save_more() -> Dictionary: # plain values only
	return {tide = _tide}

func _load_more(data: Dictionary) -> void:
	_tide = data.get("tide", 0.0)
```

`finish()` ends the level: `outro_cutscene`, summary with secrets, then the next level. Also: `player`, `hud`, `zone`, `secrets()`, `blend_environment(env, seconds)`, exports `theme`,
`first_objective`, `intro_cutscene`, `test_loadout` (used when the level is run on its own).

**Your own saved things.** Join group `persistent` and have `save_key() -> String` (`Persistent.key(self)`), `save_state() -> Variant` (null for "nothing to say") and `load_state(value)`. Doors, switches,
pickups, breakables, barrels, encounters, checkpoints, secrets and logs do this already. Keys are node paths, so give nodes real names and do not rename them once people have saves.

**Ways back.** `Game.go_through(level, arrive, stop)` is every crossing between levels that have been played, there and back; `Level.finish()` is only the first one onwards. `arrive` and
`stop` are checkpoints, by their path in their level: the one to stand at over there, and the one here by the door. `Game.leads_back(level, arrive)` says whether the way is open. A `WayBack`
is such a door ready made; the food hoist is one too. Until the player is back in the story's own level, `Game.looking` holds the story place, which the save file names throughout, the
objective shown is the story's, and of the markers only the way towards it answers.
A level is as it was left: beside what is `persistent`, whoever belongs to the scene and was killed stays dead, and a fight half done is over, with whoever was left of it still there. That holds
for doors only; after a death or Continue the story's own level is as its save has it. Levels left before this was written down (`Level.peace`) have nobody hostile in them.
What is found or used up counts at once. `level_starts` keeps, as `rooms`, each such level as it was, so that starting a later chapter again loses nothing for good.
A way stays open however often the level behind it is started again from Chapters: the later chapters then find it as it was when it was cleared, and a run left half-way is dropped.
A level that starts a chase of its own, or shuts a way behind the player, has to ask `Game.looking` first.
Two go together or not at all, and the guest's game knows of the visit too. What takes two in a level (group `coop_only`) asks `Coop.cleared()` and then stands done, for whoever
came through may have done it alone. `coop/tests/pair_back.gd` plays it.
The end of a level that is come back to leads where `Level.onward` says. From Topside to the Engine the doors, the places to stand at and `onward` are all in `levels/late_ways.gd`.
`tests/test_look_around_levels.gd` goes through every level that can be come back to; give a new one its entry in `DONE`.

**Hurting things.** Anything with `take_hit(hit: Hit)` can be hurt. `Fx.explosion(at, radius, damage)` for a blast; `Hit.make(damage, kind, source, position, direction, force)` for the rest.
`Fx.shake(amount, at, radius)`, `Fx.burst(kind, at, direction)`, `Fx.decal(kind, at, normal, size)` for show.

## The map

The player opens it with `map` (M, View): `ui/notebook.gd` holds the map, all places together, and the journal (Hints: `ui/how_to.gd` and `core/clues.gd`; Story). A level needs nothing for it but `plan.res`, baked by
`tools/map/map.sh <id>`; without one (the course) there is only the journal. `Level.walked` (`MapWalk`) notes four times a second which patch of floor each player stands in, and
`save_state()` keeps it as `map`. Active `ObjectiveMarker`s and the last `Checkpoint` are marked. In the view of all places each level lies where `WholeView.PLACES` puts it;
nothing of the head may be drawn before the flag `revealed`. `tests/map_shot.gd` draws a map without playing.

## Checking a level

- `run.sh film scene=... place=x,y,z face=yaw,pitch at=1,2 out=/tmp/a` saves frames; add `kit=all`, `bot=competent`, `do=1:fire,2:!fire`, `quality=0`. Look at them.
- `run.sh cut id=cs_eye level=l3_cisterns out=/tmp/a` saves frames of a cutscene and says when each shot and line begins and where the player is handed back; add `at=1,2,3`, `skip=4` (hold to skip from
  there), `place=x,y,z,yaw`, `flags=a,b`, or `call=_method` (`call=Child/_method`) to start it the way the level does.
- `Bot` (`tests/bot.gd`) plays through real input: `bot.goal = position` walks there and fights what it meets. Use it for the run to the exit.
- `run.sh bake <scene>` bakes each empty region into `<scene folder>/nav_<n>.res` and links it in the scene file.
