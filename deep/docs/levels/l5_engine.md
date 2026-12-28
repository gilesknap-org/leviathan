# Level 5: The Engine (`l5_engine`)

**Feeling.** The biggest room in the game and the smallest gesture. **Landmark:** the heart, 40 m tall, slow, scarred,
light moving under the surface, with Halden's drill bore standing in it like a spear.

**Flow.** `cs_heart` on the balcony. Two approaches (rig decks: industrial, hosts, machinery to turn on them; or the vessel
wall: climbing, wardens if they survived) with secrets and the last upgrades, meeting at the rig control deck.
Shut off three feed lines in any order while the beat slows (`d5_slow`; the beat interval really lengthens from 9 to 14).
Then the **Brood Mother**, anchored round the bore: phase 1 on the lower ring, sacs and limbs; phase 2 she climbs, the
player follows by grapple while skitters pour in and wardens hold the ring; phase 3 on the drill head, close, fast.
`cs_bore`: the player pulls the bore free by hand (hold, with the resistance in rumble and sound). The thump stops. Real
silence, long enough to be frightening. Then the player strikes the hull: a simple nine-second rhythm, three times.
Nothing. Then the four words learned from Dr Vance, HELLO, HERE, PLEASE, GO, played on seven irons, and she answers.
**Escape:** three minutes, no combat to speak of, exhilarating: everything lifting, a rising breath, the way out through
places seen in earlier levels, now lit and healing, out of the blowhole into the sunset.
`cs_ending` aboard the *Nellie*: the island raises its head, looks back once, dives. Credits, with statistics
(secrets, creatures killed, wardens brought aboard, heartbeats). After the credits the menu shows open sea at sunset and the title LEVIATHAN.

**Direct lines:** d5_slow, d5_sacs.

**Changes from docs/PEOPLE.md (2026-12-24).** The level before this one is the Garden; the player comes in through a thin membrane. The way out can also pass the
Garden and Topside. The ending is at **sunset**. The five survivors and Tully wait aboard the *Nellie*; Biscuit goes home.

---

# Plan

Metres. The heart's axis is the origin, the lower ring is y 0. `at(phi, r, y)`: phi 0 is south (+Z), 90 east (+X), 180 north, -90 west.

## The room

The chamber is an egg 88 m across and 58 m high with a floor 70 m across. The heart fills the middle: 40 m tall, 27 m wide, apex in a pool of brine at the bottom,
great vessels going out to the walls at y 33 and through the roof. The bore comes out of the rig head on the south-east wall (phi 60, y 34) and goes down at 33 degrees
into the heart at y 18. From the balcony (phi 0, y 24, 50 m from the axis) it is seen nearly in profile, entering from the upper right: a spear.

**East is steel and cold light, west is flesh and its own light.** The heart is the only thing that is bright, and only when it beats.

```
  y                                                        . the way out: through the roof, north
 58  - - - - - - - - - - - roof - - - - - - - - - - - - - / - - - - -
 42            CROWN DECK round the great vessels (feed 3)   <- vein from the control deck / grapple from the shoulder
 34  WARDENS' SHELF ==vessel==> shoulder of the heart ==vessel==> north ledge          rig head
 24-30  west ledges            BALCONY (start)                                         \ bore
 20                                                                CONTROL DECK (hub: bench, safe) 
 17                                                 DRILL DECK (phase 3) | pipe yard
 14-18                        service bridge under the balcony
  8  AURICLE (feed 2)                     middle ring (phase 2)
  4                                                                SEPARATOR (feed 1, north)
  0  - - - - - - - - - lower ring (phase 1), brine in the middle - - - - - - - -
```

```
                              N
            north ledge ............ SEPARATOR (y 4)
          /        vessel \             |  porch
 wardens'  \                \           | stair
  shelf ----- vessel ---- [ HEART ]   CONTROL DECK (y 20) -- vein up to the CROWN
   |  (y 34)              [ apex  ]\\       |
 vein (secret)            [  pool ] \\ bore |
   |                                 DRILL DECK - pipe yard
 AURICLE (y 8) --- service bridge ----------- gallery --- mud house
   west ledges ----------- BALCONY ------------/
                              S
```

## Two approaches, and where they cross

* **The rig (east).** Hatch, wall gallery with a clear shot down at the bore, the mud house (indoors, lockers, last shift), the pipe yard (fight; a pipe loader on
  rails that the player can start and that kills whatever stands on the track), stair to the control deck.
* **The vessel wall (west).** Ledges upward, inside a vein, the wardens' shelf (fight; with the truce two wardens hold the ledge), then *along a great vessel, across the void, to the
  heart itself*, round its shoulder close enough to touch, and off along a second vessel to the north ledge and the control deck's back door.
* **They cross** on the service bridge, which hangs under the balcony between the end of the gallery and the mouth of the auricle, and at the shoulder, from which a hook reaches the crown.
  Whoever comes by one can go home by the other; nothing locks behind the player until the Brood wakes.

## Three feeds, any order

The feed lines are fat pipes with amber light running in them, all three visible from the control deck. Each has a hand wheel. Shutting one kills its light, and she relaxes: 9, 11, 12.5, 14 seconds.

1. **Separator** (steel, y 4; `steel.outside` is what one sees of it from the rock shelf). A drum, and four ore stamps over the only way through the pit. Two levers, one below and one on the gantry, run the stamps for eleven seconds. Hosts wade through. The wheel is on the gantry behind.
2. **Auricle** (flesh, y 8). A valve of three leaves opens on every beat and shuts again: go through on the thump. The slower she beats, the longer the wait. Inside, islands in brine, spitters.
3. **Crown** (open air, y 42). A blind stalker among the great vessels. The thump covers footsteps: move on the beat. Nothing to stand behind but her.

## The Brood Mother

She is there from the start, asleep in a shell of resin at the foot of the infection that hangs from the wound. The fight starts only when all three lines are shut and the player steps on the ring.

| Phase | Where | Her | The player |
| --- | --- | --- | --- |
| 1 | Lower ring, from at(60, 16, 0) | Four sacs, bite, sweep, slam, spew. Whoever keeps out of reach for five seconds is followed: she works her way round the ring, never through the heart (`engine_perches.gd`) | A full circle to run in, the apex of the heart in the middle to break sight; five stumps and pipe stacks for cover; an outer shelf 2.2 m up that the sweep does not reach; hooks at y 10 all round |
| 2 | On the trunk, at(60, 17, 8) | Two sacs; skitters from below and from the walls | Broken middle ring at y 8: near plates (in reach of the sweep, good angle on the sacs) or far plates (safe from it, open to spew). Hooks, or a stair at phi 125. Wardens hold the ring if there is a truce |
| 3 | Drill deck, at(60, 21, 17), through its well | One sac; ring shocks | 18 x 16 m, two pipe racks for cover, ladder and three hooks to get up, low boxes to stand on when the shock comes |

## The quiet stretch

Between two of the feed lines the player walks from the wardens' shelf along a great vessel to the shoulder of the heart, and off again to the north. Nothing hunts here once the auricle's
feed is shut. On the shoulder stands Dr Vance's last listening post: a rug, a chair, a yellow lamp, seven brass irons with the gap where a note is missing, the four cards with their notes on them, and a note from her.
Play a whole word and wait: the heart sings it back and glows. It teaches, one last time and with nothing at stake, what the finale asks for.

## The four quiet beats

1. **First sight.** The membrane is dark, with a slow shadow behind it. It parts on a beat. No music. The balcony is unlit; the heart lights it.
2. **The silence.** Pulling the bore is holding on while it fights back in three catches; let go and it slips back to the last. There is one more beat, a poor one. Then every loop in the level fades, every lamp of hers goes out, the thump does not come. Only the rig's cold lamps stay. Fifteen seconds from that last beat before Tully speaks.
3. **The rhythm.** The player strikes the collar with the spanner. A ring of dim lamps round the wound fills in nine seconds, so the time can be seen as well as felt. Three good strokes. An early one does not count; a late one starts the nine seconds again and loses nothing. After the first the objective says to strike again when all nine lamps are lit.
4. **The conversation.** Nine seconds of nothing. Then the yellow lamp by the wound comes on, over seven hanging irons and Dr Vance's cards. HELLO, HERE, PLEASE, GO. Each iron has a shape and a height as well as a note, so nothing
   depends on hearing or colour. The card shows the word first; the notes appear under it after nine seconds; after twenty-two the next iron glimmers. No timer, no wrong answer: a wrong note rings and is forgotten.
   She answers each word, faintly, then louder, and a little more of her light comes back each time. After GO, nine seconds, and then her own beat, for the first time without anything driving it.
   Before GO it is saved, and the objective says that this is the last moment to look about; the side vein, which opens on the beat, rests open from the pull on.

## The way out (three minutes)

She breathes in. Everything loose lifts. Behind the player the sea comes in from below, because she is about to dive.

| | Place | Moves by | Time |
| --- | --- | --- | --- |
| 1 | Up past the whole height of the beating heart to the crown | updraught | 10 s |
| 2 | The edge of the **Garden**: colour, the herd, Biscuit home among them | run | 25 s |
| 3 | The **breathing hall**, clear and rose | long updraught | 25 s |
| 4 | The **Cisterns** bell, water running upward | a slab carried by the rising pool | 30 s |
| 5 | The **Workings**: arches in pairs, the lift, one round window lit | stairs and boards, the wind behind | 35 s |
| 6 | The **blowhole** | thrown out | 6 s |
| 7 | **Topside** at sunset, down to the rope and the *Nellie* | run, no danger | 20 s |

**Played by hand, 25 December.** Until then the walk moved its bot on wherever it was held up, and on the way out that hid a real fault: the updraught in the breathing hall set the player down half a metre short of its ledge, every time.
It now goes 3.5 m higher and throws further. Every updraught also takes hold of whoever runs into it; before, the one at the heart let a runner out on its far side, down to the ring. `walk.gd` now plays these three legs with forward,
sprint and jump alone (`test/hands.gd`) and prints NOT THERE if one fails. Without help the way out takes the bot 53 s. A jump onto the bore no longer counts as being carried up: the bot then stood on it and waited for the breath until the water came. At feed 2 the fight bot sometimes came by the south ledge, jumped where the way turns and slid off sideways into the brine, round and round until its time was up; now it takes the corner by hand after 20 s without headway. People are not held up there: the jump from the ledge 8 of 8, from the brine by the north bank to the feed 8 of 8.

## Walked with keys only

**27 December: `walk.gd` has no other way any more.** Whatever its options, nobody is moved, given or opened anything. It ends with 0 only if it came to the end asked for, and with 1 at a BLOCK, a flag that is not set, 25 deaths on one save (`lives=`), or no ending.
Until then only `pure=1` was honest about it. The plain walk moved its player on whenever it stuck, gave a step up after 240 s, called it reached, and ended with 0. Without `calm=1` the fights are real; after a death it goes on from the save, as "Try again" does.
Two places looked like holes in the level and were not (`test/held.gd` asks them and twelve more, by keys and by the walker, four starts at each):

* (26, 2.5, -16), beside the foot of the wall stair. The shared bot takes a corner as passed one metre before it, turned too soon and pushed at the side of the stair: 0 of 4. By keys 4 of 4.
* (28, 1, 22) and all along the ring there. No obstacle: a host asleep on the gallery's far end, 17 m overhead, is in plain sight from here. The shared bot goes for whatever it sees, awake or not, and walked to and fro under it until its time was up. The host does nothing. The walker (`careful_bot.gd`) keeps to its way.
* The bare ledges under the yard, (39.3, 6.9, -2) and (35.5, 8.4, 19.9), have no way on the map. A step or jump towards the heart leads off them; the walker does that when no way leads on.
* The updraught in the Auricle blows only after feed 2, and the map shows it as a way always. The walker, fallen down there before that, went to it again and again; it now leaves out an updraught that does not blow (`only_real_ways`).

With real fights and the usual start: three walks finished, with 1, 27 and 19 deaths, most of them in the separator (a host takes 43 of 100) and on the drill deck with the Brood Mother. The walker lets itself be cornered; the numbers say little about a person.
**No fight without end below the service bridge.** A host put on the rock at (0.2, 3.8, 38.2) and a player at 45 places within 24 m: out of its sight the fight was over within 15 s each time. Alone only; for two it was not asked.

`walk.gd -- pure=1` (calm, 36 rivets, 6 shells, 1 injector) never places the player, opens, presses, strikes or gives anything: it holds keys, and takes neither the hook nor the crawlways. It prints MOVED if anything carries the player
a long way in one step (only two scenes do: the first, back to the rail, and the one at the bore), FELL, every climb, REFUSED for a climb that only the ceiling rule of `player_motor.gd` forbids, and ends with BLOCK where it cannot get on. They are 9.5 m and 6.1 m, to where the scene's camera comes to rest.

Everywhere the older walks had put the bot, read from their traces, and what hands make of it:

| Where the test helped | By hand |
| --- | --- |
| Fallen to the ring from the gallery, pipe yard, crown, shelf, shoulder or service bridge, and put back | Stair at (24.7, 2.2, -17.9), a running jump over the gap in the terrace, the deck ladder: 8 of 8 as far as the ladder; and all the way round without either, 188 m |
| **Put on the drill deck, in her last phase and after every fall** | **The ladder let go half way, 5 of 5: nothing stood behind its rungs and one leaned through.** It has a back now (`engine_rungs.gd`): up from the front and both sides. The three hooks of the deck work from 604 places, 24 of 24 |
| From (-33.9, 9.9, 17.2) to the valve | 8 of 8, 2 s |
| From (-9.5, 14.8, 35.9) down to the ring | 8 of 8, 2 s |
| Feed 2 pressed from the brine | Out by two banks, and the jump to the feed: 8 of 8 |
| Separator stair at (17.5, 5.1, -55.5), wall stair to the porch | The bot passes by itself |
| Standing still on the heart's flank (7.5, 8.3, -7.0), below the service bridge (4.0, 1.5, 36.2), on the shoulder (7.5, 33.3, -10.9) | One walks off: 7, 6 and 7 of 8 directions lead back to the balcony. The hook to the crown: 3 of 3, with a jump over the rail |
| In the gutter behind the ring's north-east terrace, (17.7, 0.2, -29.7) to (31.4, 0.8, -16.1), which the map of ways does not know | One jumps out: 1 to 4 of 8 directions from each of four spots, and 5 or 6 of 8 from the slopes above it. |
| The way out: into the heart's updraught, the breathing hall, the slab | Mended on 25 December, see above |
| Doors, feeds, bore, collar, chime, rope worked by script | All worked by the key, next line |

From the balcony to the credits on the code with the new climbing rule: seed 1 in 1640 s, seed 2 in 1572 s, no BLOCK, no climb refused. Earlier starts of seed 2 and a seed 3 ended early through the bot: it stood with its back to her on the deck,
changed its mind on the last rung, and was shoved aside at the irons by a skitter from a fight it had left open on the crown. The last was the level's fault too: **whatever still lives and is hostile now drops when her heart stops** (`_all_fall`), 16 to 0 in the check. The two whole walks were made before that line;
it was walked from the bore to the credits after it, seeds 8 and 9.

`press.gd` goes through everything with a prompt, 45 things, and works it with the key from a place a body fits and a way leads to. **One failed: "Strike the collar" never showed**, because the point to look at lay behind the lip of the deck; it is higher now.
The first pump, with its brass plate, amber and injector, stands on a railed deck in front of the rig head's roof (`steel.lookout`): a secret only the hook reaches. The roof itself runs into the rock 0.4 m behind its edge, and everything on it was shut in there. 8 of 8 by `ladder.gd -- HookPump`; whoever steps off lands on the drill deck unhurt. Of the finds only *A hand on the wall* is still `reach=False`: a script gives it, its box is under the world on purpose. `in_reach` makes no exception for this level.

## Secrets, easiest first

1. *Lost property* (mud house, a locker room behind the drying coats). 2. *Under the balcony* (service bridge, a ledge only seen looking back). 3. *The side vein* (west, a slit that opens on the beat).
4. *A hand on the wall* (the shoulder of the heart, the old scar). 5. *The first pump* (a hook up to the deck on the rig head, from the drill deck or the yard).

---

# As built

Folder `game/levels/l5_engine`. `layout.py` puts together `rock.py` (caves), `heart.py` (the heart, vessels, infection and bore as distance fields), `steel.py`, `escape.py`, `play.py` (fights, pickups, logs, triggers),
`aboard.py` (stand-ins for the ending), `dress.py`, `dress_east.py`, `dress_west.py`, `crew.py` (this level's own sets), `walls.py` (hangs a kit piece on the nearest wall), `views.py`, `texts.py`.
`signs.py` and `sounds.py` make the level's own signs and sounds and only need running again if they change.

**Resolution.** `L5_VOXEL=0.5` makes a quick build; without it the layout's own value is used.

**Set pieces.** Stand-ins at true size are used until these files exist; then they are picked up with no change here:

| File | Origin and facing |
| --- | --- |
| `models/setpieces/heart.glb` | On the heart's axis, at the height of the lower ring (y 0 of this level) |
| `models/setpieces/bore.glb` | Has arrived: along +Z, tip at the origin, clamp at 7.25 m. `engine_bore.gd` turns it and hides its rig head, lamps and desk |
| `models/setpieces/nellie.glb` | Has arrived: bow -Z, waterline 0 |
| `models/setpieces/creature.glb` | As `island.glb` |
| `models/people/<id>.glb` | Feet at 0, facing -Z. Ids: as in PEOPLE.md. Each stands on a mark `Shape_<id>` in the ending |

**Flags.** `l5_seen`, `l5_control`, `l5_feed_1..3`, `l5_brood_dead`, `l5_pulled`, `l5_answered`, `l5_out`, `l5_wardens` (how many lived when the Brood Mother died), `l5_lost_<marker>` (a warden of the shelf or the ring who fell and does not stand there again), and sets `wardens_saved` for the tally. Reads `revealed` and `warden_truce`.

**Saves.** The balcony, the control deck, the north ledge and the ring's north door (these three save again after each feed), the ring when the Brood wakes (whichever way the feeds were shut), the drill deck when she is dead and again when she has answered, then five on the way out. "Get bearings" always has an answer
(`engine_bearings.gd`): the open feeds, the Brood, the wound, the next draught, the rope.

**Playing it without hands.** `run.sh headless --fixed-fps 60 --script res://levels/l5_engine/test/walk.gd -- calm=1 from=crown to="feed 3"`; steps are named in `test/walk_stage.gd`.
A walk only counts if it was made after the last build.

**Other checks**, all `run.sh headless --script res://levels/l5_engine/test/...`:

| Script | What it answers |
| --- | --- |
| `traps.gd` | Falling, leaping and climbing as a player can: is there any place one can get to and never leave? Only the foot of the cliff may be listed; the level puts the player back on the path there |
| `stuck.gd` | The stricter question, by floor and links alone: which patches have no way out? Most are roofs nobody reaches |
| `path.gd` | Is each step of the walk joined to the next, and by which links? |
| `nav.gd -- routes` | Writes the routes that `layout.py` keeps clear of furniture |
| `climb.gd -- x,y,z x,y,z` | Can a player with no enemies about walk there, and what stops them? |
| `leap.gd -- [out] [keen] x,y,z x,y,z` | Can hands do it: straight through these points with forward, sprint and jump, no path and no help? `out` has the breath rising |
| `press.gd` | Can everything with a prompt be worked by the key, from a real standing place? `after`, `roof` and `x,y,z` see the file It cannot judge `DeckLadder`, whose prompt goes up and down with the player: `ladder.gd` does |
| `ladder.gd [-- HookPump]` | The deck ladder and the hooks, one key at a time |
| `perch.gd -- x,y,z` | Can one walk off there, and does a way lead back? |
| `rest.gd` | Does a hunter with no way to the player go home, and hear again later? |
| `again.gd` | Continue from the late saves (the ring, the drill deck once she has answered, under the sky): is everything as it should be? |
| `shore.gd` | One player comes up under the sky and it is saved on the way to the rope; they die, quit and continue there, and still get the end, once |
| `draws.gd -- x,y,z x,y,z` | What does this view cost to draw, by kind? |
| `peek.gd -- <node>` | What stands under a node, where, and whether it shows |

**Views to judge on a good card** (`views.py` has them all): 02 first sight, 04, 10 to 14, 25 crown, 30 separator, 45 shelf to heart, 47 last post, 56 auricle, 60 ring, 70 to 73 drill deck and wound,
81 garden, 83 hall, 85 bell, 86 arches, 90 to 92 Topside, 95 to 99 the ending.

## Ammunition

Reckoned for somebody who arrives with 36 rivets, 6 shells and 1 injector and who missed the arc lance (it lies on one of three ways through the Cisterns). `walk.gd -- calm=1 honest=1` starts with just that, gives
nothing on the way, leaves the Brood Mother to be shot, and prints rivets, shells and injectors at every save, at both ends of every fight and whenever the guns are empty. `rivets=`, `shells=` and `lance=1` change the start.
Before Christmas the walk always began with 72 rivets and 14 shells and knocked her phases off itself, so it could not show that the first two fights emptied the guns, nor that one could reach her with ten rivets.

* **On the way.** Rivets and shells before or in every fight. In the first full walk after this the guns never ran dry before her, and the bot reached her with 64 rivets and 13 shells instead of 10 and 1.
* **The Brood Mother** (`engine_bags.gd`). Two bags come down from the rig as she wakes, more where she goes at each phase, and one more whenever the player is under 14 rivets with none lying near. Shells are not counted: they do nothing
  at 15 m. Without this the fight could truly end in nothing: with her sacs burst no skitters come, so there is nothing to beat with the spanner for rivets.
* **One fight at a time.** Residents of a fight hear shots at two fifths of the usual distance until somebody comes near. A rivet carries 34 m, and one in the gallery used to wake the yard, the bridge and the crown.
* **Two walks from start to exit with only that** (seeds 1 and 2, nobody hurt by anything, nothing given): the guns were never both empty. Before the Brood Mother never under 47 and 53 % of full; she was reached with 72 rivets and 10 shells,
  and with 34 and 14, and died with 17 and 17, and 22 and 16, left over.
* **With real damage and restarts** (`lives=40`, no `calm`): no save leaves the player poor. The ring before the Brood Mother saves full health, 66 rivets and 12 to 18 shells. The bot died once in the separator and four times to her, always in her
  third phase and without an injector; now one comes down at her second and third phase for whoever has none.
* **Stranded hunters** (`engine_rest.gd`, `test/rest.gd`). Whoever has had no way to the player for six seconds, and is not looking them in the eye, is back in their place and at rest until there is a way again or something hurts them.

## Nothing hangs in the air

The scan of `docs/FLOATING.md` found 618 things here at first; `mended` is set and it finds none now. Before and after: `l5_engine_float_before.jpg`, `l5_engine_float_after.jpg` (plain geometry, the same views).

* **Held by hand** (`hold.py`, drawn last, no collision): a hoist line with a swivel over each of the 13 hooks; arms and stays for the wall lamps; gratings, posts and arms under the floodlights, tipped as the lamps are; raking struts under the
  wall stairs and the gallery's landing; posts under the loader's and the stamps' levers; a shelf in the Mud House. In `steel.py`, `dress_east.py` and `escape.py`: braces and cables that reach the rock, struts under the left mast,
  arms for the pipes over the yard, hoses that loop back under the drill deck, planks that lie flat (they stood on edge), struts under the last board.
* **Where the rock really is.** The rock is drawn from a simplified mesh, up to half a metre from the field `L.sample` asks. `seats.json` holds distances to the rock as built, written by `test/seats.py`; `walls.seat`, `end` and `ground` read it.
  Run `test/seats.py` (some ten minutes) after the rock or the place of a brace changes; without an entry the guess in the layout holds.
* Exceptions (`afloat.json`): the rope ladder's free foot, the load of drill pipe with its open ends, a length of pipe left on the boards of the way out, the drill string, whose end lies inside her, and feeds 1 and 2, which run inside the wall for most of their way.
  Her heart and the bore are asked as one thing each (`whole`), since their parts move against each other.
* `build.sh level l5_engine dress` keeps the last scatter as it was. After a change to an `L.scatter` in the layout, build all (`build.py l5_engine all`, a quarter of an hour).
* The ways are the same, but `nav.res` is not byte for byte the old one: the two new rails (below) and the pump house's tanks, which now stand on their floor, take a little from it.
* Put right on the way: two pickups at the first pump hovered in front of the rock (now on it), two barrels on the lower ring hung over 2 m, and two spawn points on the wardens' shelf lay inside the rock.

**Falls.** `walk.gd` counts a fall whenever it stands more than five metres under the furthest point of its route. Seven walks had 5 to 10 of them, never stuck; that is the level, and some are only the other way down. A fall never hurts
(nothing in the game does fall damage) and every ledge has a way back up. Two places gave no fair warning, a dark gap between yard and Mud House and one between the wall stairs' landings and the rock; both have a rail now.
Behind the lower ring's outer edge (phi 110 to 148) lies a trench two metres deep, in two halves with a rib of rock between them. Boards lead out of either half (`dress_east.py`, `RingBoards`), with a hand lamp at the foot; before, only a jump did,
and nothing showed it. They are too narrow to join the trench to the ring on the wardens' map. `test/trench.gd` asks for a way out on foot alone from twelve places.
The open edges that are left are lit and seen from the walkway: the two gaps in the service bridge's rail, the ledge from balcony to gallery, the torn middle ring and the crown.

**Reach.** Inside, the player's camera sees 180 m (`engine_outdoors.gd`), outside 600 m. The furthest sight on foot inside is 144 m (`test/sight.py`). The card sorts lamps by depth in 32 steps of that length, so a shorter one leaves fewer lamps in each.
For the same reason the head floods reach 40 m instead of 46 and the drill floods 20 instead of 24, and only one lamp of each pair carries the haze: their beams lie in one another.

## The look of the stone

- `engine_rock.gdshader` has the shared scanned stone (`stone.gdshaderinc`) on bare rock only; flesh is as it was. Three things of its own: the scan is bent slowly, so that
  walls seen from thirty metres show no grid; where a round wall turns from one side of the scan to the other the two meet along a ragged line (`ragged()`), since mixed half
  and half they are a curtain of streaks; and the hall of the arches is laid in black and brown beds.
- `scans.py`: one scanned wall, behind the yard. The sea cliff was tried and left out: nobody sees it from the water, and from the edge one looks behind the patch.
- `engine_stones.gd` gives the shared boulders, red desert stone, the colour of the ground they lie on: a dull yellow-brown on the shore, the Engine's red-brown inside. All four scans of the kit are listed in `layout.py` and `materials.gd` (b, c, d, e); one that is missed stays pink.
- The daylight down the blowhole (the `shaft` over the arches) is set at level start in `_thin_daylight()`: a softer edge than the fixture has, and a good third as much of it in the air.
- `sunset_sky.gdshader`: the stars are one to a cell of the sky, most cells empty. They came out of the tiled noise picture before, in the same clump over and over. Topside's sky has no stars.
- `crumbs.py`: carving leaves crumbs, 646 here. Counted again: 49 of them were lumps that hang on nothing, 30 of those over the sea and 19 inside; the other 597 were bubbles shut in the rock, which nobody ever sees. Run it after each `build.sh level l5_engine
  rock`, then build with `dress`.

## How long the start takes

Measured without drawing on a busy nuc2 (nuc1 is about a third quicker), milliseconds. Nearly all of it is one thing: every picture of the models under `models/` is stored without loss (`compress/mode=0`), and
the processor unpacks each at some 0.1 s for 2048 x 2048 before the level may go on.

| | before | now | now, and the models' pictures compressed for the card |
|---|---|---|---|
| the level's own files, entering the tree | 2200 | 2600 | 5200 (the computer was twice as busy) |
| ending stage: the Nellie and her crew | 7600 | 0 | 0 |
| grazers in the garden | 1300 | 0 | 0 |
| player's hands and gear, screen (`level.gd`) | 3200 | 3300 | 500 |
| Brood Mother, Host, Stalker | 3700 | 4000 | 970 |
| drill string, heart | 1600 | 1800 | 300 |
| pickups | 450 | 500 | 110 |
| all of it | 20100 | 12400 | 7500 |

* `EngineEnding.prepare()` fetches the boat and the crew on another thread (`engine_later.gd`) when the way out begins; `begin()` takes at once whatever is still missing, so the scene can be called from anywhere. The grazers come the same way in the first seconds.
* What is left is in shared hands, see below.

## What it costs to draw and to think

Counted on nuc2, 26 December (it draws by software, so pictures are counted there, never timed for the player).

* **The walking map comes in two parts** (`engine_ways.gd`). While the fighting is on (`l5_seen` to `l5_answered`) only the floor below 70 m lies on the map, 17,115 of 33,519 pieces: every question for a way goes through all of them, and cost twice
  what it does in the Workings. Before and after that the whole map is there, for the shaft, the island and the shore.
* **Still shadows** (`engine_still.gd`). A lamp draws all its shadows again in every picture as long as one thing in its light moves. The heart beats, the drill turns, the trunk and the shell swell, and each of them stands in the light of nearly every
  lamp of the yard. A copy that keeps still throws the shadow for them. The heart's has the same openings as she has (`heart_ways.gdshaderinc`).
* **No shadow at all** for what is flat or no bigger than a shoe, and for what sways (`L.settings["no_shadow"]` in `layout.py`).

Shadow draws a picture in a played fight, mean and worst, old and new taking turns every 36 pictures of the same fight:

| | before | with these | and with the two shadow patches under "Needs from others" |
|---|---|---|---|
| yard | 3,650, 5,990 | 2,900, 4,440 | 2,740, 4,400 |
| behind the separator | 2,730, 4,890 | 1,990, 3,420 | 1,970, 3,780 |
| crown | 3,420, 5,090 | 2,270, 3,220 | 2,420, 3,340 |
| the Workings' yard | 3,280, 5,940 | - | 3,200, 5,930 |

What is left in a fight is honest work: creatures and the player's lamp move, and each creature has every lamp it stands in draw everything again. The two shared patches help where nobody fights.

## Needs from others

- **Whoever is put somewhere in the middle of a pull goes back again** (`core/player/player.gd`, `place()`). It sets the place, but a pull over an edge goes on and sets the body to its own end in the next tick, and a hook goes on pulling. Shown in the Engine: put from the ledge at (-24, 12.2, 28.7) to (3, 1.8, 24), a player stood at (-24, 12.2, 29) again 1.5 s later, or hung at (-12.7, 10.3, 26.7) with the hook. Probably why `pair.gd level=l5_engine` once waited 45 s for the Brood Mother: her scene waits for both in the ring. With this patch, tried for a pull, a hook and a ladder, they stay where they are put. As the first lines of `place()`:

  ```gdscript
  	# A pull over an edge, a hook or a ladder would carry them straight back
  	if motor.mode != PlayerMotor.Mode.WALK:
  		motor._enter(PlayerMotor.Mode.WALK)
  ```
- **Every lamp draws its shadows again five times a second** (`world/world_fx.gd`, `_share_shadows`). It sets `shadow_enabled` on every lamp in reach every 0.2 s, and Godot counts even the same value as a change (`light_set_shadow` raises the light's version), so
  all sixteen draw everything twice, in two pictures one after the other. Behind the separator that is 860 to 880 draws instead of 0 to 17. Patch, in the last loop:

  ```gdscript
  	var lamp: LightFixture = found[i][1]
  	var on := i < int(Quality.get_value("shadows"))
  	# Even setting what is set already has Godot draw all shadows of the lamp again
  	if lamp.light.shadow_enabled != on:
  		lamp.light.shadow_enabled = on
  ```
- **Fungus, roots, kelp, bone and tissue count as moving** (`world/shaders/flesh.gdshader`, `tissue.gdshaderinc`). `vertex()` names `TIME`, so Godot has every lamp near one of them draw all its shadows in every picture, even for the kit's own fungus, roots, kelp and bone, whose `swell`
  is 0. Godot only looks for the word in `vertex()` itself: `float now() { return TIME; }` above it, and `now()` instead of `TIME` in it, moves everything as before and leaves the shadow where it is (two centimetres off at most). In the Workings' yard, nobody
  fighting: 3,202 draws a picture before, 377 with both patches.
- **The height detail of the walking maps** (`world/build/build_level.gd`, `detail_sample_max_error`). 0.3 is three centimetres and gives this level 33,519 pieces; 1.0 gives 14,253. Every question for a way costs in proportion, in every level. Needs a build and the walks of each level.
- **The float scan does not look at the rock itself.** Crumbs of carved rock can hang in the air of any level. `game/levels/l5_engine/crumbs.py` finds and removes them from
  `.tools/build/<id>/rock` in some seconds; made general (the folder as an argument, no `LAND`), it belongs in `build.py` after the carving. On 25 December the built rock of the other levels had these lumps, all in sight of the floor unless said: Station Nine 37, Workings 117 (114 in sight), Cisterns 91, Fever 3, Topside 105 (94), Garden 1, Heights 83 (82). Half of them are shorter than 30 cm. Nothing was taken out there.
- **For one frame after a scene the picture shows where the player stood before it** (`core/player/player.gd`, `place()`). A scene ends on a timer, and timers run after the view has moved for that frame, so the frame is drawn from the old place: 9.5 m back after `cs_heart`, 6.1 m to the side after the first half of `cs_bore`. The same must hold for every scene with a `player_after` (biscuit, descent, eye, foreman, heights, kettle, lab, power, pump_four, topside, warden); measured only here. The Engine does it for itself in `_scene()`. For all of them, at the end of `Player.place()`:

  ```gdscript
  	_open_eyes()
  	_open_eyes.call_deferred()

  ## At once, for a scene that ends on a timer, after the view has moved; and again deferred, for one that is skipped, before it moves.
  ## Only deferred is too late for the timer: the drawing side has the camera already. The smoothed position is a step behind, so not that.
  func _open_eyes() -> void:
  	view._process(0.0)
  	view.global_position = global_position + Vector3.UP * motor.eye
  ```

* **Quiet puzzles.** Notes, lengths, shapes and colours come from `puzzles/phrases.json` through `Phrases`, `NoteShape` and `PuzzleSound`; nothing is copied here. The irons speak in the posts' brass voice, she in her own.
  THANK YOU has the F sharp no iron has: only she sings it, as she dives in `cs_ending` (`audio/goodbye`, made by `sounds.py`). The word stands nowhere in this level. `core/phrase_strip.gd` would print it if the fifth phrase
  has been learned and `puzzle_cards` is set; it should leave that one strip without a word.
* **Core.** The credits want wardens killed and saved and secrets found; the ending shows a tally from what `Game` keeps now. Nothing counts wardens killed yet, so that row is left out; `wardens_saved` counts only those who came aboard here. A count of real beats would let "Heartbeats (approx.)" be plain.
* **Menu.** After the credits: open sea at sunset (it was dawn) and the title.
* **Pipeline, wall pieces.** `build.py` counts a piece fixed to a wall as floating unless its name is in `HUNG`. `layout.py` adds the names at run time; it would be tidier if `L.set` took `hung=True`.
* **Skitters.** `enemies/skitter.gd:259` turns one normal into another with `Vector3.slerp`, which complains ("axis must be normalized", hundreds of lines in one fight) when the two nearly agree. Patch: `_normal = _normal.lerp(under.normal, 0.35).normalized()`.
* **Checkpoints.** `restore_health` is a number, and `True` becomes 1. A check in `build.py` that refuses a truth value there would have caught this in two levels.
* **Models' pictures, the slow start of every level.** 406 pictures under `models/` have `compress/mode=0`: 1350 MB on disk, 22 MB each on the card at 2048 x 2048, unpacked by the processor at every start. With `compress/mode=2` a model is read five to six times faster,
  they take over 500 MB less on disk and a quarter or less of the memory on the card. Patch: let `tools/kit/imports.py` also go over `models/people`, `creatures`, `setpieces`, `gear` and the rest, then `run.sh import`. Tried here with `high_quality=false`, for the times only: nobody has looked at faces and normal maps
  yet, and `high_quality=true` (BC7, twice the size of the smallest) is the safer choice for those. Shaders that read a normal map as three channels need `compress/normal_map=0`.
* **Pipeline, mended pipe ends.** `rests.py` `blind()` sets the six bolts of a blind flange with `x[:, 0] * cos + x[:, 1] * sin`, but the pipe's axis is the second column of `x`, so four of them stand off the flange, up to a pipe's radius along the pipe. Patch: `x[:, 2] * np.sin(t)`. The one pipe here that got such an end is an exception instead.
* **Pipeline on nuc2.** `run.sh views` expects `xvfb-run`, which is not installed there.

## Text a player reads

* `texts.py`: Site visit; Drill crew, last shift; Stamps, working instructions; To all at Station Nine; On a bedroll; Chalked on a clipboard; Dr Vance's last post; Brass plate.
* Name plates (`names.py`), outside: MUD HOUSE (both doors), CONTROL DECK. The Separator has its feed line sign.
* `signs.py`: Deeper together, Feed line 1 to 3, Viewing platform, Fully automatic, Keep clear, Quiet please, Lost property, Feed valves.
* Objectives (`l5_engine.gd`): Find a way to the bore / what is left of the feeds / Kill the Brood Mother / Climb after the Brood Mother / Get up to the drill deck / Go to the wound / Pull the bore / Strike the collar three times, nine seconds apart / Strike again when all nine lamps are lit / Play the words on the chimes / Get out. Go up / Take the rope down to the Nellie. At the start: Walk up to the membrane.
* Verbs: Start the pipe loader, Run the stamps, Climb down to the Nellie, Rest your hand on the scar, Strike the collar, Ring the chime, Hold to pull the bore, and those of the wheels.
* Place names: The Engine, Mud House, Pipe Yard, Control Deck, Separator, The Auricle, Wardens' Shelf, The Crown, The Lower Ring. Secrets: Lost property, Under the balcony, Side vein, A hand on the wall, The first pump.
* The tally (`engine_tally.gd`): Secrets found, Creatures killed, Wardens saved, Heartbeats (approx.).
* Reviewed by Astra on 2026-12-24 and applied. New since: the sign Fully automatic now says "We appreciate your interest", so that the words of the last phrase are kept for her.
