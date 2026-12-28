# Level 4: The Fever (`l4_fever`)

**Feeling.** Wonder and guilt, then fury. No more pretending: this is the inside of a living thing, and it is sick.
Healthy tissue is rose, ivory and blue light; infected tissue is purple-black, amber-crusted and hot. **Landmark:** the
breathing hall, a cathedral of translucent lung vaults that swell and settle.

**Set-up.** The wardens come. `cs_warden`: Marlow strikes the fork, one bows. Flag `warden_truce`. From here one or two
wardens fight alongside the player and hold a line the player could not hold alone; the brood is far more numerous.
Protecting them matters: a surviving escort opens an extra way into level 5 and is remembered in the ending.

**Flow.** Hub: the breathing hall. Every 27 seconds a breath makes a wind that pushes, lifts and carries: long jumps with the
wind, updraughts to grapple from, skitters blown off the walls. Three infected nodes to burn out, any order, each a big
mixed fight with a different idea:
1. **The hanging gardens:** vertical, spitters above, grapple movement.
2. **The canal:** a vein ride on a drifting clot through rapids and side channels with choices of branch.
3. **The nursery:** egg chamber in near darkness. (Now healed by the quiet puzzle `rhythm`, not by a fight: see below.)
As each node dies its lamp tissue clears from amber to blue, the music opens out and shortcuts heal open.
Halden's rig is heard and felt drilling nearer through the level (`d4_rig`): its pipes and cables pierce the walls, with
cheerful signs still attached. Finale: a running fight along the rig's bore tunnel as it carves ahead of you.

**Direct lines:** d4_breath, d4_brood, d4_rig.

# Design

## Map

North is -Z. The breathing hall stands at the origin; angles are compass degrees round it. Plans drawn from the real
geometry: `l4_fever_hall.png`, `_gallery`, `_under`, `_canal`, `_garden_high`, `_bore` in this folder.

```
                          BORE  (0,0,-54) ... (0,-7,-227) -> a TEAR in the wall -> the Garden (level 5)
                            |            \ wardens' way (escort alive)
      NURSERY  (-30,-15,-70)|gate N
        |   \   \           |                 BASIN (29,-7,-57) <- pipes / fine <- VALVE (90,-7,-71)
        |    \   \__ramp__ HALL ___valve____/                                      |  rapids / slow (veil)
      GARDENS (-62,-1,4)__floor + gallery__  HALL (r 33) ___ DOCK (51,-3,10) -> canal
       (nerve room (-41,-14,-90), quiet, off the nursery)          \
        |  up 27 m, slide back to gallery SW   |   \__ RELAY, safe room (34,0,20)
      hidden cell                            balcony S (0,9.5,27)
                                               |
                                             COURT (0,9.5,71)   <- duct <- foot of the BLOWHOLE (-13,13.4,124); rope from a ledge at y 25
```

Three ways join any two parts: hall floor, gallery (9.5 m up, broken by four wind gaps) and the under-passage from the
foot of the windpipe (nursery, hall floor). The gardens and nursery are joined directly, so the west half is a loop, and
the canal is a one-way ride which ends back at the hall when its node is cured.

## Order of play

| # | Space | Mood | What happens |
| --- | --- | --- | --- |
| 1 | Blowhole, duct | held breath | A ledge, a rope down from the daylight of Topside, Biscuit along. The first look runs across the shaft and down a red throat to the blue light of the court. Quiet. First rose light, first slow swelling of a wall. |
| 2 | Court | awe | Four wardens in niches round the player. `cs_warden`: Biscuit earns the truce (`BiscuitMark` stands at Marlow's feet for the companion). Two come along. |
| 3 | Balcony | the reveal | Whole hall in view: lit lobes, windpipe, the scabbed gate N with three amber lamps, the three ways. First breath. |
| 4 | Hall floor | first fight | Skitters off the walls, two spitters on the gallery. The wardens show what they are for. |
| 5 | Two nodes and a nerve | any order | See below. Relay room between them for bench, save and the bad news; doors to the hall and to the dock. |
| 6 | Hall again | hold | All three lamps blue: the gate begins to relax, and the brood comes in from everywhere. Hold with the wardens. |
| 7 | Bore | fury | Follow the rig down its own wound. |

## The breath (hall and gardens)

27 s: 9 s in, 4.5 s still, 9 s out, 4.5 s still. The lamps swell and the sheets lean before the wind arrives.
* **In:** air rises from the windpipe pit as a column that lifts a player to gallery height, and runs clockwise along the gallery.
* **Out:** anticlockwise along the gallery, and down the pit (soft landing to the under-passage).
* Gallery gaps are 10 m: too far for a sprint jump (5.5 m), easy with the wind behind you, still possible by dash plus
  grapple in still air. Skitters on walls are blown off by the first gust.
* The gardens have their own column on the same clock, from the floor to the high shelf.

## The last few of a fight

Once nobody else is coming, the last three or fewer come for the player (`_call_the_last` in l4_fever.gd), in every fight that can be left behind. Whoever is out of sight and comes no nearer for 10 s is let in
again by the nearest floor entrance nobody is looking at; the third time it is given up. If the player has left, it lets go after 15 s. Standing at an edge and looking down does not count as coming (spitters excepted). A fight in which nobody has taken part for 10 s is treated the same, whoever is left, but lets them in one at a time. Without this a guard on a petal or on the gallery kept a fight, and its music, going
for minutes. In the garden, spitters come in on the floor and the first shelf; in the fight on top, only there. The walk test prints for each fight how long one of the last few was idle and out of sight.

## The nodes

A node is closed until its **feeders** (three or four amber bulbs in the arena, visible from the way in) are shot. Then it
opens and is burnt by holding interact. Any weapon breaks a feeder, so ammunition cannot lock the player out (a melee
swing counts). When it burns: the front of healing runs outward from it across walls and sheets, lamps go amber to blue,
enemies near are staggered, the fight ends, the music opens out and a way home opens.

1. **Gardens.** Vertical. Petal stair up the wall with three breaks: a jump, a grapple, the updraught. Cover is the stem of
   each petal; height belongs to the spitters first and to the player afterwards. Feeders at four heights. A great root leads round to the foot of the stair
   and runs up every climb as a banister; only the gaps are open. Home: slide to the gallery.
2. **Canal.** Ride a clot; it is steered by standing on the side you want. Fork 1: *rapids* (fast, brood on the banks) or
   *slow water* (quiet, a veil with a secret). Great valve: wait for the beat among wall-crawlers. Fork 2: *Halden's
   pipes* (steam, a supply cage) or the *fine vessel* (close, dark, sick). Both reach the choked basin: a fight round three
   banks and moving clots. Home: the healed valve to the hall.
3. **Nursery.** The deliberate quiet place. No enemies come down here and none can be heard. Eggs that never hatch, pillars, webs, and at
   the far end the only yellow lamp: the puzzle `rhythm`, a frightened nerve cluster to be soothed. One of the three is healed by kindness, not
   fire. `puzzle_rhythm` sets `l4_nursery` and the cure runs outward from the room. Home: up the windpipe or across to the gardens.

## Finale

The rig is always ahead, its lamps and sparks the brightest thing in the tunnel. Vessels it has cut spill brood behind
and beside the player. Three stretches of 60 m, each with one idea: (1) run and shoot, wardens beside you; (2) steam from
torn lines, cross on the lull; (3) the wound closes behind: keep moving. If a warden still lives at the last stretch it
opens the side way at (-8,-6.6,-204), which rejoins beside the way out.

Three rings of the bore shut once everybody is past them. Whoever of a fight is still behind one no longer counts.
Nobody is kept from going back: a ring that has shut parts again for whoever comes up to it, and shuts once everybody is well past it.

**The end.** The last ring shuts behind the rig, and the light comes from the side: the bore has torn into something that was never sick. Torn
lips, rags of coloured skin, and a warm draught of gold, coral, sea-green and violet, all the colours the level has withheld. The player walks
out through the tear on to the edge of the Garden (`garden.md`) and the level ends there.

## What covers the ground (docs/DRESSING.md)

`ground.py`. Growth: ridges of cartilage and dark vessels that run out from the middle of each space and fork, horns with skin between them round
openings (cover), gutters of moving blood to the windpipe, cilia that lean with the breath, plum-coloured fingers, cups on the walls, guys from lobes to
floor, new skin and cut vessels in the bore. The sick kinds are black-violet with amber tips and turn healthy when the cure passes. **Tended wounds**:
a cut closed with threads of cartilage and packed with blue lamps, wherever Halden's works meet a place wardens can reach. **People:** a repair gang
under Line 4, the product being bottled, a tea break on a lung, a cart that somebody ran from, half-mended pumps and a bed in the bore.

**Rebuild it only if you must:** the stored build data is older than the growth in the game, so even `build.sh l4_fever dress` puts every small growth (cilia, villi, eggs, cups) in a new place.
On 28 December the `Scatter_*` nodes of the old `geo.scn` were therefore put back after the build; whoever builds again has to do the same, or look at the whole level anew.
Do not delete its `rests.json` to mend again: some of the sideways moves in it were made by hand.

## What holds everything up (docs/FLOATING.md)

The scan finds nothing; `mended` is set. What to know before adding things:

* Lamp clusters hang on threads rooted in the roof or in the nearest airway: `cluster(m, cords, W, top, …)` in membranes.py. `Walls.ray` finds the skin, `into(hit)` goes under it. Threads are meshes named `…Cords`,
  and the scan wants both their ends held.
* `P.hook(name, at)` in play.py makes a grapple ring and the tendon it hangs on.
* The rhythm puzzle's room has no outside, and the passage opens the rock wider than its door: `door_skin` in dress.py grows the wall round the frame. It has no collision; the room's own wall stops you.
* Pickups in the bore are `BoreFind0…9`. They were called `Bore…` like its fights, Godot renamed them, and `rests.json` set them down in each other's places. A name must be used once in a level.
* Exceptions, with their reasons, are in `afloat.json`: the rope down from the surface, and the ribs, threads and nerves of the rhythm puzzle.

## Played by the bot (25 December)

`tools/run.sh headless --fixed-fps 60 --script res://levels/l4_fever/playtest.gd -- walk trace=1 lean=1 [mortal=1] [seed=2]`: from the start to the exit.
Other tests of the same script: `things`, `gap` and `snag` (below), `pickups` (a way on foot to everything that can be picked up), `stair` (the garden from floor to top, seven ways),
`nerve` (in and out of the puzzle room), `siege` (a save in the middle of the siege), `ride`, `updraught`, `gaps`.

### Is anything done for the bot?

In the walks further down the script made the puzzle's moves, turned the view for jumps, feeders and nodes, changed guns at the feeders, and could break a feeder
or move the bot when it was stuck. `walk hands=1 lean=1 retry=1` does none of that: view by mouse, guns by number key, the puzzle by presses of E, and where
the script would have helped it prints BLOCK and ends. Seed 1, calm: start to exit in 879 s, no block. One climb used (out of the blood in the basin), none refused.

`things`: all 63 pickups and 6 logs can be taken by hand from the floor beside them. It does not show that every secret place can be got to.
`gap`: the jump in the gardens from ten places. `snag snag=x,y,z,x,y,z`: walk from one place towards another with the key held, and say what stops it.

### Is there enough ammunition?

`lean=1`: the bot gets nothing from the script. It starts with 36 rivets, 6 shells and 1 injector (an estimate of what is left after Topside) and picks up what
lies within 12 m, or within 30 m when it has fewer than 12 rivets and nothing hunts it. It cannot be hurt. Both walks reached the exit, were never moved by
the script and never ran dry.

What was left at the end of each fight, as a share of what the bot held at its start and picked up in it (a shell counts as 5 rivets). In brackets: what still lay within 30 m, in rivets.

| Fight | Seed 1 (929 s) | Seed 2 (850 s) |
| --- | --- | --- |
| Welcome | 69% (64) | 94% (118) |
| Garden | 61% (63) | 29% (93) |
| Garden, after the node | 100% (60) | 94% (33) |
| Great valve | 83% (216) | 71% (228) |
| Basin | 55% (186) | 66% (252) |
| Basin, after the node | 71% (159) | 93% (119) |
| Siege | 38% (228) | 50% (146) |
| Bore 1 | 84% (103) | 82% (100) |
| Bore 2 | 88% (90) | 74% (73) |

The siege's own supplies appear in the hall once all three areas are healed. If a player has nothing left at all, a shut node throws out 14 rivets now and then.

### Can it be survived?

`lean=1 mortal=1 retry=1`: Standard difficulty, no help with ammunition, and after a death the bot tries again from its last save as the game does.

| Walk | Exit | Time | Deaths | Restarted at |
| --- | --- | --- | --- | --- |
| Seed 1 | yes | 1199 s | 3: canal before the basin, basin, bore 2 | DockSave twice, BoreSave |
| Seed 2 | yes | 1224 s | 1: basin | DockSave |

The script helped twice in seed 1 (feeders) and once in seed 2 (put on its spot), never in a fight.

`at=<save>`: the bot comes to that save with 10 health, 3 rivets and nothing else, and starts again from it. Tried at HallFloor, GardenDoor, DockSave, Solved,
BoreMouth, BoreSave and BoreSave2: none is a trap. BoreSave2 was the hardest, so it now gives 100 health instead of 60 (the walks above are from before that);
since then both seeds get past the last fight from it at the first try, without winning it.

Frame time, High at 1440p, over the level's views without fights, before staging was merged in: mean 5.1 ms, worst 6.1 ms.

## Secrets, plain to subtle

1. A shelf in the hall reached only by a wind jump, visible from the balcony.
2. The veil in the slow water, which moves with someone's breath behind it.
3. A garden cell that opens only once the garden is cured.
4. The crack at the back of the nursery, found by a draught of spores.
5. The niche halfway down the windpipe, passed at speed by everyone who takes the jump.
6. A side vessel in the bore with Halden's last memo.

## Flags

Set here and meant for later levels: `warden_truce`; `l4_escort` (a warden alive at the way out).
Inside the level: `l4_hub`, `l4_garden`, `l4_canal`, `puzzle_rhythm` -> `l4_nursery`, `l4_lamps` (all three healed, player in the hall), `l4_gate`, `l4_bore`, `l4_side`.

## Texts

Everything a player can read on this level, except the lines in `core/script.json`. Read by the copy editor on 24 December 2026.

**Places** (`play.py`): The Breathing Hall, Relay Four, The Hanging Gardens, The Nursery, The Canal, The Choked Basin, The Wound.

**Objectives** (`layout.py`, `play.py`, `l4_fever.gd`, `fever_node.gd`): Go down the rope and follow the beat; Heal the gardens, nursery and canal. Watch the lamps above the gate; Go through the gate; Shoot the feeders, then burn the node; Go quietly. Something here is frightened; Ride a clot. Lean to steer; Follow the rig; Go past the wardens into the hall; Defend the hall until the gate opens; Break %d more feeder%s; Burn out the node; Heal two more areas. Two lamps are still amber; Heal the last area. One lamp is still amber; Return to the Breathing Hall. Coming back to a place that is not healed yet says its objective again.

**Saves besides the checkpoints:** after each healed place, and at HallFloor just before the hall is attacked (`keep_progress`).

**Prompt** (`fever_node.gd`): Burn out the node.

**Secrets**: Carried, The Small Ones, Went Down the Wrong Way, What the Garden Kept, The First Core, Behind the Breath, Thanked for Their Patience.

**Name plate** (`names.py`): RELAY FOUR, outside its door. None in the living parts.

**Signs** (`signs.py`; pictures, so run it again after a change):

* `f_touch`: PLEASE DO NOT TOUCH THE PRODUCT / It may touch back. / Gloves are in the blue bin.
* `f_warm`: GROWTH AREA / We are growing! So is this. / Report anything new to Relay Four.
* `f_line`: LINE 4 / Warm. Sticky. Valuable. / Not for drinking, Petrie.
* `f_bleed`: BLEEDING? SAY SO! / Yours: see the first-aid tin. / The wall's: see your foreman.
* `f_face`: DRILL FACE  >>> / 1,100 m done. Nearly at the good part! / Hard hats beyond this point.
* `f_noise`: WHAT NOISE? / Regular knocking is normal. / Irregular knocking is not. Run.
* `f_rig`: UNATTENDED MACHINE / It knows the way. / Stand behind it. Well behind it.

**Logs** (`play.py`, TEXT):

* *Telex, head office to Relay Four*

  > RE YOUR QUERY OF THE 9TH.
  > 
  > PLEASE STOP ASKING WHO IS KNOCKING. THE CORRECT WORD IS WHAT.
  > 
  > CONTINUE DRILLING.
  > 
  > HEAD OFFICE

* *Site survey, first page*

  > Prepared for Halden Deep before Station Nine was built.
  > 
  > Density: as sea water.
  > Temperature at depth: 37 degrees, summer and winter.
  > Interval between tremors: nine seconds.
  > Position: see attached. Then see attached again a week later.
  > 
  > Our advice is not to dig.
  > 
  > (Stamped across the page: SITE APPROVED)

* *Scratched inside a ration tin*

  > Day 6 in here. The sick wall shut behind me. The clean wall hasn't.
  > 
  > Put my cut hand on it to sleep. Woke up and the cut was gone.
  > 
  > She mends whatever she is allowed to. Tell the doctor she was right.
  > 
  > Petrie

* *Line 4 day book*

  > Mon  2,000 litres
  > Tue  2,000 litres
  > Wed  1,400. Pressure dropping.
  > Thu  Turned the pump up as instructed.
  > Fri  900. It has gone a funny colour.
  > Sat  Turned the pump up as instructed.
  > Sun  Nothing. Then a lot of something else.

* *Pinned under a stone, in Vance's hand*

  > Red amber is her blood, clotted hard enough to blunt a drill.
  > 
  > The infection came in through our boreholes. It leads back to the drill.
  > 
  > Pull the drill out and I think she can do the rest. I've seen her close a wound the size of a church.
  > 
  > I. Vance

* *Halden Deep staff bulletin, not for circulation*

  > The new rig needs nobody aboard. That was rather the point of it.
  > 
  > It will carry on to the bottom whatever happens on the surface, and the bottom is where the value is.
  > 
  > Staff on Station Nine are thanked for their patience. There is no need to tell them.
