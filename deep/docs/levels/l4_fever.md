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
3. **The nursery:** egg chamber in near darkness, flares and arc lance, stalker pair.
As each node dies its lamp tissue clears from amber to blue, the music opens out and shortcuts heal open.
Halden's rig is heard and felt drilling nearer through the level (`d4_rig`): its pipes and cables pierce the walls, with
cheerful signs still attached. Finale: a running fight along the rig's bore tunnel as it carves ahead of you.

**Direct lines:** d4_breath, d4_brood, d4_rig.

# Design

## Map

North is -Z. The breathing hall stands at the origin; angles are compass degrees round it. Plans drawn from the real
geometry: `l4_fever_hall.png`, `_gallery`, `_under`, `_canal`, `_garden_high`, `_bore` in this folder.

```
                          BORE  (0,0,-54) ... (0,-7,-236)  -> level 5
                            |            \ wardens' way (escort alive)
      NURSERY  (-30,-15,-70)|gate N
        |   \   \           |                 BASIN (29,-7,-57) <- pipes / fine <- VALVE (90,-7,-71)
        |    \   \__ramp__ HALL ___valve____/                                      |  rapids / slow (veil)
      GARDENS (-62,-1,4)__floor + gallery__  HALL (r 33) ___ DOCK (51,-3,10) -> canal
        |  up 27 m, slide back to gallery SW   |   \__ RELAY, safe room (34,0,20)
      hidden cell                            balcony S (0,9.5,27)
                                               |
                                             COURT (0,9.5,71)   <- duct <- WAKE (-13,13.4,124)
```

Three ways join any two parts: hall floor, gallery (9.5 m up, broken by four wind gaps) and the under-passage from the
foot of the windpipe (nursery, hall floor). The gardens and nursery are joined directly, so the west half is a loop, and
the canal is a one-way ride which ends back at the hall when its node is cured.

## Order of play

| # | Space | Mood | What happens |
| --- | --- | --- | --- |
| 1 | Wake, duct | held breath | Quiet. First rose light, first slow swelling of a wall. |
| 2 | Court | awe | Four wardens in niches round the player. `cs_warden`. Two come along. |
| 3 | Balcony | the reveal | Whole hall in view: lit lobes, windpipe, the scabbed gate N with three amber lamps, the three ways. First breath. |
| 4 | Hall floor | first fight | Skitters off the walls, two spitters on the gallery. The wardens show what they are for. |
| 5 | Three nodes | any order | See below. Relay room between them for bench, save and the bad news. |
| 6 | Hall again | hold | All three lamps blue: the gate begins to relax, and the brood comes in from everywhere. Hold with the wardens. |
| 7 | Bore | fury | Follow the rig down its own wound. |

## The breath (hall and gardens)

27 s: 9 s in, 4.5 s still, 9 s out, 4.5 s still. The lamps swell and the sheets lean before the wind arrives.
* **In:** air rises from the windpipe pit as a column that lifts a player to gallery height, and runs clockwise along the gallery.
* **Out:** anticlockwise along the gallery, and down the pit (soft landing to the under-passage).
* Gallery gaps are 10 m: too far for a sprint jump (5.5 m), easy with the wind behind you, still possible by dash plus
  grapple in still air. Skitters on walls are blown off by the first gust.
* The gardens have their own column on the same clock, from the floor to the high shelf.

## The nodes

A node is closed until its **feeders** (three or four amber bulbs in the arena, visible from the way in) are shot. Then it
opens and is burnt by holding interact. Any weapon breaks a feeder, so ammunition cannot lock the player out (a melee
swing counts). When it burns: the front of healing runs outward from it across walls and sheets, lamps go amber to blue,
enemies near are staggered, the fight ends, the music opens out and a way home opens.

1. **Gardens.** Vertical. Petal stair up the wall with three breaks: a jump, a grapple, the updraught. Cover is the stem of
   each petal; height belongs to the spitters first and to the player afterwards. Feeders at four heights. Home: slide to the gallery.
2. **Canal.** Ride a clot; it is steered by standing on the side you want. Fork 1: *rapids* (fast, brood on the banks) or
   *slow water* (quiet, a veil with a secret). Great valve: wait for the beat among wall-crawlers. Fork 2: *Halden's
   pipes* (steam, a supply cage) or the *fine vessel* (close, dark, sick). Both reach the choked basin: a fight round three
   banks and moving clots. Home: the healed valve to the hall.
3. **Nursery.** Near dark. Pillars, eggs that hatch at noise, a pair of stalkers. Flares in the ramp. Feeders glow faintly
   and are the only light, so every one you shoot costs you light. Home: up the windpipe or across to the gardens.

## Finale

The rig is always ahead, its lamps and sparks the brightest thing in the tunnel. Vessels it has cut spill brood behind
and beside the player. Three stretches of 60 m, each with one idea: (1) run and shoot, wardens beside you; (2) steam from
torn lines, cross on the lull; (3) the wound closes behind: keep moving. If a warden still lives at the last stretch it
opens the side way at (-8,-6.6,-204).

## Secrets, plain to subtle

1. A shelf in the hall reached only by a wind jump, visible from the balcony.
2. The veil in the slow water, which moves with someone's breath behind it.
3. A garden cell that opens only once the garden is cured.
4. The crack at the back of the nursery, found by a draught of spores.
5. The niche halfway down the windpipe, passed at speed by everyone who takes the jump.
6. A side vessel in the bore with Halden's last memo.

## Flags

Set here and meant for level 5: `warden_truce`; `l4_escort` (a warden alive at the way out).
Inside the level: `l4_garden`, `l4_canal`, `l4_nursery`, `l4_gate`.

## Draft text, for the copy editor

Everything a player can read on this level, except the lines in `core/script.json`. All first drafts.

**Places** (`play.py`): The Breathing Hall, Relay Four, The Hanging Gardens, The Nursery, The Canal, The Choked Basin, The Wound.

**Objectives** (`play.py`, `l4_fever.gd`, `fever_node.gd`): Three amber lamps hold the gate shut; The gate is letting go; Shoot the feeders, then burn the node; Ride a clot. Lean to steer; Follow the rig; The wardens are coming too; Hold until the gate lets go; %d feeder%s left; Burn out the node; Two amber lamps left; One amber lamp left; Back to the hall. The gate is waking.

**Prompt** (`fever_node.gd`): Burn it out.

**Secrets**: Carried, The Small Ones, Went Down the Wrong Way, What the Garden Kept, Not Hers, Behind the Breath, Thanked for Their Patience.

**Signs** (`signs.py`; pictures, so run it again after a change):

* `f_touch`: PLEASE DO NOT TOUCH THE PRODUCT / It may touch back. / Gloves are in the blue bin.
* `f_warm`: GROWTH AREA / We are growing! So is this. / Report anything new to Relay 4.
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

  > The amber was never hers.
  > 
  > It was asleep in the first core we took, a seed in a scab, and we drilled straight through the scab. Everything it has grown since, it has grown along our holes.
  > 
  > So there is a root, and it is where the drill is. Take that out and I believe she can do the rest. I have watched her close a wound the size of a church.
  > 
  > I. Vance

* *Halden Deep staff bulletin, not for circulation*

  > The new rig needs nobody aboard. That was rather the point of it.
  > 
  > It will carry on to the bottom whatever happens on the surface, and the bottom is where the value is.
  > 
  > Staff on Station Nine are thanked for their patience. There is no need to tell them.
