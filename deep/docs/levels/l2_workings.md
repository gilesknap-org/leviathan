# Level 2: The Workings (`l2_workings`)

Brief from the director. The builder extends this file with the map, routes, encounters, pickups and secrets.

**Feeling.** Too big, too old. Human engineering clinging to something that was here first. Warm lamps against black
depth; wet red walls that sweat. **Landmark:** the Bore, a 40 m wide, 60 m deep vertical shaft with a dead lift gantry
down the middle, ribbed all the way by huge pale arches. You see your destination on the first step and spend the
level reaching it.

**Flow.** Arrive by lift at a balcony over the Bore (quiet, the view). Hub: the marshalling yard on a ledge halfway
round, with Tully's safe room and bench. The lift needs three fuses, in any order, from three spurs:
1. **East Face.** Newest cutting. Drill rigs, amber seams, a face that has bled and closed over its own paint marks.
   Hosts and skitters among machinery you can switch on: a running drill rig kills whatever is dragged into it.
   Holds the **Breacher** near the entrance.
2. **Timber Store.** Old timbered galleries, tight, creaking, many crossings and crawlways, breakable walls, two storeys
   overlapping. First spitters, whose acid eats the props: fights change the room. Stalker hunting between two exits.
3. **The Sump.** Flooded red-brine pump galleries, waist deep, slow. Pump Four is here, dismantled and rusted:
   `cs_pump_four`. First warden: seen killing parasites on the far side of a grating, then met.
Each spur loops back to the hub by a different, higher or lower way and gives a new view into the Bore. The **grapple** is
in the second spur you finish (place it in all three behind the objective, given once) and opens hub shortcuts, the
arch tops and four secrets.

**Finale.** The lift platform descends through the Bore, stops at the arena floor: the **Foreman** (`cs_foreman`).
Ring arena with pillars, two raised galleries, grapple points above, power switches that swing the crane load into him.
Then the lift falls through the last ribs (`cs_lift`).

**Clues.** Arches evenly spaced in pairs, shrinking towards one end. The healed cut (iri_03 beside it). Brochure for the
"First People's Temple". Company thermometer signs, hotter the deeper you go. Wardens carry parasites away. Miners' tally
of the thump that stops matching Pump Four's maintenance log.
**Recordings:** iri_03, dunmore_01, dunmore_02, iri_04. **Direct lines:** d2_hub, d2_grapple, d2_spitter, d2_boss (for two d2_boss_two, without the grapple d2_boss_bare: both on the last of the ride down), d2_store_two, d2_hoist_two.


---

# As built

Coordinates are metres with the Bore at the origin, north -Z. Angles round the Bore: 0 south (the yard), 90 east, 180 north.

```
 y  12  Upper Landing (NW, -135) ── balcony over the Bore
         │ path behind the west wall: crack window (y 10), secret 1, timber bridge overhead (y 6.6)
     9.7  boards on arch 3, east side  <── return from East Face        (drop by containers 5.2 / 2.6 to the yard)
     4.2  boards on arch 4, west side  <── return from Timber Store     (drop 2 m to the yard)
     0  MARSHALLING YARD (hub, south) ── bridge ── LIFT in the gantry ── grapple only: north crevice
         │ west: Timber Store     │ east: haulage tunnel, Blasting Store, East Face     │ south: incline
    -9.6  lower ledge  <── culvert from the Sump ; stair round the arch tips up to the yard
   -10.2  THE SUMP (brine to the waist)
   -36  LIFT FLOOR: six pillars, two galleries at -31.6, two swinging loads
   -62  end of the ride
```

Arrival is by cable car from the Kettle: its cabin stands behind the balcony, its rope goes up a shaft too steep to climb.

Maps of every floor: `l2_workings_{arrival,upper,yard,sump,lift_floor}.png`.

With the third fuse in, the bell of the food hoist rings in the yard, and objective and bearing lead to it as well as to the lift. Nobody has to go; `l2_supped` ends it.

**Critical path.** Landing, path, yard, three spurs in any order, fuse board, lift, Foreman, lift. Every spur leaves by a different
door from the one it was entered by, at a different height, with a new view of the Bore: East from above, Timber from the west at
head height, Sump from below with the arch tips passing beside the stair and the lift floor visible underneath.

**Ways back.** The lift goes up again (`lift_ways.gd`): Up stands across the deck from the lever that takes it down, and there is a call on the
bridge and one on the south-east leg below. Two ride together, or one calls it, so nobody is left at the wrong end. It turns back within 3 m for
whoever stepped off, and stands still while the Foreman is fought. Up in the yard the game is saved and `l2_riding` is off again; when he
is beaten both controls answer, and only Down from the lift floor ends the level. For two the Timber Store gets a ladder (`pair_store.gd`, `l2_store_ladder`)
once both have been on the top deck, or once the one who plays on alone has. The ends of the east and west boards have none: a ladder there would open two spurs from behind.

**Landmark.** The gantry with cold light falling down it is seen from the first step, both returns, the yard, the bridge, the ledge and
the lift floor. Each fuse lights a third of its lamps, so progress shows from everywhere.

## Quiet rooms

- **`switchyard`** (main route), door at (39.8, 0, 47), reached by its own tunnel from the south-east corner of the yard. It is the first half of the Sump spur: three full tubs and
  their spilled props stop the head of the incline, and flag `puzzle_switchyard` takes them away. The player can still take the spurs in any order. The Sump gave up its landing
  fight, one of two waves at the Pump House and one skitter in the culvert to pay for it. The culvert is bolted from the Sump side (`l2_culvert`), so the back stair is no way in.
  The switchyard's door is sealed while there is a fight in the yard, and no enemy starts within 14 m.
- **`post_2`** (optional), door at (-1, 0.2, -38), behind the swept crevice on the far side of the Bore. Its yellow lamp shows from the yard and the bridge from the first visit;
  the hook is the way over. Nothing else depends on it.

Both load `res://puzzles/<id>/<id>.tscn` when it exists; until then a stand-in with a switch.

## The lighter half

- **The hoist to the Kettle** stands beside the safe room at (2.1, 0, 39.7): `KettleHoist`, an `Interactable` that says "Out of order" until flag `kettle_hoist` is set. Nothing on this branch sets it: the Kettle has to. Connect its `used` signal to change level.
- **Anselm** hides behind boards in the south wall of the timber store, (-65.6, 0, 54.6). A thread of red wool leads there. Once the store is quiet (`l2_store_quiet`) he can be knocked up:
  he speaks (`chatter.anselm.found`, ans_01), the boards come down, and he sits and knits. The first press talks to him (`store`), the second tells him of the Kettle (`tell`, flag `saved_anselm`): with his answer come 3 amber, an injector, 8 shells and 24 rivets. Whoever stays can talk to him once more (`told`); he goes when nobody is near or watching.
  His model is loaded from `res://models/people/anselm.glb` when it exists; until then a stand-in sits there.
- **Keepsakes:** the basket of wool, `keep_wool`, in *Behind the fall*; the dominoes, `keep_dominoes`, in *Night shift*.

## No bare places (docs/DRESSING.md)

Rooms first: the back half of the yard has a roof 3 m lower than the front, where it opens on the Bore; the terrace roof came down 2 m; a rock pillar splits the pit; timber trusses cross the store.
Then sets, all in `crews.py` or the shared `sets.py`: tea break, drill crew, tubs, welding, end of shift, timbering, survey camp, stores, evacuation, wet gear, nook, growth, shell bank, roof fall.
Every tunnel has pit props or steel sets, an air pipe and cables. The Bore itself, its bridge and its stairs are the one place left empty on purpose.

## Fights

| Where | Who (Standard) | Room and ways out |
| --- | --- | --- |
| Path (tease) | 2 skitters | open cave under the timber bridge; one of three holes |
| Blasting Store | 1 host, playing dead beside the Breacher | teaches point-blank shells |
| East pit | 3 skitters, then 2 hosts + 1 | five entrances on three levels, rig 1 can be started from the bench, barrels |
| East terrace | 1 host, then 2 skitters, then host + skitter | rig 2 in the middle, drop back to the pit |
| The healed cut | 4 skitters and a host once the fuse is out | the only way back is through them |
| Timber b3 | 1 host | |
| Timber b2 | 1 spitter down a lit 12 m gallery, then 2 skitters behind | first meeting, alone, with props either side |
| Store | spitter + 2 skitters, 2 hosts + 1, spitter + 1 | floor and deck, stacks for cover, four props that acid brings down |
| Upper galleries | 1 stalker walking a round between two exits | can be crept past |
| Timber way out | 3 skitters | |
| Tank, behind bars | a warden kills four skitters and leaves | nobody is in danger; it takes no notice of the player |
| Settling hall | the warden, in brine | wide room, barrel, tank to circle; can be run past. It sleeps until the player is in the hall |
| Pump House | 2 hosts + 1 spitter | starts when the fuse comes out; three doors |
| Culvert | 2 skitters | |
| Yard | after fuse 1: 3 skitters, 2 hosts + 1; after fuse 2: 2 hosts + spitter, 4 skitters | the hub is not safe for ever; the office is |
| Lift floor | Foreman Dunmore | pillars stop his charge, loads and grapple points above |

Quiet stretches: the landing, the first visit to the yard, the switchyard, the incline and the brine below it, the tank, Pump Four, all three returns to the Bore, the ride down.

## Secrets (8)

1. *Long lunch*: boards across a side passage of the first path. 2. *Behind the fall*: a rock fall in the haulage tunnel with a barrel beside it.
3. *The man who counted*: a crawl from a dead end of the Timber Store. 4. *Dry socks*: under a low arch behind the Pump House, by wading.
With the hook: 5. *Surveyor's perch* on the second arch. 6. *Head for heights*, the winch house at the top of the gantry, from the perch.
7. *Swept up*, the crevice opposite the yard: a tidy heap of dead skitters (the hook on the gantry is the way back). 8. *Night shift*, a hollow over the yard.

## Clues, each with its innocent explanation

Arches in pairs, every 5.50 m, each a shade smaller than the one above (the survey note, `cs_lift`): old masons. The cut that closes (paint line,
progress sheet, iri_03): a bad tape. Rock temperature 24.1, 29.6, 33.2, 35.4, and 37.0 at the bottom: normal for the depth. The thump that does not
stop when Pump Four does (tally, chalk, Orme's memo, `cs_pump_four`): another pump. Wardens tidy up (tank, heap, iri_04). A breeze that goes in and out.

## Workings of the level

`layout.py` carves; `steel.py` + `parts.py` build; `dress.py` lights and dresses; `play.py` fills; `settle.py` sets loose things on the real floor;
`signs.py` + `materials.gd` make the signs. `crews.py` holds this level's sets (who worked where), pit props and pipes along the tunnels, and roof trusses, on top of the shared `sets.py`; `quiet.py` the puzzle rooms; `friends.py` the cable car, hoist, Anselm and keepsakes; `scans.py` the scanned cliffs (big rooms only, and none where the rooms for two will go: COOP_STORY.md); `yardfloor.py` ballast, spill and the puddle. Scripts: `l2_workings.gd`, `workings_lift.gd` (three stops), `lift_ways.gd` (Up and the calls), `skip_swing.gd` (loads), `timber_prop.gd`
(props that acid or a blast brings down with the roof), `warden_show.gd` + `show_warden.gd` (the tank), `barrier.gd` (tubs, culvert grating), `tank_grate.gd` (the end of the tank's grating, and out with whoever is behind it), `anselm.gd`, `keepsake.gd`. The grapple appears in whichever spur is finished second.

Flags: `l2_seen_yard`, `l2_fuse_{east,timber,sump}`, `l2_carrying`, `l2_fitted_*`, `l2_power`, `l2_riding`, `l2_rig1`, `l2_rig2`, `l2_pump_seen`, `l2_tank_seen`, `l2_foreman_dead`, `l2_met_foreman`, `l2_store_quiet`, `l2_store_ladder`, `l2_culvert`; shared: `puzzle_switchyard`, `puzzle_post_2`, `saved_anselm`, `keep_wool`, `keep_dominoes`, `kettle_hoist`.

**Checkpoints:** the office, pit, bench, store, Sump landing, Pump House, after each fuse is fitted, and the lift floor as the lift stops. The level also saves on coming into the yard with a fuse, before the fight there, and after the boss (`keep_progress`). Each brings health up to 60 to 90, so nobody is saved half dead.

**Tests:** `test/walk.gd` plays the level from arrival to exit with a bot (`calm=1` cannot be hurt; without it the bot tries again from its checkpoint, as a player would). `test/pieces.gd` uses the puzzle doors,
tubs, bolt, fuse board, drills, hoist, Anselm, keepsakes and the four secrets that need the hook, and says which failed.

The spitter, the stalker, the terrace and the Warden are asleep and switched off until the player is near (`SLEEPERS`). A fall into the Bore costs 25 health and returns the player to the last firm footing, a body's width in from the edge. So does trying for four seconds to get on in one place on the rock of its wall, off every path (standing still does not count, the arches are for looking round from): there are hollows in it that nobody walks or jumps out of.

## Texts

Made by `texts.py`; edit the sources, not this list.

**Places:** Upper Landing; Marshalling Yard; East Face; Timber Store; The Sump; Lift Floor.

**Secrets:** Long lunch; Behind the fall; The man who counted; Dry socks; Surveyor's perch; Head for heights; Swept up; Night shift.

**Objectives:** Reach the lift; Take the lift down; Take the fuse to the lift; Find a way further down; Take the last fuse to the lift; One more fuse; Two more fuses.

**Prompts:** Call the lift; Check the lift fuses; Draw the bolt; Fit the lift fuses; Knock; No power; Out of order; Push; Ride up to the Kettle; Somebody is holding their breath in there; Start the drill; Swing the load; Take the Sump fuse first; Take the basket of wool; Take the dominoes; Take the lift down; Tell Anselm about the Kettle; Use the Switchyard engine to move the trucks. **Notices:** Anselm is on his way to the Kettle; The Kettle will want that. **Items:** Fuse.

### Signs and marks

- `w_workings`: THE WORKINGS / MIND YOUR HEAD. MIND THE EDGE. MIND DUNMORE.
- `w_east`: EAST FACE / AMBER PAYS DOUBLE. SWEAT IS FREE.
- `w_timber`: TIMBER STORE / KNOCK BEFORE YOU LEAN
- `w_sump`: THE SUMP / WADERS ARE A PRIVILEGE
- `w_lift`: LIFT  ALL LEVELS / MAXIMUM LOAD: 12 MEN OR 1 DUNMORE
- `n_fuses`: LIFT OUT OF ORDER / Three fuses have been borrowed. / East Face.  Timber Store.  Sump. / Whoever has them, put them back. / Dunmore
- `n_drill`: RUNNING DRILL / Keep hands, hoses and / Petrie well clear. / It does not stop for lunch.
- `n_tank`: SETTLING TANK / Do not open the grating. / Do not feed it. / There is nothing in there.
- `n_load`: SUSPENDED LOAD / Nine tonnes on a hook. / Nobody stands under it twice.
- `n_measure`: TAPE MEASURES / Sign for your tape. / They do NOT shrink. / Stop asking.
- `w_kettle`: THE KETTLE / SOUP OR PASSENGERS. NOT BOTH.
- `n_skyline`: HALDEN HEIGHTS SKYLINE / We hope you enjoyed the ride. / Please take your hats, bags / and children with you.
- `n_nobody`: NOBODY IN HERE / Just wood. / Please try somewhere else.
- `w_switch`: SWITCHYARD / WHAT GOES IN MUST BE SORTED OUT.
- `w_fuse`: FUSE BOARD / FIT ALL THREE HERE
- `n_incline`: THIS IS AN INCLINE / It is not a siding. / Whoever left these here, / the Switchyard is that way. / Dunmore
- `t_24`: 24.1 / Cosy, isn't it? / Normal for the depth.
- `t_29`: 29.6 / Normal for the depth. / Shirts stay on.
- `t_33`: 33.2 / Normal for the depth. / Drink water.
- `t_35`: 35.4 / Normal for the depth. / Not that water.
- `t_37`: 37.0 / Hasn't moved in nine years. / Gauge is probably stuck.
- `c_measure` (painted): Mon  4.0 m / Wed  3.6 / Fri  3.0 / TAPE?!
- `c_cut` (painted): CUT TO / HERE  4 m
- `c_nine` (painted): Pump 4: one every 9 sec / same all night / Orme stopped it Tues / for the noise / one every 9 sec
- `c_sorry` (painted): SORRY
- `c_dunmore` (painted): BACK TO WORK / BACK TO WORK / BACK TO WO
- `p_temple` (poster): THE FIRST PEOPLE'S / TEMPLE / Carved by hand! Nobody knows whose. / Tours every second Sunday. Bring a jumper.
- Name plates (`names.py`): SHIFT OFFICE, BLASTING STORE, PUMP HOUSE, UPPER LANDING, and MARSHALLING YARD on every way back.
- Shared signs used: chalk_arrow, chalk_count, chalk_goodnight, noticeboard, poster_amber, poster_down, poster_pump_four, poster_sleep, poster_tidy_shaft, sign_days, sign_no_flame, sign_shaftdanger, sign_stake_progress, sign_stake_walls, sign_warm, sign_wet_floor, tally, tally_many

- `sign_pump4` (shared, on the dismantled pump): ABOUT THAT THUMP / It is Pump Four, five levels down. / It is meant to do that. / Kindly stop ringing Maintenance. / H. Orme, Chief Engineer. The five thermometers all say ROCK TEMPERATURE and show a degree mark.

### Logs

**Visitors' leaflet** (`LogBrochure`)

> THE FIRST PEOPLE'S TEMPLE
> 
> Stand on the balcony and look down. Those arches were old when the pyramids were a quarry. Each is a single piece. No tool marks have been found, and we have looked, with tools.
> 
> Who carved them? Why in pairs? Where is the door?
> 
> Please keep left. The gift shop is now Explosives.

**To whoever has the fuses** (`LogLift`)

> Three fuses out of my lift. Three.
> 
> East Face took one for the rig. Timber Store took one because it wasn't nailed down. Orme has the third in the Sump and will not say why.
> 
> The lift stays where it is until I get them back. I am not walking down.
> 
> Dunmore

**Drivers, please note** (`LogYardRules`)

> Trucks have been rolling into the Bore on their own again.
> 
> The yard is level. I have checked it with a bubble. It is level every time I check it.
> 
> Chock your wheels.

**East Face, progress sheet** (`LogMeasure`)

> Mon: advanced 4.0 m. Good clean face.
> Wed: remeasured, 3.6 m. Who let Petrie hold the tape?
> Fri: 3.0 m. New tape. Same Petrie.
> 
> Paint a line on the wall. Then we will see who is moving what.
> 
> Mon: cannot find the line.

**Scratched on a plank** (`LogTally`)

> Night 1. One thump, count of nine, another. That's Pump Four, says Orme.
> Night 9. Same. You get used to it.
> Night 14. Pump off for new seals. No thump at tea. Good.
> Night 14, later. There it is.
> Night 15. Went and looked. Pump is in bits on the floor.
> Night 15. One thump. Count of nine.
> 
> There must be another pump.

**Timber Store, notice to all shifts** (`LogTimber`)

> Props are going soft from the bottom up. It is not rot. Rot does not smoke.
> 
> If a prop has a yellow foot, do not stand by it, do not lean on it, and do not kick it to show the new lad.
> 
> We order forty a week. We are using sixty.

**Pump Four, service tag** (`LogPump`)

> Stripped for seals. Seals on order.
> 
> H. Orme
> 
> Below, in pencil: STILL on order.
> Below that, in another hand: eleven years, Harold.

**H. Orme, to the Director** (`LogOrme`)

> Pump Four has not turned since I took it apart. One to Three whine. They do not thump.
> 
> Next time somebody asks, give them this sheet.
> 
> It will be the tide in the lower cisterns. I have not been to look. The brine is up to my waist and it is warm.

**Lift floor, last shift** (`LogFloor`)

> Petrie first. Then Holt and both the Finches. They don't shout. They go on working.
> 
> Dunmore put the cutting suit on this morning to have it out with them. He has been stood at the back of the cave since dinner with his face to the wall.
> 
> He is still cutting. There's nothing left there to cut.

**Contractor's timesheet** (`LogLunch`)

> Mon 8 hrs. Tue 8 hrs. Wed 8 hrs.
> Thu 8 hrs. Fri 8 hrs.
> 
> Boarded up the side passage as instructed. Found it comfortable. Did not say which side of the boards I was on.

**Found this place first** (`LogDry`)

> It is dry, it is warm, and nobody asks you anything. I bring my sandwiches.
> 
> Put your mug down. Count the seconds between ripples.
> 
> The pumps, I suppose.

**Survey note, arch spacing** (`LogPerch`)

> Arch to arch, top to bottom: 5.50 m. Every one. I would sack a mason who was that regular; nobody is that regular.
> 
> Each pair is a shade smaller than the pair above it. Drawn on paper it looks like something, and I cannot think what.
> 
> Charged the Heritage people for a second day.

**Holt's diary** (`LogNight`)

> You can see the whole yard from here and Dunmore cannot see you.
> 
> Worked out why I sleep better down here than up top. It's the breeze in the big shaft. In for a bit, out for a bit. Mum's house had a clock like that.

