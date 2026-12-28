# The Kettle (`kettle`)

Brief from the director. Read ../PEOPLE.md first; it holds the purpose, the people and the features.

**Feeling.** Coming in out of the rain. You hear the jukebox and smell soup before you see light. Golden, cluttered, low, human; every shelf tells a joke or a small sad story.
**Size.** One main room of about 14 by 10 m on two half-levels, a kitchen, a bunk corridor, Dobbs's radio cupboard, Lamb's "office" (a desk made of
filing boxes with a bell on it), a boiler nook, the hoist, the staff corridor to the Heights, the lift landing outside. Dense and handmade, not large.
**One scene, several states**, chosen from flags: visit 1 (Olwen, Kit, Lamb; half the lights), visit 2 (Dobbs if rescued; music if the record was found), visit 3 by the hoist from the Workings
(Anselm if rescued; the fullest it ever is). After the Eye the player never returns here; its things reappear in the beach camp, so build people and furniture as reusable scenes.
**Arrival.** `cs_kettle`: a hatch in a steel door opens. Then leave the player alone to look about.
**Threat outside.** On the first visit something scratches along the pipes once. Everyone stops. It passes. Olwen goes on stirring.
**Leaves.** `finish()` goes on to the Heights or the Workings by stage; the hoist returns to the Workings where the player left it.

---

# As built

## Where things are

Metres, x east, z south, y up. The lower floor is at 0, the snug at 0.6, the ceiling at 3.1.

| Place | x, z | What |
| --- | --- | --- |
| Lift landing | 0.8 to 5.2, 10.2 to 14.7 | cold concrete; the steel door with the hatch at (3, 10.1) |
| Hall | 0 to 9, 0 to 10 | two tables laid for forty-one, serving hatch and mug rack north, bench and coats south |
| Kitchen | 0.4 to 7, -3.6 to -0.1 | the range faces the guests; food hoist at the west end |
| Boiler nook | 7.1 to 9.1, -2.2 to 0 | Gladys |
| Snug | 9 to 14, 0 to 10 | Kit's chart table, jukebox, round window, armchairs, darts and blackboard |
| Mr Lamb's office | 7.4, 8.1 | the desk of filing boxes; dominoes are played on it |
| Dobbs's cupboard | -2.6 to -0.1, 1.3 to 3.9 | dark and curtained until he is back |
| Bunk corridor | -7 to -0.1, 6 to 7.4 | bunks, washing, the cable-car door at the west end, its token slot beside it |
| Cable car | -13 to -7, 5 to 8.4 | behind that door; its shaft goes down to the west |
| Staff corridor | 10 to 11.6, -8 to -0.1 | the stairs up to the Heights and back down |

## Visits

`kettle.gd` works out the visit: come back to by the hoist it is the third; otherwise it is the second if the Kettle has already come in `Game.LEVELS`, else the first.
Come back to when cleared (`Game.looking`), it is the first while the story is in the Heights and the third after that. The lift on the landing (`ToStation`) goes back up to Station Nine.

| | First, `k1` | Second, `k2` | Third, `k3` |
| --- | --- | --- | --- |
| Arrives | through the front door, after `cs_kettle` | staff corridor | food hoist |
| Leaves | staff door up to the Heights, for three tokens (the cable car while the Heights are not built) | three tokens into the slot (`kettle_slot.gd`, flag `heights_paid`), then the cable car, with both in it | hoist, back to where the player left the Workings |
| Lights | half | most | all |
| Extra | something goes along the pipes, once, after about a minute of quiet | painted sign | cake, flags |

On the first visit people talk among themselves (`people/overheard.gd`, `chatter.overheard.k1`): after 16 s of peace Kit and Mr Lamb on the tokens and the cable car, once a game; then Olwen; then, after the thing in the pipes, Kit and Mr Lamb at the door. Never over a talk, a scene or another voice; interrupted, it comes again.

Going back (`WayBack`): the button by the staff door goes up to the Heights once they have been played, the one on the cable car down to the Workings, and the one on its cabin there comes up again (`kettle.gd`, `l2_workings.gd`).

The Workings ring the hoist's bell when the third fuse is in (`l2_supper`), once more some minutes later (`l2_supper_twice`), never in a fight, and then no more; the objective stays. Going up, or taking the lift instead, ends that (`l2_supped`).

Something pale climbs down past the round window, once a visit, for a player who stands looking out for five seconds.

What each thing changes: **record** all four records and turning coloured lights; **darts** and **dominoes** the games; **sourdough** the jar, bread, and toast on the menu;
**wool** knitting on the armchair; **stamp** APPROVED on everything; **kite** hangs over Kit's desk; **photo** in the frame by the staff door; **Dobbs** lights and opens the
cupboard and mends the window; **Anselm** props the nook.

## Where people work

Each `work` clip is made for furniture of one height (`models/people/<who>.json`), so the furniture follows the clip: Olwen stands on a duckboard (`COOK`) with a wide pan under her ladle, Mr Lamb's desk is `things.DESK` high, Kit draws on `ChartsFlap`, Dobbs has his receiver's dial 0.5 m before him, and Anselm knits in a chair (`seated`). Move one and the other has to go with it.

## The hoist in the Workings

The Workings has its own, an `Interactable` named `KettleHoist` that waits for the flag `kettle_hoist`. `FoodHoist.join()` finds it whenever a level starts, sets that flag and connects it: riding it saves at the nearest checkpoint (the office by the yard) and goes through to the Kettle with `Game.go_through()`, as every way back does. It does nothing during a fight.

Any other level can have one of ours: `L.node("FoodHoist", (x, y, z), yaw)`, back to a wall. The origin is where the player stands, facing it at +Z; the hoist is 1.5 m wide, 2.25 m tall and 1 m further on. It brings its own checkpoint.

## The measuring door

The opening from the hall to the bunk corridor is exactly 2.00 m high (`DOOR` in `layout.py`). On the board beside it are pencil marks at the heights in `docs/HEIGHTS_REGISTER.md`; Dobbs and Anselm have theirs once they are back, Marlow after being measured.
`MeasureDoor` (`people/measure_door.gd`) offers "Stand against the door" once a visit, while `chatter.measure.<visit>` has words. The player is turned round against the frame, Mr Lamb walks over from his desk, and whoever speaks is looked at. {fire} hurries a line, {interact} steps away; left early, it can be asked for again. Tully leaves the jukebox by `tullys_way` as soon as it begins and is beside Mr Lamb in time for his first line; when somebody hurries the words he hurries too, and the words wait for him (`Chat.not_yet`). His two poses here, standing tall and showing a foot, are in `models/gear/tully_door.glb` (`tools/gear/tully.py door`). With two players both see them come and go. Each of the two has a turn: Moss's own words first (`chatter.measure.moss`), which leave `measured_moss` and a mark with an entry; the words of a visit are for Moss only once Marlow has a mark. Heard to the end it sets `measured_<visit>` and `measured_marlow`, draws the mark, and enters everybody on the board in the register with `Game.measure`.

## Arrival

`cutscenes/cs_kettle.gd`: a knock, the hatch, Olwen's ladle held out through it in her own fist (`people/reaching_arm.gd`), the door, a moment to look, Mr Lamb, and the long form, which runs off the desk and across the floor and stays there.

## Kit's charts

`res://puzzles/charts/charts.tscn` (docs/PUZZLES.md) is Kit's desk. It stands at the marker `ChartsSpot`: on the floor, 1.3 m in front of its board, -Z towards the board, which backs on to the east wall. Kit works at its south end, on a flap of its own.
Solved, the thread of light runs between the three lighthouses, stands for a moment, and `charts_talk.gd` brings Kit to the corner of the board for the five lines of `chatter.charts.solved`: once, never when a save is loaded, and only when Kit is free and the player still near. The player may walk off.

## Views for judging the light

`build.sh views kettle` renders: arrive, hatch, whole, snug, window, jukebox, darts, lamb, boiler, tables, mugs, bunks, cupboard, landing, staff, kitchen, from_snug.

## Text for the copy editor

All drafts. Signs and notes are in `levels/kettle/layout.py`; search for the words.

**Objectives.** Get warm and eat. Then go upstairs to win three cable car tokens / See who's home. Then take the cable car down to the Workings / See who's home. Then take the food hoist back down.

**Prompts.** Held (the game prints "Hold" and the button first): to go up to Halden Heights / to put in three tokens / to ride up to the Kettle (the reusable hoist; the Workings' own says "Ride up to the Kettle") / to go back down to the Workings.
Shut: The way to the Heights is shut / The cable car takes three tokens / on the hoist visit, at both doors: Take the food hoist in the kitchen. Stand against the door / Go on / Step away /
Ring for attention / Play darts / Find the box of darts. Somebody borrowed it. / Play dominoes with Mr Lamb / Play "..." / Turn it off / Work at the bench

**Meals.** Choose one, then: Soup: 10 extra health for the next level. Strong tea: dash again sooner in the next level. Toast: one more injector, wrapped in a napkin.

**Records.** Halden Holiday (worn; it plays from the first visit, the other three once the record is back), The Tinned Pea Waltz, Down the Shaft and Up Again, Last Lift Home.

**Darts and dominoes.** Three darts. / Your best is N / Olwen has N / The best on the board / Your best yet / Your turn / Mr Lamb is thinking / Nothing fits / Which end? /
You win by N. Total wins: N / Choose end / Mr Lamb's, by N. He has written it down. / A draw. There is a form for that.

**Ways.** CABLE CAR Down to the Workings. Three tokens. No stairs. / HALDEN HEIGHTS Upstairs for games and prizes

**Hall.** Menu: TODAY Pea soup, TOMORROW Soup, of peas, SUNDAY See tomorrow. / PLEASE RETURN PLATES. WE ARE COUNTING. / RESERVED Night shift / WIPE YOUR FEET. Yes, you. /
WASH YOUR HANDS, MIND YOUR HEAD, NO MONSTERS / Clock wrong by 4 hours 10 minutes. Nice to know. / LOST One accordion. FOUND Peace and quiet. /
ROTA Washing up: Lamb, Drying up: Lamb, Supervision: Lamb / Whoever is whistling: please stop. Whoever stopped: please start again. / CHESS CLUB is cancelled until I have an opponent. K. / CHESS CLUB is back on. He cheats. K. /
(under "Warm walls") They are, though. / forty-one names on the mug rack, IRI (Dr Vance) among them; from the second visit the spare hook says MAR (after `olw_08`) / GROWTH CHART (peas) / Please water. Please do not talk about the sun.

**Measuring door.** MEASURING. C. LAMB. For the coffins (crossed out) lifejackets / OLWEN 1.68 day 2 / Kit 1.91 (1.95!!) / C. LAMB 1.62 day 2 / 1.65 in the wellington / Tully 1.30 / DISPUTED. T. / second visit: Tully 1.305 / Dobbs 1.79 when I joined / Dobbs 1.74 / ANSELM 2.04 (door 2.00) / MARLOW 1.98 / apart from the rest: Dr V. 1.70 (mark kept)

**Kitchen and nook.** FED TODAY: 3, then lost count, then everyone / PEAS / PEAS (OTHER) / NOT PEAS / HER NAME IS GLADYS. BE CIVIL. / 1. Tap her twice. 2. Apologise. 3. Stand back. / HOLDS. A.

**Snug.** WAYS OUT 1. Up 2. Not up / YESTERDAY'S CLOSURES Heights: weather, Mast: gulls, Cable car: Tuesday / Please do not wave at it. It waves back. / Mended. Do not lean. Do not breathe on. D. /
DO NOT KICK IT. It remembers. / IT STARTED IT. T. / T. ONLY / No wardens. No Lambs. / NO THROWING AT THE POSTER. (It is a very good poster.) / Space reserved. / TO BEAT

**Kit's theories,** one more each visit, the last one crossed out. THE THUMP: Secret railway. Every 9 seconds. Q.E.D. / Not a railway. Very big clock. Q.E.D. / Not a clock. Waterwheel, 31 m. Q.E.D.

**Mr Lamb.** RING FOR ATTENTION. Attention is limited. / MR LAMB Acting Everything / FORMS A Arrivals, B Departures, C Regrets, D More forms / DAYS SINCE LAST INCIDENT 0 (pending) / APPROVED

**Bunks and cupboard.** OLWEN Knock. Then think. Then knock again. / NIGHT SHIFT SLEEPING / NIGHT SHIFT STILL SLEEPING. We have checked. / This bunk: KIT. That bunk: also Kit (books) / TO THE CABLE CAR /
ON AIR. Back in ten minutes. D. / 143 days / Eleven minutes. Let us not make a thing of it. D.

**Landing and staff corridor.** CANTEEN 2 / LIFT Up and down. Never at the same time. / TO THE HEIGHTS Hats on. Hold everything. / STAFF ONLY (we are all staff now) / Umbrella: do not. We have lost two umbrellas and Umbrella Dave.

## Lines proposed for script.json

Not added. There are no words yet for the moment on the pipes, nor for when a survivor has said everything:

- After the scratching, first visit. **Olwen:** "Pipes." **Kit:** "That's what I said last time." **Olwen:** "And you were right last time."
- Lamb, when the player wins at dominoes: "I shall need that in writing." When he wins: "I take no pleasure in it. I'm noting that I take no pleasure in it."
- Olwen, choosing a meal: soup "Mind, it's hot." tea "That'll put you on your feet." toast "Don't tell Lamb it's real."
