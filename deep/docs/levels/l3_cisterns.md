# Level 3: The Cisterns (`l3_cisterns`)

**Feeling.** Beauty, and being watched. The first place that is not ugly. Black water, blue and green light, hanging
curtains of glowing threads, silence. No Halden machinery beyond the first room apart from Vance's own small camps.
**Landmark:** a slow waterfall of light down the middle of a bell-shaped cavern 50 m high, three pools stacked round it.

**The tide.** Water in all three pools rises and falls together by about 2.5 m on a 36 second cycle (four thumps), air
sighing in and out with it. Low tide opens floor routes, tunnels and creatures' hiding places; high tide lets you reach
ledges and floats platforms. Always readable: glowing tide lines, sound, and moving threads. Being caught is
uncomfortable, never an instant death.

**Flow.** Lift wreck, the lower pool, then an open vertical hub with three ways up: **the drowned stair** (tide timing),
**the threads** (grapple across the void, spitters and wall skitters), **the choir** (dark wind galleries where stalkers hunt
by sound; the wind covers your noise when the air moves). Any one reaches the middle pool; the others hold
the **arc lance**, upgrades and Vance's camps. Wardens patrol here and can be avoided, or drawn onto the parasites.
Safe room: Vance's boat camp. The upper gallery holds her laboratory: warm lamplight, drawings, plants, a cot, the
chart of drift, tuning forks. She lies at the wall with her hand flat against it: `cs_lab`. Take the fork.

**Finale.** The passage beyond is smooth and warm. A hold-out at the still, black lake as everything in the cavern flees
towards you, past you, away from something: the last stand is not against a boss, it stops by itself. Silence. The lake
wall opens: **the Eye**, 25 m across. `cs_eye`. Title card LEVIATHAN, set the flag `revealed`.

**Clues.** The tide and air move together. Her chart. Her word cards. The sound a fifth below. Growth rings in the pillar.
**Recordings:** iri_05, iri_06, iri_07, iri_08. **Direct lines:** d3_tide, d3_stalker, d3_lab.

---

# As built

Built by `build.sh level l3_cisterns` from `layout.py` (caves, water, views), `camps.py` (everything placed by hand),
`props.py` (Vance's things), `groves.py` (sets that keep any place from being bare), `play.py` (zones, fights, finds, words, scenes). Metres; the bell stands at the origin,
south is +z. Pool levels are means; every pool moves ±1.25 m on 36 s.

## Map

```
                 z -50   VANCE'S CAMP (safe, y 18) - dinghy, canopy, word cards
                            |
   DROWNED STAIR     MIDDLE TERRACE + MIDDLE POOL (y 16.4), the ringed pillar     LOFT (y 11)
   lock 1, lock 2  \   /                 |                                      /    \  fifth-below pipe
   siphon, lance    \ /          B E L L  (50 m high)                    LOW GALLERY / HIGH GALLERY
   shelf (y 10)      X   window   threads, hooks, light spire (y 25)            \    /
        \            |   ledges   LOWER POOL (y 0)                           CHOIR NAVE (y 3)
         \---- west mouth ------- balcony (y 6) ---------------- east mouth ----/
   RIB STAIR (y 18 to 33)                |
   back of the bell, windows         dip tunnel, low door (secret)
        \                                |
     UPPER GALLERY + UPPER POOL     LIFT WRECK (y 5, z +60)
        (y 33, z +20)
             |
        LABORATORY (y 33, x 21) == Vance's wall == PASSAGE, down and warm == BLACK LAKE (y 23, z 85) == THE EYE
```

**Three ways up** from the lower pool to the middle terrace. The balcony shows all three mouths at once, each with its
own glow, and the light down the middle.

| Way | Skill | Low tide | High tide | Who waits | What it pays |
|---|---|---|---|---|---|
| Drowned stair (west) | reading the tide | walk the floor of the locks; the siphon to the lance shelf is open | swim up to the ledges, rafts rise | dormant hosts on the bed, skitters when they wake | **arc lance**, shells, amber |
| Threads (centre) | grapple | column feet dry, hollow shut | shorter falls, the high hollow opens | two spitters in facing holes | amber on every perch, fast |
| Choir (east) | listening | no change | wind blows harder on the rise | two stalkers, nave and loft | injector, shells, the fifth-below pipe |

**Loops.** Low and high choir galleries join at both ends; the terrace drops back into the bell; the rib stair has
windows onto the bell, with ledges down to the perches; the upper pool drains through a pipe too smooth to
climb to the drain room, whose other way out climbs to a lip above the ledge in the bell and so back to the rib stair. Stumps of stone stand across the middle pool's lip, so that the water runs over it and a swimmer does not. The locks join nave-side shore and lance shelf both ways.

**Sight lines.** The waterfall of light is seen from the balcony, both side mouths, every column, the terrace lip, the
rib windows and the upper pool's rim. Vance's lamp on the terrace is seen from the bell floor; the laboratory's windows
glow over the upper pool. Warm light means Vance everywhere until the passage, which is warm for another reason.

**The wall by Vance.** `collar.py` measures where the rock takes over from `CisternMembrane`, tells its shader, and lays cords and
roots over the join. They are coloured like root and stone on purpose: nothing here may look like meat before the Eye opens.

**The lake's image of the Eye** is a second camera under the water (`cistern_mirror.gd`), which runs only while the Eye is open.

## What grows here

The rule of docs/DRESSING.md, met mostly by nature; Vance's camps are the warm islands in it. `reef.py` walks every route (`ROUTES`), looks for the rock on both sides and plants what it finds room for, so a change of the carving moves the growth with it:
- **Stone** (`cistern_rock.gdshader`): the scanned stone of docs/LOOK.md, with a cheaper face of its own beyond 22 to 27 m. Underfoot lies gravel with stones from a fingernail to a fist in drifts; bare rock shows only in small patches. Loose stones are dull and wet only beside standing water. Scanned boulders and boards get this level's tint at run time (`_dress_things` in `l3_cisterns.gd`), so the shared materials stay as they are.
- **Reef** (`cistern_reef.gd`): colonies of ruffled, lit shelves with threads under the rims, and tubes at the wall's foot that draw in when the player comes close. Large ones only above head height; nothing collides. Colour goes from blue at the wreck through green to coral on the way to the lake.
- **Wall foot and water's edge:** a group of stones, shells, fronds or amber in three sizes; low ones only along pools and drops, so that the wide views keep something near.
- **Pads** (`cistern_pads.gd`): small caps in companies on every pool, riding the tide, sliding aside for a swimmer. The large ones that bear weight are `CisternRaft`.
- **Puddles** (`cistern_puddle.gd`) in the real hollows of the floor, some with the drip that fills them.
- **Lamps**: the thread patches light the rock by few, large lamps (`cistern_threads.gd`), and the player's camera sees 140 m (the furthest sight is 88 m): both are for the card, which sorts lamps by depth in steps of a 32nd of that length.
- **Life** (`cistern_drift.gd`): bells in the air over the pools, fry in the water, moths round Vance's lamps. All harmless, small, and shy of the player.

Hand-placed groups are in `groves.py`. In the laboratory they follow her day: boots off at the door, books, a table laid for two (one cup used daily), the desk, plants and microscope, threads combed out on a rail, the listening horn, the bed under its canopy. The shore of the lake is left empty on purpose: nothing competes with what lies on its other side. `AVOID` in `reef.py` keeps the puzzle rooms, their doors and Vance's corner clear.

## Fights

| Space | Who | Shape |
|---|---|---|
| Lower shore | skitters, hosts, 3 waves | shallow ring round a pillar; mouths on both sides, climb out by the balcony steps |
| Second lock | 3 dormant hosts, 2 skitters | wakes to feet; fight from the ledge, or arc the water |
| Threads | 2 spitters | crossfire over the void; each hole is cover from the other |
| Nave and loft | 1 stalker each | wind for cover every 36 s, ribs for hiding, flares to draw them off |
| Terrace | 1 warden, then 2 waves | arrive quietly; 14 s after settling the waves come, and the warden hates them more than you |
| Rib stair | 1 warden, old: 65 % health | it spends half its round at the lower window: go by behind it, go by the windows, or fight it at the stair's foot, round the stone. Legs from the front, anything while it is dazed |
| Black lake | 74 s stand | five small waves come for you; far more only run past. It ends by itself. It begins only for somebody who goes on to the water and looks out over it for a moment (`gaze` of `cistern_flag.gd`), or stays within a few steps of it for ten seconds, wherever they look (`stay`): the mouth of the passage and the back of the shore are free to come and go |

From the head of the rib stair to the lake there is no fight: the gallery, the cards and Vance are quiet, and so is the camp.

Stalkers and wardens keep their own ground: they hear nothing outside it and give up on whoever leaves it. The camp is
always safe from the terrace's warden. Those that come in waves do the opposite: whoever loses you comes looking again
(`cistern_ground.gd`).

Entering a new place is quiet: silence or calm music, no attackers in view for the first seconds.

## Tests

`test/walk.gd` tries each way with swimming, tides and the grapple; `test/run.gd` has a bot play from the wreck to the exit by the
choir with keys and mouse (`calm=1` cannot be hurt; `from=`, `to=`, `skill=`, `seed=`).

`test/hands.gd way=choir|stair|threads calm=1` goes from the wreck to the exit with keys and mouse only: it never moves the player, sets a flag or a tide, and ends with BLOCK
where it cannot go on. It logs every place it was held up (STICK) and every climb. `way=perches` and `way=sides` try the rings past the terrace, the low door and the lance shelf.
`way=touch` is the exception: it is put down near each thing, then walks up and does by hand what no way passes: the choir door's rivets, the tide locks, the humming pipe, the two reels.
`way=dry dry=1` ends a spitter on the terrace with the spanner alone. `at=x,y,z goal=x,y,z` holds forward from a spot in twelve directions, to tell a trap from a clumsy walker.
`way=lock out=0..5` measures how long it takes to get out of the drowned stair's two locks from three places at eight states of the tide. The first lock can be left
at any tide by a rock stair on the shore side (at most 5 s); up to the far ledge it takes the raft and high water. The second lock is left on the water, at most half a minute's wait.
A raft lets whoever is under it come up through it, so that the falling tide cannot press a swimmer into the bed.
Below its edge a collar that only players feel keeps a swimmer beside it, where Jump finds the rim. `test/rafts.gd` swims at every raft from eight sides
at three states of the tide, `test/pair_rafts.gd` does it with a guest.

## Secrets, easiest first

1. **Above high water**: a hollow in the bell wall you can only float up to at high tide, or grapple to.
2. **The low door**: under the balcony in the dip, open for a few seconds at low tide.
3. **Inside the light**: a spire stands inside the waterfall. The grapple takes hold of something in there.
4. **A fifth below**: a windy pipe behind the loft. Strike the fork (or anything) by its mouth and it answers.
5. **Facing the wall**: dive the upper pool at low tide. The word cards hang there, turned round.

## Keepsakes and puzzles

**Kit's kite** (`keep_kite`) came down the fall and lodged on the spire inside the light; its tail of bows can be made out
from the shore. **The photograph of the crew** (`keep_photo`) stands where Vance first slept, behind the low door.
Two quiet puzzles (docs/PUZZLES.md) have their places through `puzzle()`. `cards`, on the main route, opens off the north of
the laboratory. Vance's own corner is walled off by rock but for one opening, hung close with threads (`cistern_veil.gd`):
when the cards are read the threads draw up, so her words are understood just before she is found. `locks`, optional, lies
behind her boat camp, past the stove. A boarded gangway (`props.gangway`) runs from each door down to the cave floor, over the gap `L.puzzle` leaves at the threshold; the walk part `sills` measures it.
For whoever walked past an earlier listening post, the laboratory has copies: two reels and two strips of shapes on the crate by the
card room's door (`cistern_copy.gd`). Hearing one sets the same flag as the post (`phrase_hello`, `phrase_here`). They name no word.

## Staging

`cs_lab`: she sits with her back to the opening, so her hair and the lit hand come first, then the hand close, and only then her
face, half warm from one low lamp and half cool from the wall; then what she listened to, and the wall by itself. Her model is
`res://models/people/vance.glb` as soon as it exists, else the kit's `vance_body` (`cistern_vance.gd`). `lab_07` plays from the wall as a positional
sound with no radio on it. Striking the fork parts the membrane. `cs_eye`: black water; a slit; then the lids open over
five seconds and nine seconds pass before the first word. She blinks once, slowly, and the title stands in the dark of it. Then she breathes out: a drawn-in hush, then the air
of the whole cavern goes up, with stones, caps, spray and Marlow, into white, and the level ends (Topside is next). 24 m globe radius, some 27 m between the lids. If
`models/setpieces/eye.glb` arrives with an `open` clip it is used instead of the built Eye.

## Every text a player reads

**Places:** Lower Pool. The Drowned Stair. The Choir. Middle Pool. Vance's Camp. Upper Pool. The Laboratory.
(The wreck, dip, passage and lake show none.)

**Objectives:** Find a way up from the water. Climb to Vance's laboratory above the Middle Pool. Take Vance's tuning fork. Strike
the fork at the wall. Read Vance's word cards. Go through the threads. Follow the passage. Stay alive (the last stand).

**Prompts and items:** Strike the tuning fork (twice: the wall, the pipe). Play the reel from Station Nine.
Play the reel from the Workings. Tuning fork (item).
Kit's kite, Photograph of the crew (keepsakes).

**Secrets:** The low door. Above high water. Inside the light. A fifth below. Facing the wall.

**Title card, after the Eye:** LEVIATHAN

**Notes**

- *Lift Nine: load notice.* MAXIMUM LOAD: 12 PERSONS OR 1 CART. / If the lift stops between levels, remain calm and
  remain seated. / There are no seats. A request has been submitted.
- *Vance, on damp paper* (secret 2). Slept here. Woke with the water at my chin and the door under it. / Eighteen
  seconds up, eighteen down. I have been to longer meetings, but none I minded so much. / Move the bed.
- *Pencil on slate* (secret 1). HIGH WATER (four times) / The same line every time, to the width of the pencil. The sea
  outside has never once been this tidy.
- *Vance, under a lamp* (ringed pillar). Broken pillar, middle pool. Cleaned the face with a wire brush. / Rings. Pale,
  dark, pale, dark, a thumbnail to the pair. I stopped counting at nine hundred. / Asked Dunmore what kind of stone has
  rings. He said the expensive kind.
- *Rules of the house* (camp). 1. Low water, go by the floor. High water, go by the wall. / 2. When the air stops, so do
  you. The tall ones hunt by ear. / 3. Keep clear of the pale ones. They are tidying. / 4. Wash
  the cup.
- *Equipment slip* (arc lance). ISSUED: 1 arc lance, 1 mask / TO: Dr I. Vance / REASON: Barnacles / Pencilled
  underneath: There are no barnacles. The spark jumps four metres from one thing to the
  next. Eight if the first thing is wet.
- *Vance, with a tuning fork* (secret 4). The fork says A. / The pipe says D. A fifth below, every time. / Wind through a
  hole, naturally. It waits until I've finished.
- *Vance, on the floor* (secret 5). I have hung the cards facing the wall. / I was halfway back up before it struck me
  which of us that was for.

**Lettering in the pictures** (drawn by `pictures.py`): cards HELLO, HERE, PLEASE, YES, NO, LIGHT, WATER, SLEEP, SORRY. Chart:
STATION NINE, 40 KM, NIGHTS, IT STOPS. WHY?, HERE. Rings: PILLAR, MIDDLE POOL. RINGS. ONE A YEAR? STOPPED AT 900. STONE?
Hand: IT COMES TO MY HAND. Pale one: THEY ONLY TIDY UP. Graph: WATER, AIR, SECONDS, NOT A TIDE THEN.
Copies of the listening posts, shapes only: STATION NINE, LANDING. THE WORKINGS, GALLERY. Crew photograph: STATION NINE. ALL 41 OF US.
