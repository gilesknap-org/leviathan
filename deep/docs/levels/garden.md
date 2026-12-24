# The Garden (`garden`)

Brief from the director. Read ../PEOPLE.md first.

**Feeling.** What she is like when she is well. A reef without water: soft light from every surface, colour used generously (coral, gold, sea green, violet), drifting motes, slow music in the air.
**Creatures, all harmless:** lantern-snails, ribbon fish that swim in air, shy things that fold up when touched, grazing wardens with young, and the **strider**, a tall gentle walker the
player rides across the great hollow (`dg_ride`): slow, high, swaying, unforgettable. Touching things makes notes; the garden can be played.
**Flow.** `cs_garden`. Three small, kind puzzles that heal a torn edge where the bore grazed past (light, water, song), Biscuit helping. Olwen's picnic, lowered on a rope with a note.
Weapons stay lowered; the only fight is short, at the end, defending the place when the infection finds the way in after the player: the player should *mind* more than anywhere else.
**Exit.** A membrane, thin as paper, with a huge slow shadow beating behind it: the heart. Biscuit stays with the herd until the end.
**Direct lines:** dg_ride.

# Design

**State: first walkable version.** Built and planted from entrance to thin wall. What is still a stand-in is listed under *Stand-ins*.

## Map

North is -Z and the whole way runs north. Plans from the real geometry: `garden_edge.png`, `garden_meadow.png`, `garden_shelves.png`, `garden_hollow_floor.png`.

```
 start (1,0,9) in the torn end of the Fever's bore, a closed ring of muscle behind
   |
 EDGE glade (0,0,-13) ---- veil, west ---- the snails' larder (-24,0,-14)              secret 1
   | duct, up a little
 LIP (0,0.6,-44.6), the first long view: ramps down west and east
   |
 MEADOW (0,-6,-74), 70 x 58 m, 21 m high.  stream from NW pool to E pool
   |-- west (-36,-6,-74): door of the puzzle `duet`
   |-- north-west (-28,3,-94): falling water, and behind it (-42,-5,-101)             secret 2
   |-- east wall, x 34: where the bore grazed past. Three cuts: light (z -60), water (z -77), song (z -93)
   | north (0,-3.4,-104): ring of muscle, opens when all three have closed
   | duct
 NEAR SHELF (0,-4,-131)
   ~~ the strider, about a minute, over the GREAT HOLLOW (0,-24,-176), 80 x 98 m, 45 m high ~~
   |        fall in: soft landing, lake; warm duct back up to the near shelf, past somebody's nest (-51,-16,-129)   secret 3
 FAR SHELF (0,-4,-220)
   | duct
 THE ROPE (-6,-4,-246): daylight down a shaft 50 m high, Olwen's basket
   | duct
 LAST GLADE (2,-5,-288): the one short fight. Two scorched side ducts, east and west, are how it gets in
   |
 THIN WALL (2,-2.4,-307), the heart's shadow on it -> exit (z -314)
```

## Colour

Twenty glades, each a middle, a reach and a hue (`GLADES` in `gbody.py`, written out for the shaders as `glades.gdshaderinc`). Walls, grass, petals and lamps all read
the same table and mix at the borders; one plant in three is a guest from another glade, so that no place is of one colour. Lights are half way to white.
Notes run out as bright rings through ground and plants. Cuts are scorched and raw until their flag is set; then a bright front runs over them and the colour stays.

## Flags

`garden_seen` (cs_garden played), `garden_light`, `garden_water`, `puzzle_duet` (the three cuts), `garden_whole` (all three: opens the ring), `garden_crossed` (at the rope),
`garden_defended` (fight won), `garden_open` (thin wall drawn back).

## Rules of the place

- Hands are down. They come up when the last fight starts and go down again after it.
- Nobody is hurt by falling: in the hollow the air bears you up, and there is a way back on foot from its floor.
- The strider sets off when somebody has stood on its back for a second and a half, waits at either end, and comes back for whoever is at the other one.
- For two players: every way is wide enough for two, nothing divides them, the strider's back is 6 m across.

## Stand-ins (to be replaced)

- Cuts of light and water: a touch closes them. The two puzzles are not built.
- Cut of song: the puzzle `duet`, made elsewhere; until it lands the door leads to the usual grey room with a switch.
- The strider has a first body made in code. Snails, ribbon fish, folding things, grazing wardens and young are not in yet. Biscuit is not placed.
- `cs_garden` plays its lines over the player's own view: no staging, no pebble.
- The picnic is a note and an injector on the ground: no basket.

## Tests

`run.sh headless --fixed-fps 60 --script res://levels/garden/playtest.gd -- walk` goes from the start to the exit with real key presses (walking, touching the cuts, stepping on to the
strider, the last fight, the thin wall); `walk from=6` starts at a later step. The player is invulnerable, and the puzzle `duet` is granted at its door. `-- falls` drops the player off every open edge and into
both pools, and wants them unhurt, standing, and with a way back on foot. Run the two apart: finishing the level pauses the game.

First version: 24 of 24 marks reached by `check`, the walk takes about three minutes with no help by hand (66 s of it the ride), no faulty fall.

## Words for the copy editor

| Where | Words |
| --- | --- |
| Places | The Garden / The Grazing / The Great Hollow / Where the Rope Comes Down / The Thin Wall |
| Secrets | Where the Snails Keep Their Lamps / Behind the Falling Water / Somebody Small Was Here |
| Objectives | Close the three cuts in the east wall / Two cuts still open / One cut still open / The way on is opening / Cross the hollow / Go through |
| Prompts | Touch / Touch the cut |
| Note, title | In a basket, on a rope |

The note:

> Tully,
>
> Two cheese, two egg. The flask is tea and it was hot when it left me.
>
> I have let out all the rope I own. If this has reached you, you are a good deal further down than you said you would be.
>
> Eat something. Then come home.
>
> Olwen

## Asked of others

- **Director:** an entry for `garden` in `Game.LEVELS` between the Fever and the Engine; without one `finish()` leads to the credits.
- **Core:** a proper way to rest the hands (`arsenal.rest(on)`). The level script now holds them down through private fields of `Arsenal`.
