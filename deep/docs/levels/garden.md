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

**State: complete.** Built, planted and lived in from entrance to thin wall; nothing in it is a stand-in. What has not been tried is under *Not tested*.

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
- The strider sets off when somebody has stood on its back for a second and a half, waits at either end (whoever has ridden may stay aboard: only stepping off and on again asks for the way back), and comes back for whoever is at the other one.
- For two players: every way is wide enough for two, nothing divides them, the strider's back is 6 m across.
- Nothing hangs in the air (`docs/FLOATING.md`). Lamps hang on threads, and every thread goes up to the roof above itself (`gdress.bunch`); a flower's head sits on its stalk; a plant with several stems
  has them reach well below its origin, for slopes. In `afloat.json`, `grown` names the plants that grow out of walls and roofs: they are held at the foot. The picnic basket does hang, a hand's breadth
  off the ground, on Olwen's rope. Fish swim.

## The three cuts

- **Light** (`garden_mending.gd`, `garden_dish.gd`). One flower sends out a beam. Touch the next two to turn them (three and four aims each) until the light goes from flower to flower into the cut. Any order,
  nothing to lose.
- **Water** (`garden_mending.gd`). Two cushions; both must be down at once to fill the bulb over the cut. Stand on one and Biscuit goes and sits on the other. Alone it works too: a cushion takes nine seconds
  to come up. Two players take one each.
- **Song.** The puzzle `duet` (`game/puzzles/duet`), a room of its own behind the west duct. Its flag heals the third cut.

Each healed cut saves the game at the last checkpoint, and how the two flowers stand is saved with the level: nothing has to be mended twice.

## Who lives here

`garden_life.gd` puts them in when the level opens and feels for the ground itself, so moving them needs no rebuild.

- The **strider**: `deep/tools/creatures_garden/strider.py` (Blender, 45 000 triangles, one 2k set) and `garden_strider.gd`. It looks round at whoever climbs on, looks back now and then on the way, and leans its
  neck aside at the far shelf. Biscuit rides too.
- **Lantern-snails** (12). **Ribbon fish** in six shoals, moved by their shader. **Shy flowers** (about 45) that shut when touched or hurried past, and stay open for
  whoever walks softly. **Wardens at grass** (3) with young that run up to look.
- Whoever is out of sight sleeps: `GardenLife` stops drawing and moving an animal beyond its distance, or behind one of the three walls between the glades.
- The pebble in `cs_garden` is brought by one of the wardens' young; that belongs to the scene, not to the level.
- Biscuit follows from the start (the level brings it, whatever happened before), points at the cuts and sniffs at what sings.
- `lift.gdshader` lies over every baked animal here: without it they stand black among plants that glow.

**Rebuild it only if you must:** the stored build data is older than the planting in the game, so a full build puts every small plant in a new place.
On 28 December a loose blade of rock was therefore taken out of the built files, with the 15 plants on it; `layout.py` (`L.loose`) leaves it out at the next build too.

## Tests

All with `run.sh headless --fixed-fps 60 --script res://levels/garden/playtest.gd -- <words>`, one at a time.

- `run.sh headless --fixed-fps 60 --script res://levels/garden/test/calm.gd --` is the proof that it can be played: started by the game itself, keys and mouse movements only, a player who can die. The script never
  moves or turns the player, uses anything or sets a flag; it stops at the first BLOCK, and tells every flag, save, hop and climb. `more=1` adds the three secrets, a fall into the hollow and the way back up.
- `walk`: from the start to the exit with real key presses: turning the flowers, standing on a cushion, playing the duet's flowers on its own floor and walking out again, stepping on to the strider, the last
  fight, the thin wall. The player is invulnerable and turned by the script. `from=6` starts at a later step, `to=4` stops after one.
- `walk reload=1`: the same, but at every checkpoint the level is thrown away and opened from the save file, and what matters must be as it was: cuts, dishes, ring, strider's end, duet, fight, objective, the
  player on the mark and Biscuit beside them.
- `walk alone=1 from=4 to=4`: the water with no Biscuit in the level.
- `falls`: off every open edge and into both pools; unhurt, standing, and with a way back on foot.
- `fights skill=average|competent runs=20`: the last fight with a player who can die, from the last checkpoint. `waves=a;b` and `left=2` try another mix without a build.

- `test/sill.gd`: feels the floor across a puzzle room's threshold for a gap. The duet's was 28 cm deep; the stone `DuetSill` bridges it.

`run.sh render --script res://levels/garden/test/cost.gd -- <level>` looks four ways from places all over a level's walkable ground and prints the dearest: draw calls, triangles, lights.

Last run: 24 of 24 marks reached by `check`; the walk takes just under five minutes of play with no help by hand, 66 s of it the ride and 49 s the duet; all seven checkpoints load; no faulty fall;
no step at the duet's door (`test/sill.gd`). The last fight on Standard: average 10 of 16 won, competent 22 of 24, about 47 s, competent winners end with a median health of 62.


## Words for the copy editor

| Where | Words |
| --- | --- |
| Places | The Garden / The Grazing / The Great Hollow / Where the Rope Comes Down / The Thin Wall |
| Secrets | Where the Snails Keep Their Lamps / Behind the Falling Water / Somebody Small Was Here |
| Objectives | Follow the path down / Heal the three cuts / Heal two more cuts / Heal the last cut / Go through the ring / Cross the hollow / Follow the heartbeat / Go through the thin wall |
| Prompts | Touch / Turn the flower |
| Note, title | In a basket, on a rope |

The note:

> Tully,
>
> Two cheese, two egg. Tea in the flask. It was hot when it left me.
>
> That's all my rope. You said it was only a little way.
>
> Make Marlow eat something. Then both of you come home.
>
> Olwen

## Not tested

Two people at the controls (two scripted players go through it: `test/pair_garden.gd`); sound and music by ear; frame times on a real card.

## Asked of others

- **Core:** a proper way to rest the hands (`arsenal.rest(on)`). The level script now holds them down through private fields of `Arsenal`.
- **Core:** `WaterVolume._on_leave` loops over group `water` with a typed variable, but `build_level.gd` puts water *meshes* in that group too: leaving any pool raises an error and `player_left` is never sent.
  The Garden takes its meshes out of the group when it opens; other levels with water still have it.
