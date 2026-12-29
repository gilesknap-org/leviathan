# Two-player puzzles

**Contains the whole story, spoilers included.** Read [COOP.md](COOP.md) first. This file is for the people who build the levels: what each puzzle
is, where it goes, which solo gate it replaces, and which ready-made pieces it needs. The pieces are in `deep/game/coop/puzzles/`; a playable grey
version of the ten marked **▶** is the level `coop_test`. How to place the pieces is at the end.

## What makes one of these good

A puzzle is kept only if it passes all five. Most first ideas failed the first or the second; the failures are listed at the end so nobody builds them by accident.

1. **Neither can do it, and each knows why.** One player lacks a *fact*, a *place* or a *tool* the other has. Never merely a second pair of feet.
2. **There is a sentence.** Somebody has to say something that is not "now": "down a bit, there is a lever left of you", "I can't see it, what shape is it?"
3. **There is a moment.** One idea, found by the players, that makes a silly situation simple. It is written in bold in every entry.
4. **The roles change hands** inside the puzzle, so the one who worked last time watches this time.
5. **Going wrong is a joke, not a sentence.** Five to fifteen seconds. Nothing can be lost, used up or shut behind you.

## The thread through the game

| Level | The new idea | Combined with | The pair can now |
| --- | --- | --- | --- |
| Station Nine | **The Line**: brace, hang, haul, swing; current runs along it | facts split between two rooms | hold each other |
| Halden Heights | Your partner *is* the machine (rudder, course, brake) | facing opposite ways | drive each other |
| The Workings | **Weight**: you weigh what hangs from you | the Line, current | use each other as a load |
| The Cisterns | **Time**: her tide, and what only one can hear or light | rafts, the Line | wait well, and move on a word |
| Topside | The Line outdoors, in the wind | swinging, hauling | trust a long rope |
| The Fever | **The forks**: high tightens, low relaxes, both together carry | alternation, breath | play her |
| The Garden | The same, with nothing to lose | listening | play *with* her |
| The Engine | Everything, in step | weight, line, forks, beat | finish it |

Every level also has one **two-hander**: a heavy door with two handles that both must heave. It is punctuation, not a puzzle. It marks the end of a co-op stretch, makes sure both
are through, and gives them a reason to look at each other. It doubles as the loading and checkpoint point.

---

# The tools

## The Line

A steel line on each suit's winch, sharing one drum. The same button as the grapple, because it is the same winch.

| | Mouse and keyboard | Controller (Halo) | What it does |
| --- | --- | --- | --- |
| **Clip** | tap C or middle mouse | tap RB | Fires at the ring or the partner in the bracket, up to 14 m. |
| **Unclip** | tap again, nothing in the bracket | same | Lets go, from either end. While anybody hangs on it, it takes two taps within 0.4 s, so that nobody is dropped by accident. It is back on the drum in a moment, however it was strung. |
| **Brace** | crouch, on the ground | left stick click | Feet planted. You cannot be pulled over. Whoever is crouched is braced: stand up, or jump, to walk again. |
| **Haul, pay out** | braced: S and W | braced: stick back, forward | Lean back to bring them up, forward to let them down. |
| **Climb, slip** | hanging: hold C, hold crouch | hanging: hold RB, hold left stick | Move yourself up or down the line. |
| **Swing** | move | left stick | You lean; the line does the rest. |
| **Get off** | jump | A | Leaps off with your speed, and unclips. |

**Rules a player can learn by feel, and never needs to be told**

- **It behaves like a seat belt.** Walking about, it pays out and takes in by itself and is never in the way, up to 24 m of drum. Drop more than a step and it catches. Brace, and it is locked.
- **It bends round what it touches.** Over a ledge, the ledge is the pivot. Round a pillar, the pillar takes most of the load.
- **An unbraced partner is towed.** Fall while they are looking the other way and they are dragged towards the edge at a walk, boots squealing, until they brace or dig in at the lip.
- **An anchor ring** (square plate, amber) holds an end. Put your end there and walk away: your partner is now held by the wall.
- **A running ring** (round wheel, teal) lets the line pass through: you hold the drum, your partner hangs from the ceiling.
- **It carries current** from a live socket to whoever or whatever is at the other end, as long as no part of it is in water.
- **Charging things trip on it.** A taut line at shin height, between two people, two rings or a person and a ring.

**What it feels like.** The bracket closes on what will be caught and says how far; too far or behind something, it stays open and grey. The gauge by the reticle shows line out, load and a boot
when the partner is braced. Slack hangs in a curve; taut it straightens, hums higher with load and thrums through the pad: a tick for each clip, a light buzz with the load, a knock when it catches somebody.
The view leans a little towards the pull, unless reduced motion is on.

**Not used against them:** no friendly tripping, no strangling corners, no line-length sums. If they are near enough to throw, it is long enough.

## The two forks

Iri Vance's tuning fork had a twin, a fifth below. Each player carries one. **High tightens** living tissue: a bridge stiffens, a valve closes. **Low relaxes** it: a valve opens, a lid falls flat.

- **Strike:** the spanner button, when a *listening frill* is in the bracket (within 7 m). With anything hostile within 3 m the same button is still the spanner.
- The tissue holds the note for **4 seconds**, fading through the last one in plain sight and sound. Strike again to keep it: the holder is busy, and has a rhythm, and can look about between strikes.
- The frill is never where the tissue is. That one rule makes every fork puzzle need two: you cannot hold a bridge and be on it.
- **Together:** both struck at one deep frill within half a second is a **chord**. It carries to things neither note moves.
- **Swap** by standing within 3 m, looking at each other and holding *use*. Only offered where a swap can matter.

---

# Station Nine

*Coordinates are those of `levels/l1_station/layout.py`. "Fits" means the greybox goes in as it is; otherwise what must be cut is said.*

## 1. The Window Cleaner ▶ `coop_test` room 1

Teaches: brace, lower, haul, swing, change places.

```
        A braced on the gantry, cannot see past the lip
   ======[A]                                        ======[far gantry, 1.5 m higher]
   wall     \  line                                       ^ B hauled A here at the end
   (1) o     \
              \
         o (2) [B] swings left and right             pit floor: ankle deep, humming, live
   (3) o
```

- **Knows.** B sees three wall latches at three heights, and that the floor is live water. A sees none of it, only the line and B's voice.
- **Stands.** A on the gantry above. B in the air.
- **Can do.** A owns *up and down*. B owns *left and right*, and the hands.
- **Insight.** **We are a crane. You are the winch and I am the jib.** The players stop fighting for control and start calling heights.
- **Complication.** The third latch is under an overhang. The line bends round it, and hauling now pulls B *sideways* into place: do it on purpose.
- **Swap.** The latches drop a drawbridge on B's side. B lands, braces on the far gantry, 1.5 m up and 9 m off, and A must jump into nothing on B's word.
- **Failure costs.** A splash, a yelp, back on the gantry you fell from. Four seconds. Latches stay down.
- **Reset.** None needed: latches and drawbridge only ever go one way.
- **Not alone, not jammed.** Nobody can hang where the latches are without a braced partner: no ring is in throwing distance. Every latch is reachable from every state; the pit always gives you back.
- **Place (built).** `pair_shaft.gd`, off the overlook deck. The first flight has fallen (`solo_only`), and the rail is open from x -3.6 to 2.9. The first landing is 8 m away, too far to swing, so a **works cradle** hangs deep in the shaft,
  held by the three latches at (-4.8, -3.2, -67.4), (4.2, -5.6, -67.4) and, in under the lip, (-0.6, -7.4, -64.75). With all three thrown it comes up level with the first landing. B swings on to it (2.4 m from the lip, 4 m down), and the jump
  lets go of the Line: B must clip on again and brace before A steps out. The second flight, the listening post and the ladder to the shrine are as for one. Falls are caught at y -9 and y -13, and from there down to the void on every side of the lift's balcony.
  `l1_cradle` says that the cradle has been fetched up; `l1_shaft` only that somebody has set foot in the shaft. Until then the sense leads to the nearest latch still held. A save made below without `l1_cradle` (by one player, or an old one) finds the cradle up. Once the cradle is up and everybody is below, a ladder comes down from the overlook on to a flap of the cradle (`shaft_ladder.gd`, saved), so that both can go back; not at `l1_cradle` itself, or nobody would have to step into nothing.

## 2. The Labelled Room ▶ room 2

```
   CONTROL ROOM (A)                    | glass, no door |       PIPE TUNNEL (B)
   three route cards on a wall         |                |   plate by the door: a crest
   four pressure needles               |                |   five wheels, no labels,
   drain handle, 5 m from the cards    |                |   3 to 7 spokes; water rising
```

- **Knows.** A has three route cards, each showing which wheels to open and shut, drawn by their spokes, and *headed by a crest*. A cannot tell which card is today's. B has today's crest on a plate, and wheels with nothing on them but their spokes.
- **Stands.** Each in a locked half of one room, with thick glass between. Gestures are visible, the cards are not.
- **Can do.** B turns wheels. A reads, and works the drain.
- **Insight.** **The question has to go the other way first.** B has been waiting to be told; the first useful thing said in the room is B's: "mine has a fish on it".
- **Complication.** Each wrong wheel lets water into the tunnel. At B's waist the wheels are slow, and the drain handle is five metres from the cards: A cannot read and drain at once, so A starts to *remember*.
- **Swap.** The main valve is on A's side and its needle is on B's. Now B reads and A turns: "more, more, back a bit".
- **Failure costs.** A wet, loud ten seconds. At chest height the tunnel dumps by itself and the wheels spring back.
- **Reset.** The dump, or the drain. Cards, crests and spokes are dealt afresh for each new game, kept in the save, so a walkthrough or a second go does not help.
- **Not alone, not jammed.** The shutters fall when both halves are occupied and lift when either is empty; the wheels are locked until they are down, so one patient person cannot walk round.
- **Place (built).** `pair_valves.gd`, the whole of `Valves` (x -20 to -8, y -4, z -52 to -44). The wall stands along z -48: a window, a solid middle and a sliding glass door by the tunnel's end. Cards on the middle's north side, the crest and the main
  valve's needle on its south side, each under a cover until the door has shut. Wheels on the south wall round the breaker, main valve on the west wall, drain and needles in the north-east corner, six metres from the cards.
  Somebody counts as in a half from the wall's own face on, so that they may read with their nose to it; only by the doorway must they be 0.7 m clear.
  `BreakerTunnel` says "The main is flooded" until `l1_valves` is set. It begins only when `TunnelFight` is won.

## 3. Live Wire ▶ room 3

```
    [live]=A plugged in, braced                         [live 2]
      |   \_____________ line ______________ B            |
   ~~~~~~~~~~~~~~~~~ knee-deep water ~~~~~~~~~~~~~~~~~~~~~~~
              shutter 1        shutter 2          exit shutter (on A's side)
```

- **Knows.** A, plugged in at the live socket, sees the ammeter and how much line is out. B sees the water under the line.
- **Stands.** A fixed at the socket. B wading through a tunnel of dead shutters.
- **Can do.** B's suit is live at the end of the line: each shutter near B lifts and stays up only while B is live. A owns the length.
- **Insight.** **Slack is the enemy, and slack is mine to fix.** B walks towards A: the line sags, touches, *bang*, dark. A learns to take in when B turns back, and pay out before B asks.
- **Complication.** The tunnel doubles back round a pillar. The line wraps it and hangs lower on that side; B has to lift it by standing on the pump plinth while A hauls.
- **Swap.** B reaches the second live socket and plugs in. The exit is on A's side, and now A is the one in the water in the dark.
- **Failure costs.** Two seconds of dark while the breaker resets, a shutter closing (softly, it never traps or cuts), and whatever that does to your dignity.
- **Reset.** The breaker does it. Unplug and start from any point.
- **Not alone, not jammed.** Current needs somebody plugged in and somebody else at the far end. Shutters can always be lifted by hand from inside, towards the start.
- **Place.** `tunnel()`, (1, -4, -26) round the bend to (-9, -4, -50). Water at y -4.95 is already waist deep from x 3 on; add its volume to the group `live_water`. First live socket on the Sump wall by the opening,
  (-0.4, -2.7, -24.4). The bends measure 31 m, the drum is 24: so the second socket goes at (2.4, -4.9, -44.6), 22 m in, and the exit shutter beyond it at (-3, -5.3, -49.3). It is one lane, not two: A follows B's way with the
  roles changed, and there is no turning back round a pillar unless the tunnel is widened at (7, -6, -37) to 7 m with a rock in the middle. **Replaces** the walk through it; skitters keep off while B's suit lamp is live, which is why it matters.

## 4. Cargo ▶ room 4

```
      cab (driver, sees the whole yard from above)        2nd cab
      =======[trolley]====================================
                 |  hook, with an anchor ring
                (B) hangs, owns the height               hatch in a walled court
        #### containers ####   steam   #### wall 5 m ####  [ ]
```

- **Knows.** The driver sees everything from above, and nothing of *height*. The rider sees heights and hot steam, and nothing beyond the next container.
- **Stands.** Driver in the cab. Rider on the hook.
- **Can do.** Driver: along and across. Rider: up and down the line, and swinging.
- **Insight.** **Stop dead and I'll keep going.** The rails end four metres short of the court. The driver runs at the buffers; the rider flies.
- **Complication.** Steam across the only high way, on the pulse: the rider times it by ear, the driver by eye, and both are a little wrong.
- **Swap.** Inside the court is a second cab for the same crane. The rider drives the driver over.
- **Failure costs.** Drop and walk back to the hook, which comes when called. Ten seconds.
- **Reset.** A call button at each cab brings the hook home.
- **Not alone, not jammed.** The hook cannot be reached from the cab in the time the crane stays put: the cab's lever is a dead man's handle. Both cabs always work.
- **Place.** `pumps()`, not the workshop, which is only 8 m high with no lower floor. The pump hall is 24 by 24 m, floor y -4, walkway y 0, ceiling y 8. First cab on the west walkway at (22, 0, -69), rails along z from -66 to
  -77 at y 6, x 25 to 38. The court is the floor under the switch gallery: a wall to y 0 at z -79 from x 34 to 43.6, a ladder up to the gallery at (43, -4, -83.4), second cab at (37, 0, -86). **Replaces** the stair at (40, -4, -72.8)
  and the north walkway (z -84 to -87.6, x 24 to 36), both `solo_only`, as the way to the main switch. The floor is 4 m down, not 7, so shorten the crane's `top` with it. It is over before `cs_power`, so the fight never meets it;
  leave the ladder and lower the wall when `l1_awake` is set.

---

# Halden Heights

*Coordinates from the builder's working copy of `front.py`, `golf.py` and `rides.py` on 2026-12-24; check them when the level lands.*

## 5. A Swan for Two

- **Knows / stands.** The swan has two seats, back to back. The front seat sees the course and has the rudder. The back seat has the pedals and sees only where they have been, which is where *it* is.
- **Can do.** A rudder works only with way on. Pedals are noise, and the thing in the tunnel of love follows noise.
- **Insight.** **The one with the brakes is the one who can see it coming.** "Stop" and "go" belong to the back seat, "left" and "right" to the front; whoever has been giving all the orders must stop.
- **Complication.** The channel round the island (x -41 to -27, z 32 to 37) has a low heart-shaped arch: both must crouch at once, so nobody is steering or pedalling for its length. Line her up and glide.
- **Swap.** The swan has two heads. On the turntable at the far end she goes back tail first: rudder and pedals change ends.
- **Failure costs.** A bump, a honk, the current brings you to the last buoy. If the hunter reaches you, one of you is grabbed and the other hauls them out with the Line.
- **Reset.** Buoys. **Not alone:** one seat cannot reach the other's controls, and the boat drifts home if a seat empties. **Not jammed:** the current always leads to a landing.
- **Place.** The lake, water -0.75, landing by the pier; castle gates on its east front at x -24, z 27.6 to 31.4 and 38.6 to 42.4. **Replaces** the swan boats on a chain for the lake token.

```
   castle  x -50..-24   |gate in|~~~~ lake ~~~~ [landing]
     (island) <-- arch  |gate out|~~~~~~~ buoys ~~~~~~~~
     [turntable] west end
```

## 6. The Groundsman

- **Knows / stands.** The putter is on the green and sees the cup. The groundsman is under the volcano (hole 5, x 43 to 49.5, z -18 to -10), in the clockwork, and sees the ball only as a shadow rolling over a glass ceiling, but sees the traps ahead of it, which the putter cannot.
- **Can do.** The putter strikes. The groundsman cranks three plates: tilt, bridge, gate.
- **Insight.** **Don't aim at the hole. Aim at me.** A soft putt to a place the groundsman can catch beats every clever one.
- **Complication.** The gate and the bridge are on one crank, one opens as the other shuts: the ball must be *parked* half way.
- **Swap.** Hole 6, the small mine (x 16 to 20, z -29 to -20), has its works on the other side of the counter.
- **Failure costs.** Haldie says something kind in a terrible voice, and the ball comes back on a conveyor. **Reset:** the conveyor.
- **Not alone, not jammed.** The crank is out of sight and 20 m from the tee; plates spring back to a playable course.
- **Place.** Nine Holes. **Replaces** holes 5 and 6 for the golf token. Scorecard counts one score for the pair.

```
   above:  tee o ------> [bridge][gate] ----> (cup)
   ================= glass =================
   below:  [tilt] [bridge<->gate] crank      groundsman
```

## 7. The Big Wheel

- **Knows / stands.** One in the booth: a brake, and a dial of car numbers. One in a car, going up. The booth's own canopy hides everything above car height.
- **Can do.** The brake stops the wheel, and the cars go on swinging. The climber jumps from car to car, but only between two that swing *together*.
- **Insight.** **A bad stop is a good one.** Brake gently and the cars hang still, too far apart. Brake hard, and they swing to meet.
- **Complication.** Two cars short of Mr Dobbs the wheel will not turn further: too heavy on his side. The booth player must leave the brake and *be the weight*, on the car opposite.
- **Swap.** That puts the climber at the service brake at the hub, and the booth player on the cars.
- **Failure costs.** You drop into the net, which is the boating lake's old bunting. Ten seconds. **Reset:** cars return to their numbers when the wheel is empty.
- **Not alone, not jammed.** With nobody braking the wheel turns slowly and never lines up; both brakes are dead man's handles, and the ground car is always boardable.
- **Place.** Hub (-42, 13, -1), radius 10.5. **Replaces** "hold the booth while it turns" in Dobbs's rescue.

```
          (Dobbs)            o = car      booth sees the lower third only
        o    |    o
       o ---hub--- o  <- climber ends here, at the service brake
        o    |    o   
   [booth]   o  <- counterweight player boards here
```

**Two-hander secret, *Wish you were here*:** a photograph board with two holes. Both put their faces in, and the camera, which has not worked since August, works. The picture hangs in the Kettle.

# The Kettle

No puzzles. Darts, dominoes, and Olwen's two-handled pan: one stirs, one feeds the stove, soup improves with agreement.

---

# The Workings

Bore at the origin, north -Z. `at(phi, r, y)` as in `parts.py`; `F` is the lift floor, -36.

## 8. Dead Weight ▶ room 5

```
              sheave under the roof (y 10)
        |                                  |
     [ L cage ]  starts UP            [ R skip ]  starts DOWN, full
     ring beneath                       ore: full 1.5, half 0.75, leaks from full to half
   -----------------------------------------------------------  ground
     L meets the deck at the top        chute lever (dump) and hopper chain (fill)
```

- **Knows / stands.** Both see everything. What they lack is *hands*: the cage, the chute and the hopper are ten metres apart. One player weighs 1.
- **Can do.** Hang from a cage's ring and you weigh on it. Brace on the ground with the line taut and you still do.
- **Insight.** **I'm not trying to climb it, I'm trying to weigh it down.** Then the second: **now fill the other side.**
- **How it goes.** B dumps the skip to half. A throws the line up to the cage's ring, hangs, and brings it down. Standing, A braces to hold it. B boards. A lets go: B outweighs the half skip, so the cage stays. A fills the skip; B rises.
- **Complication.** The skip leaks. B has eight seconds at the top to step off before starting down again.
- **Swap.** B, on the deck, braces and hauls A up: A, who was the weight, is now the load. On the second pair of cages by the east deck the jobs are reversed.
- **Failure costs.** A slow, dignified ride back down. **Reset:** the hopper chain and the chute, any time, any order.
- **Not alone, not jammed.** Alone you can bring the cage down and stand on it, but the chain is ten metres away. Every position of cage and skip can be reached from every other.
- **Place.** Timber Store hall, `L` at (-67.6, 36), meeting `StoreStub` (y 5.43); `R` at (-73.5, 36); chute and hopper at (-77.5, 37). **Replaces** `StoreStair` and `LadderUp`; `HookStore` is `solo_only`.
  The fight `FightStoreHall` stays: whoever is not holding something shoots.

## 9. Push Me ▶ room 6

```
          bridge (y 0)  =====(o)=====   running ring under it, (0, -0.6, 11)
                           /   \
                          /     \
   lower ledge  [A]______/      (B)  - - ->  [stage on the arch tip]  2.4 m higher
   (y -9.6, z 17)                              ladder to the rest of the stair
```

- **Knows / stands.** A on the ledge, braced, the line up through the ring. B on the other end, over 26 m of nothing, with a light at the bottom.
- **Can do.** B leans into the swing, and gets nearly as far across but nowhere near as high. A owns the length.
- **Insight.** **It's a playground swing, and you're the one pushing.** Haul as B passes the bottom, pay out as B turns at the end, and every swing is bigger. The line's own creak gives the beat.
- **Complication.** The dead lift gantry is in the way of the long line. Swing round it, not at it: B steers the plane, A keeps it short on that side.
- **Swap.** From the stage B is 2.4 m higher and off to one side. A steps off the ledge with B braced and is hauled up through the ring.
- **Failure costs.** You hang there. If somebody lets go, the Bore gives you back at the ledge after a long, embarrassing echo.
- **Reset.** Nothing to reset. **Not alone, not jammed.** A line tied off to the ring never swings high enough for the stage, however good you are; the ledge is always reachable.
- **Place.** Lower ledge, after the Sump. **Replaces** `BoreStair` from phi -16 to 36 (`solo_only`); a co-op stage at (7.6, -7.2, 8.4) on timbers from the wall, with a ladder to the surviving stair at `at(48, 15.1, 0)`. `HookLedge` is `solo_only`.

## 10. The Blind Driller

- **Knows / stands.** The driver sits behind four metres of drill rig and sees dust. The spotter stands beside the face and sees the rock: soft amber seams, hard black, and pale knots that *flinch*.
- **Can do.** The driver steers and feeds. The rig is dead unless the spotter's suit is live beside it: current comes along the Line from the driver, plugged in at the cab. So the eyes are also the fuse, and must stay near the bit and out of the brine.
- **Insight.** **It isn't rock, so stop hitting it.** The straight way hits a knot and the wall closes up (it has done that before; see the progress sheet). Go *round*.
- **Complication.** The noise brings company. A running drill kills whatever is dragged into it; the driver cannot see that either. "Reverse!"
- **Swap.** The second plug is drilled from the other cab, back towards the first player.
- **Failure costs.** The wall heals over the last metre: fifteen seconds of drilling. **Reset:** back the rig off, the face closes smooth.
- **Not alone, not jammed.** The cab cannot see the face or power itself. The rig always reverses.
- **Place.** East Face pit. A plug of living rock across the bank of spoil at x 66 to 70, y -2, z 3.6 to 10.6 (the bank reaches the wall since `revamp` 4dceb5d, so the plug must too); a third rig on rails from (56, -2, 6.2), yaw -90; live socket on the air-line post (50.6, -0.8, 7.9). **Replaces** the open bank up to the bench. Second plug where the bank climbs to the terrace, (79.5, 3, -12).

```
   [socket]A in cab ===rig===> |plug: seam ~~ knot () seam|  B beside the bit
```

## 11. Man on a Leash (Foreman Dunmore)

Not a gate but the boss, with two jobs that change hands.

- One hooks an arm plate and *holds it open*; he drags them about; the other shoots what is under it.
- **Insight.** **Take a turn round a pillar.** With the line round a pillar he cannot drag the holder, and he comes to the end of his tether with a jolt that puts him on his knees.
- Six pillars (r 11.8 at phi 30 and 150, 10.2 at 90, both sides), a ring at knee height on each: strung between two, the line trips his charge. He learns: after two falls he steps over it, so it must be raised or moved.
- **Swap.** He always turns on whoever last hurt him, and that is the shooter. The holder's hands are full. So the shooter becomes bait and the bait becomes the holder.
- **Failure costs.** What a boss costs; partner can help you up. **Not alone:** if one is down the other has his loads and hooks, as in solo.

```
      (p)  (p)  (p)      p = pillar with a ring
        \___line____     he charges along the long way
      (p)  (F)  (p)
```

---

# The Cisterns

Tide ±1.25 m on 36 s.

## 12. The Lock-keepers ▶ room 7

*In the Cisterns it is built with pumps, not paddles and a window: [COOP_STORY.md](COOP_STORY.md), section 12. What follows is the room in the test level.*

```
     LOCK A                      sluice                      LOCK B
   ledge a2 ----  4.2        ||==========||        ---- 5.6  ledge b2 (out)
   ledge a1 ----  1.4        || paddle   ||        ---- 2.8  ledge b1
     raft ~~~~               || at each  ||            ~~~~ raft
   [paddle a0] on the bed    ||  ledge   ||     what leaves one enters the other
```

- **Knows / stands.** One in each lock, a gate between them with a barred window. Each sees the other's water, and that when theirs rises, one's own falls: the two have opposite tides.
- **Can do.** Each has paddles that send *their own* water to the other. Nobody can raise themselves.
- **Insight.** **I go up when you let me, so go down for me first.** Generosity is the mechanism. Then: **do it on your high tide**, when there is most to give.
- **Complication.** The next paddle is on the ledge you were just lifted to, above the last. So each lift must also carry the lifter's *next* place: it is a ladder climbed by two people a rung at a time, and there is one rung where you must give up height you have.
- **Swap.** Every rung.
- **Failure costs.** You sink gently. Half a tide, 18 s at the worst, usually 8. **Reset:** leave the paddles alone and the locks level themselves.
- **Not alone, not jammed.** Alone your raft can only sink. Close the front of each lock with a solid plate from 2.1 to 4.8 m (hands reach between bars): a raft left high sinks slowly, and from one at 3 m a lone player could jump to the first ledge. Levels always return to the mean and the lowest paddles are always reachable there.
- **Place.** The Drowned Stair: lock A is the first shaft, (-35.5, 6), bed 0.2; lock B the second, (-46, -13.5), bed 6.3; the sluice stands in the link tunnel at (-44, 7.4, -0.5). **Replaces** the swim to the ledges at y 5.5 and 10.2 and the rafts. The siphon to the arc lance (-54.5, 5.8, -11.5) opens at lock B's lowest water: a gift for the pair who think of draining it on purpose. Wake the drowned hosts on the first emptying.

## 13. The Listener

- **Knows / stands.** One sits at Vance's listening post in the nave (45.4, 3.4, -1.2): nine pipe mouths, one from each part of the choir. Put your ear to one and you hear what is there. The other is in the dark galleries with the lamp off, and can see the floor: broken shells, hanging threads that ring.
- **Can do.** The listener knows where *it* is, and can knock on a pipe to draw it to that mouth, once, and then must wait for the pipe to stop ringing. The walker knows where it is safe to tread.
- **Insight.** **Don't tell me where it is. Tell me where it isn't.** And then: **send it somewhere on purpose.**
- **Complication.** When the wind blows nothing can be heard at the post, and nothing can hear the walker. So for nine seconds the walker is safe and blind, and the listener is deaf.
- **Swap.** The loft has a post of its own (30, 11, -34.2). The walker becomes the listener, and there is a second stalker.
- **Failure costs.** It hunts; you run to light; the partner knocks. A caught walker is hauled out by the Line. **Reset:** it goes back to its walk.
- **Not alone, not jammed.** Galleries `WindLow` and `WindHigh` each hold a shell floor that cannot be crossed quietly without knowing the thing is at the far end. Knocking never runs out.
- **Place.** The Choir. **Replaces** creeping past by ear; a thread curtain at (37, 11, -36.5) parts from the loft's post.

```
   post(A)=)))= pipes to: nave W, nave E, low 1, low 2, cross, high 1, high 2, loft, mouth
   nave ---- low gallery ---- loft [post 2]
        \--- high gallery ---/       ~ shells ~  | threads |
```

## 14. Where the Light Is Not

- **Knows / stands.** The curtains of threads in the bell *knit* in the dark and carry a person; in light they draw up like a frightened hand. One stands on the shore with Vance's big lamp on its tripod. The other climbs.
- **Can do.** The lamp opens a closed curtain, and takes away every step it falls on. The climber sees which threads have knitted; from below they are only shadows.
- **Insight.** **Shine it at the wall, not at me.** Light one hole, and the way up is everything the beam does *not* touch.
- **Complication.** The two spitters hate the lamp and shelter from it. Light on them, they are quiet, and the third column has no steps.
- **Swap.** On the terrace is the other half of the lamp, a mirror. The climber catches the beam and turns it for the partner, who climbs by reflected light with the lamp left burning below.
- **Failure costs.** A fall into deep black water, and the beach. Ten seconds. **Reset:** the threads knit again in three seconds of dark.
- **Not alone, not jammed.** The lamp turns back to the wall when let go. The shore is always reachable.
- **Place.** The bell. Lamp on the beach at (14, 2, 14). Steps between the columns at (-8.5, 5.2, -13), (10, 10.4, -9.5), (-12.2, 12.9, -0.5) and the terrace lip (-1.5, 17.8, -17). **Replaces** the hooks `HookFirst`, `HookSecond`, `HookLip`, `HookPerch` (`solo_only`). Perches keep their finds.

```
   terrace (mirror)          = knitted, carries you
     = = c3 =                light on it: gone
        = = c2
    c1 = =          <<<<<<<< lamp, shore
```

## 15. Air Line

- **Knows / stands.** One dives the upper pool's drain. One stands at Vance's hand pump on the rim, over the Line, which today is a hose.
- **Can do.** The pump keeps the diver breathing. Pumped steadily it is enough for one; pumped to the *slow rise and fall of the water*, it is enough for two hands' work.
- **Insight.** **She's doing the breathing. Join in.** The pumper stops racing and leans with the tide.
- **Complication.** The drain is dark and forks. The pumper sees the bubbles come up from above, and so knows which fork the diver is in; the diver does not.
- **Swap.** The diver opens the grotto from inside: the second dive, for the way on, is longer, and the pump is now at the other end.
- **Failure costs.** Out of air, the diver is hauled up spluttering by the partner: funny once, quick always. **Reset:** none. **Not alone:** twelve seconds of breath, thirty of drain. **Not jammed:** the line always leads back.
- **Place.** Upper pool (-3, 31.9, 22), drain (-7, 24), drain room (3, 27, 35). **Replaces** the open way into the laboratory at (12, 33.2, 23.5), closed by a tide gate worked from the drain room. Since `revamp` 7feaf60 the drain also has a dry way out
  above the ledge in the bell, (-13.3, 28.9, 8.4): keep it. It lets a stranded diver walk back round, and does not reach the laboratory.

```
   rim [pump A]~~~~~pool~~~~~ | lab door (tide gate)
              \ drain ==< left: silt / right: room [wheel]
```

---

# Topside

*Coordinates are those of `levels/topside`; the ground's height is `land.at(x, z)`. None of these three has a greybox.*

## 16. Leading

- Roped climbing on the bark-like cliffs. One climbs, the other braces; at the next ring the leader ties off, turns round, and becomes the one who holds.
- **Knows.** The one below sees the cliff *move*: the scales lift as she breathes in, and there are holds under them. The climber, nose to the hide, sees only the next one.
- **Insight.** **She breathes. Go when she does.** And: put in a ring when it is good, not when you need it.
- **Complication.** The last pitch has no ring: the leader must haul the partner past them and be led through, hand over hand.
- **Swap.** Every pitch. **Failure:** you fall as far as your partner lets you, and swing. **Reset:** none.
- **Not alone, not jammed.** Rings are spaced further apart than a lone line can pass; ledges at every ring; walk down any time.
- **Place.** From the west road at (-46, 31, -76) nothing is steep enough; the face to use is the seaward side of the west edge, by the quiet bench (-71, -8), up to the saddle road at (-37, 38, -30). It has to be built: five
  ledges on 25 m of hide. **Replaces** the west road between those points for two players, or stays a second way for those who like it. Ask the level's builder which.

```
     (o)3   <- B leads
   (o)2        A braced
      (o)1
   ground
```

## 17. Kit's Kite

- **Knows / stands.** The flyer on a headland, line in hand, sees the grass: gusts run across it a second before they arrive. The passenger hangs under the kite and sees the landing.
- **Can do.** The flyer steers and pays out. The passenger's weight dips a wing.
- **Insight.** **Watch the grass, not me.** The gust is on the ground first.
- **Complication.** The wind turns with her breath: out for thirteen seconds, in for thirteen. Leave on the turn and you go *back*.
- **Swap.** The second crossing is flown from the far side on the in-breath.
- **Failure costs.** A soft landing in a tide pool with an indignant crab. **Reset:** Kit reels it in, commentating.
- **Not alone, not jammed.** Nobody can fly it from underneath; the cleft can be walked round by the beach back to the start.
- **Place.** Kit's kite is a finished toy on its own hill (40, 26, 100) with a 46 m string, and its photograph should stay as it is. The crossing wants a *second*, bigger kite: at the cape, (22, 30, -123) to the ring of stones at
  (3, 30, -123), by cutting an 18 m cleft down to the sea there. Nothing is replaced unless the cape road is cut; the least certain place in this file.

```
   grass >>> [flyer A]----------\   gap 18 m   /[huts]
                                 \__kite(B)__ /
```

## 18. Up She Comes

- The mast lies across Biscuit. Two lines, two sides; whoever pulls harder tips it towards themselves.
- **Knows.** Each sees which way it leans *from their side*, and the lean towards you is the one you cannot see.
- **Insight.** **To push it, let go.** Straightening means the other eases off, not that you pull more.
- **Complication.** Parasites close in. At each notch a wedge can be kicked in, so one can hold two lines round a ring and shoot one-handed while the other fights; but the wedge is on the wrong side for whoever thought of it.
- **Swap.** At each wedge. **Failure:** it settles back one notch, never on to Biscuit. **Reset:** the wedges.
- **Not alone, not jammed.** One line alone only drags it. **Place.** The fallen mast at the saddle, (-29, 43.5, 8); it lies from (-38, 15) to (-22.4, 7) in x and z. **Replaces** the `Lift` hold before `cs_biscuit`, after `BiscuitFight`.

```
    A ))----\  mast  /----(( B
             \  ||  /
        wedge [] || [] wedge
               (Biscuit)
```

---

# The Fever

## 19. Hold Me Up ▶ room 8

```
   A's side:  [ear a1]--lid(low)--[ear a2]----lid----[ear a3]--- way on
                   \            /         \
   B's side:  start --bridge(high)--[ear b1]--bridge--[ear b2]-- way on
```

- **Knows / stands.** Two broken paths side by side over a gut full of acid. Each ear moves the *other* path.
- **Can do.** A has the high fork: strikes, and B's limp bridge stiffens. B has the low: strikes, and A's standing lid lies down flat.
- **Insight.** **My fork is for your feet.** Everything I can move is on your side.
- **Complication.** The third pair is crossed: B's way on is a *lid* and A's is a *bridge*. The tools are in the wrong hands, on opposite sides of a gap. The paths all but touch here, for the first time: near enough to lean over and trade forks.
- **Swap.** Every step. **Failure costs.** The tissue sags under you slowly enough to run back; if not, a warm bath, a sizzle, and your last ear. Five seconds.
- **Reset.** It lets go by itself after four seconds. **Not alone, not jammed.** From an ear to the far end of the bridge it moves is seven seconds' sprint; the note lasts four. Every ear can be walked back to.
- **Place.** The breathing hall's floor and gallery are open round space, so the two straight paths of the greybox do not fit in one piece. Lay them round the gallery (radius 27.6, y 9.5): the gaps at 316 to 337 and 38 to 58 degrees
  are 10 m, just what a 10 to 12 m bridge or lid wants. A takes the outer half of the shelf and B the inner, with a low wall of tissue between; the north shelf is where the paths meet and forks change hands. **Replaces** the wind
  jump over those two gaps; the wind must leave the shelves alone while a player stands on a bridge. Nothing on the floor changes.

## 20. Canon ▶ room 9

```
   (near ear, round a corner)                                   (far ear, shy)
          low: sends          |v1|  o  |v2|  o  |v3|  o  |v4|      high: calls
                               ----- an opening travels this way ---->
```

- **Knows / stands.** A passage of four valves, and an opening that travels along it, always the same way, one valve every 1.2 seconds. The low fork at the near ear *sends* one; the
  high fork at the far ear *calls* one. The striker sees no valve, but hears each of them answer, a step higher every time.
- **Can do.** The striker launches. The walker walks *with* the opening.
- **Insight.** **It's a round.** The far ear is shy: it only wakes while an opening is already on its way. So to bring the second person through, the first voice sings, runs for the passage, and the second must come in
  *while the first is still going*, not after it.
- **Complication.** Too early, and the runner is not there yet. Too late, and the ear has gone back to sleep. The answering valves are the count: come in on the third.
- **Swap.** Whoever was sent is now the one who calls. Whoever goes first must carry the high fork, which the pair may find out by trying the other way. **Failure costs.** A valve closes *in front* of you, never on you, and hoots.
  Six seconds. **Reset:** they close by themselves.
- **Not alone, not jammed.** From the near ear to the first valve is further than the note lasts. There is a pocket between every two valves, and while anyone is in the passage the far ear stays awake for them.
- **Place.** The passage from the hall to the dock, (28, 0, 0) to (48, -2.8, 9): 22 m long and 5 m wide, where the greybox run is 24 m. The near ear goes in the hall round the lobe at (24, 0, -6), the far ear in the dock at
  (45, -2, 14). **Replaces** the plain walk; there are no timed valves there today. The four valves are tuned: done right it is the first line of the garden's song.

## 21. The Nerve

- A deep ear in each infected node. Only a **chord** burns it, three times, once per heartbeat; between chords everything comes for whoever struck last.
- **Insight.** **She's counting us in.** Nine seconds is how long you have to be anywhere else.
- **Complication.** In the nursery it is dark, one flare each: the partner lights *your* ear, not their own.
- **Swap.** High and low ears change sides after each chord. **Failure:** the count starts again from where it was, not from nought.
- **Not alone.** Half a second, two forks. If the partner is down the ear stays patient. **Place.** `GardenNode` (-59.4, 26, 14.4) and `CanalNode` (17.6, -5, -63). **Replaces** the hold that burns them; the feeders stay.
  The nursery's nerve (-41, -14.2, -89.5) is already the quiet puzzle `rhythm`: with two players either that builder gives it the dark chord, or The Nerve happens twice and the complication moves to the canal.

```
   [high ear]      (node)      [low ear]     swap ends each beat
```

## 22. The Drift

- The vein ride on a clot. High stiffens flaps on the left bank, low opens side channels on the right; the current does the rest.
- **Knows.** The one in front sees the next fork; the one behind sees which flaps are still answering. **Insight.** **Close it behind us and the river has to push.**
- **Swap.** The clot turns end for end at every rapid. **Failure:** the dull branch, which is safe and has no amber. **Not alone:** one fork steers one bank. **Not jammed:** every branch leads down.
- **Place.** `Canal`, forks at (92, -3.8, -14) and (72, -5.8, -82). **Replaces** steering by leaning.

```
   ~~~~\__flaps (high)__/~~~~>  main
   ~~~~~ clot (A front, B back) ~~~~>
        \__channel (low)__~~~~>  amber, short cut
```

---

# The Garden

Nobody can fail here. The puzzles are ways of paying attention together.

## 23. Duet

- Two lawns with a hedge of feathers between. On your lawn a lantern-snail hums a phrase of four notes; the flowers that can play it are on your *partner's*.
- **Insight.** **I've got your tune.** Sing it to them. **Complication.** The third phrase is for both together, and wrong notes are answered so prettily that people play them on purpose. **Swap.** Turn about.
- **Failure.** There is none: a wrong phrase makes something small and nice happen. **Not alone:** the snail stops humming when you leave its lawn. **Place.** The song puzzle at the torn edge. **Replaces** the solo echo.

```
   snail A ))   ~hedge~   (( snail B
   flowers for B's tune | flowers for A's tune
```

## 24. Shy Things

- Fringed things fold up when touched into firm round buds, just the size of a foot, and open again after six seconds.
- **Insight.** **You frighten them, I'll walk on them**, very gently, and in time with their opening. **Complication.** Some fold only for the one they do *not* know: the walker's hand opens the next.
- **Swap.** Half way, by which time they are used to you both. **Failure:** you sit down in soft moss. **Not alone:** they open behind you as you go. **Place.** The water puzzle. **Replaces** the lily steps.

```
   A touches:  (*)  (*)  (*)      B steps: o  o  o -->
```

## 25. Mahout

- One rides the strider, thirty feet up in the branches; one walks below among its feet.
- **Knows.** The rider sees where the light falls, far off. The walker sees what the strider sees: what is good to eat, and that it is nervous of the dark patch.
- **Insight.** **It isn't being steered, it's being invited.** The walker leads with a glowing fruit; the rider picks the fruit. **Swap** at the pool where it kneels. **Failure:** it stops for lunch.
- **Not alone:** fruit grows where only a rider reaches, and is wanted where only a walker is. **Place.** `dg_ride`. **Replaces** nothing: solo rides, two travel.

```
   rider (sees far, picks fruit)
     /\ strider /\
   walker (carries fruit, leads)
```

---

# The Engine

## 26. In Step ▶ room 10

```
   DECK A  [wheel a]  gauge shows B          DECK B  [wheel b]  gauge shows A
                 \_________ relief valve, bursts at a quarter turn apart ________/
```

- **Knows / stands.** Each at one feed line's wheel, on opposite sides of the bore, out of sight. Each gauge shows the *other's* line.
- **Can do.** Turn. The nearer to shut, the stiffer.
- **Insight.** **You're my gauge.** I cannot know how fast I am going; you can. So say numbers, or sing.
- **Complication.** Half way the pressure swings over: one wheel wants to run away and the other will not budge, and the easy one must *hold back* for the stiff one. The slowing beat is the metronome, and it slows too.
- **Swap.** Which wheel is stiff, twice. **Failure costs.** The relief valve lifts with a scream and both lose a quarter turn, never more. Four seconds. **Reset:** the relief valve.
- **Not alone, not jammed.** One wheel turned alone comes to the relief valve at a quarter and is sent back for ever.
- **Place.** The first two of the three feed lines. **Replaces** their single wheels. The third is a wheel and a fight, to choose who does which.

## 27. Brood Mother

- **She holds what she is afraid of losing.** When one player strikes low she relaxes her grip on the ring; when high, her sacs harden and cannot be hurt. So the striker chooses the moment for the shooter: and she knows who has the fork.
- Phase two, climbing: Line and rings; one belays while the other shoots hanging. Phase three, both forks: a chord stuns her for one breath.
- **Swap.** Hand over the fork, under fire. **Not alone:** solo rules return if one is down.

```
   ring: [low frill]   (( Brood ))   [high frill]
```

## 28. The Bore

- Both on the Line, round the bore's collar. Pull alone and it slides back between beats. One holds while the other takes a new grip.
- **Insight.** **Rest on my turn.** Left, right, with the beat; the last three beats are the longest in the game. Rumble carries what your partner is pulling into your hands. **Failure:** it slips a hand's breadth.
- **Place.** `cs_bore`. **Replaces** the solo hold.

## 29. Nine Seconds

- She has stopped. One strikes the hull. Nine seconds. The other. Nine seconds. The first. The screen gives no count.
- **Insight.** none is needed: they have been counting it for nine hours. **Failure:** too early or late, and nothing happens, and you try again. After three she answers, on the *other* player's turn: they were both waiting to strike, and neither did.
- **Place.** The last act. **Replaces** the solo rhythm.

---

# Beside the quiet puzzles

[PUZZLES.md](PUZZLES.md) has twelve calm rooms. The seven on the main way are not for two to solve side by side: with two, **each has half of the same puzzle**, one sees or reaches what the
other cannot, and both have something to work out. The room, the answer and the story stay those of one player. When one of the two has gone, the puzzle is the one for one player again, with everything
as it lay. The five optional ones stay as they are. Done so far: `boiler`, Station Nine's steam pipes (`puzzles/boiler/steam_desk.gd`). There the wall of pipes shows where steam gets out and not how much
there is; a desk by the door, its back to the pipes, has the gauges, a lever that lets the steam in only while it is held, and the tap of the pipe to the tea urn. To keep the two kinds apart:

- **Yellow lamp means safe and unhurried.** Only the quiet rooms and the Garden have one. Nothing in the rooms above does, because steam, acid and tides are not unhurried.
- **The Lock-keepers and `locks`** share an idea, water moved between shafts. `locks` is a small optional model with a lamp-boat; The Lock-keepers is the way through. If a player meets `locks` first it is a fair hint, so put it before.
- **Duet and `duet`** are one room. The solo puzzle leaves room for the rest of the phrase; with two players the snails on the two lawns share it out as in entry 23. Its builder owns the room.
- **The Fever's `rhythm`** slows down as it is answered; Canon has a fixed beat. Keep `rhythm` after Canon.
- Every note here has a shape and a height as well as a pitch: high is tall and narrow, low is broad and flat, on the frill, on the bracket and in the hands.

# Sequence of the test level

`coop_test` holds rooms 1 to 10 in this order, each ending in a two-hander that is also a checkpoint. Its greybox is plain on purpose. Order of learning: **hold** (1), **tell** (2),
**hold and tell** (3), **drive** (4), **weigh** (5), **rhythm by rope** (6), **give** (7), **your tool, my feet** (8), **rhythm by ear** (9), **together, unseen** (10).

# Rejected, and why

| Idea | Why not |
| --- | --- |
| A plate each, two levers at once, "both press now" | Two bodies, not two minds. Kept only as the two-hander door, where nobody thinks it is a puzzle. |
| One shoots targets so the other's door stays open | The shooter is waiting. |
| Carrying a battery while the partner covers | An escort mission. Live Wire does the same with both hands full. |
| A maze with one player holding the map | The walker is a remote-controlled car. The Listener fixes it: the walker knows something too. |
| Swinging a partner from a fixed ring | The anchor has nothing to do. The running ring gives them the length. |
| Timed double doors | Only waiting, and a stopwatch. |
| Mirrored rooms, copy what I do | Turns into dictation in a minute. |
| Colour-coded wires | Excludes one player in twelve. Everything here is told by shape, count, place or sound. |

# For builders

Everything is in `deep/game/coop/puzzles/`. Add the node, set what is listed, give it a stable name. Models are stand-ins made in code: put your own meshes where they are and keep the
moving parts' names. `deep/game/levels/coop_test/room_N.gd` is a worked example of each.

**How the pieces share.** Each extends `CoopPiece`: one plain value is the whole truth. The host changes it (`run`, `act`), every machine shows it (`follow`). It has `save_key`, `save_state` and
`load_state` like anything persistent. Players' machines never change a piece; they `ask(action, slot, argument)`. Signals such as `thrown` and `opened` fire on every machine.

| Piece | Set | Ask, or listen for |
| --- | --- | --- |
| `LineRing` | `kind` anchor or running, `reach`, `needs_flag`. May be a child of anything that moves. | `CoopLine.current.load_on(ring.key())` is 1 while somebody hangs or hauls on it |
| `PowerSocket` | `live` or `live_flag` | `plugged`, `pulled`; `CoopLine.current.energised()` is who or what is live |
| `LiveShutter` | `size`, `travel`, `near`, `crank_side` | opens by itself near anything live |
| `Latch` | `verb`, `hold_time` | `thrown` |
| `Mover` | `size`, `travel`, `seconds`: gate, hatch, drawbridge | `open()`; `arrived`. Never shuts on anyone |
| `TwoHander` | `width`, `height`; handles are on its +Z side | `opened` |
| `CounterLift` | `other` (the skip), `rise`, `deck`, `ring_at`; how the ore lies: `ore_edge`, `ore_crown`, `ore_falls` | `ask("dump")`, `ask("fill")`; `arrived` |
| `Crane` | `half_width`, `length`, `top`, then `add_cab(id, place, turn)` | the hook's anchor ring is `ring` |
| `ValveSet` | `length`, `half`; set `sealed` while both halves are occupied | `routed`, `solved` |
| `Sluice` | `lock_a`, `lock_b`, `bore`, `tide`, `period`, `most`, `hull`, then `add_paddle(lock, id, place)` | `level(lock)` |
| `Ear` | `wants` high, low, deep or any; `holds` | `sung(note, slot)`, `note("high")` from 0 to 1 |
| `TissuePiece` | `kind` bridge or lid, `span`, `width`, `depth`, `ears` | runs along its -Z |
| `ValveRun` | `valves`, `gap`, then `listen(near, far)` | runs along its -Z |
| `StepLines` | `wheel_a`, `wheel_b` | `shut`, `burst_` |
| `FallCatcher` | `size` (hangs below it), `spots` in world space, `hurts` | puts people back on the last spot they stood by |
| `Handle` | `verb`, `drives` | any `CoopPiece` above it reads `hands(name)` and `stick_of(name)` |

`CoopTools.equip(level, forks)` gives every local player the tools and is only ever called for two. Call it from the level's `_start()`, while the screen is still black: it loads the launcher's model, which takes about a second. Mark water that shorts the Line with the group `live_water`.

**Distances that keep a gate a gate.** A lone player clears 7 m with a run, a jump and a dash, and gets on to anything up to 3.3 m. So: gaps of 9 m or more, ledges of 3.5 m or more. An ear must be further from the far
end of what it moves than about 32 m of running, or round a corner with the same effect: four seconds of note, seven metres of reach. The Line reaches 14 m and holds 24.

**A swing gate is made by height, not width.** Leaning alone never takes a swing past about 45 degrees, but stepping off a ledge at the wheel's side is already a swing of 45 to 50, and a leap from that crosses 18 m of floor. What it
cannot do is climb: put the far ledge at least 5.5 m above the lowest point of the swing (room 6: wheel at 7.2, near ledge 0, far ledge 3.4). Pumped by a partner the same swing reaches 80 degrees. Measure the *whole* line, through the
wheel to the partner's far place: 24 m is less than it looks. A rider on a crane hangs from the hook itself, so the driver may be any distance away.

**Things that move people** need nothing under them that can be walked into: the lock's grating is the lid of a float (`hull`), and `CounterLift` stops while somebody is beneath it. A socket pulls its plug from anyone who goes down or is
carried more than 5 m off.

**Solo.** Every replaced gate keeps its solo version, marked `solo_only`; the co-op pieces are `coop_only`. Nothing here is loaded in a solo game.

## Every text a player reads

Reviewed by Astra (`copy/written_kettle_coop_review.json`). The game itself prints "Hold" and the button before a verb, so those begin with "to".

| Where | Text |
| --- | --- |
| After "Hold" and the button | to flip the latch · to pull this handle · to raise the shutter · to steer the hook · to open this valve · to shut this valve · to drain the room · to open the main valve · to shut the main valve · to open the chute · to pull the hopper chain · to lower the water here · to turn your wheel |
| After the button alone | Plug in · Unplug (only for whoever is plugged in) · Call the hook here |
| Without a button | Socket in use · Pull one handle each (once you have pulled one alone for a moment, with your partner in the game) |
| Pause menu, only in a game with the Line | Two-player tools (button and title) · THE LINE · Tap {grapple} to clip on. · Press {crouch} on the ground to brace. · Hold {grapple} to climb. · Brace yourself. Pull back to haul in the line. Push forward to let it out. · Aim clear and tap {grapple} twice to unclip while anyone’s hanging. · THE FORKS (only where there are forks) · Aim at a frill and press {melee} to strike your fork. · Face each other and both hold {interact} to swap forks. |
| On the HUD | the distance in metres ("9 m") and the line that is out ("12"); everything else is drawn |
| Test level only | Two-hander (title) · Get through together (objective) · NO STEP · THANK YOU, BOTH |

No room explains itself in words, and the tools page tells only which button does what. If players need a sentence, the room is wrong; Kit or the partner may tease, in the level's own dialogue.
