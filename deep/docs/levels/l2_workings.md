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
**Recordings:** iri_03, dunmore_01, dunmore_02, iri_04. **Direct lines:** d2_hub, d2_grapple, d2_spitter, d2_boss.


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

Maps of every floor: `l2_workings_{arrival,upper,yard,sump,lift_floor}.png`.

**Critical path.** Landing, path, yard, three spurs in any order, fuse board, lift, Foreman, lift. Every spur leaves by a different
door from the one it was entered by, at a different height, with a new view of the Bore: East from above, Timber from the west at
head height, Sump from below with the arch tips passing beside the stair and the lift floor visible underneath.

**Landmark.** The gantry with cold light falling down it is seen from the first step, both returns, the yard, the bridge, the ledge and
the lift floor. Each fuse lights a third of its lamps, so progress shows from everywhere.

## Fights

| Where | Who (Standard) | Room and ways out |
| --- | --- | --- |
| Path (tease) | 2 skitters | open cave under the timber bridge; one of three holes |
| Blasting Store | 1 host, playing dead beside the Breacher | teaches point-blank shells |
| East pit | 3 skitters, then 2 hosts + 1 | five entrances on three levels, rig 1 can be started from the bench, barrels |
| East terrace | 1 host, then host + 2 skitters, then 2 hosts | rig 2 in the middle, drop back to the pit |
| The healed cut | 4 skitters and a host once the fuse is out | the only way back is through them |
| Timber b3 | 1 host | |
| Timber b2 | 1 spitter down a lit 12 m gallery, then 2 skitters behind | first meeting, alone, with props either side |
| Store | spitter + 2, hosts 2 + 2, spitter + 1 | floor and deck, stacks for cover, four props that acid brings down |
| Upper galleries | 1 stalker walking a round between two exits | can be crept past |
| Timber way out | 3 skitters | |
| Sump landing | 2 skitters | dry ground against waist-deep brine |
| Tank, behind bars | a warden kills four skitters and leaves | nobody is in danger; it takes no notice of the player |
| Settling hall | the warden, in brine | wide room, barrel, tank to circle; can be run past |
| Pump House | 2 hosts + 1, then spitter + 2 | starts when the fuse comes out; three doors |
| Culvert | 3 skitters | |
| Yard | after fuse 1: 3 skitters, 2 hosts + 1; after fuse 2: 2 hosts + spitter, 4 skitters | the hub is not safe for ever; the office is |
| Lift floor | Foreman Dunmore | pillars stop his charge, loads and grapple points above |

Quiet stretches: the landing, the first visit to the yard, the incline, the tank, Pump Four, all three returns to the Bore, the ride down.

## Secrets (8)

1. *Long lunch*: boards across a side passage of the first path. 2. *Behind the fall*: a rock fall in the haulage tunnel with a barrel beside it.
3. *The man who counted*: a crawl from a dead end of the Timber Store. 4. *Dry socks*: under a low arch behind the Pump House, by wading.
With the hook: 5. *Surveyor's perch* on the second arch. 6. *Head for heights*, the winch house at the top of the gantry, from the perch.
7. *Swept up*, the crevice opposite the yard: a tidy heap of dead skitters. 8. *Night shift*, a hollow over the yard.

## Clues, each with its innocent explanation

Arches in pairs, every 5.50 m, each a shade smaller than the one above (the survey note, `cs_lift`): old masons. The cut that closes (paint line,
progress sheet, iri_03): a bad tape. Rock temperature 24.1, 29.6, 33.2, 35.4, and 37.0 at the bottom: normal for the depth. The thump that does not
stop when Pump Four does (tally, chalk, Orme's memo, `cs_pump_four`): another pump. Wardens tidy up (tank, heap, iri_04). A breeze that goes in and out.

## Workings of the level

`layout.py` carves; `steel.py` + `parts.py` build; `dress.py` lights and dresses; `play.py` fills; `settle.py` sets loose things on the real floor;
`signs.py` + `materials.gd` make the signs. Scripts: `l2_workings.gd`, `workings_lift.gd` (three stops), `skip_swing.gd` (loads), `timber_prop.gd`
(props that acid or a blast brings down with the roof), `warden_show.gd` (the tank). The grapple appears in whichever spur is finished second.

Flags: `l2_seen_yard`, `l2_fuse_{east,timber,sump}`, `l2_carrying`, `l2_fitted_*`, `l2_power`, `l2_riding`, `l2_rig1`, `l2_rig2`, `l2_pump_seen`, `l2_tank_seen`, `l2_foreman_dead`.

## Texts

Made by `texts.py`; edit the sources, not this list.

**Places:** Upper Landing; Marshalling Yard; East Face; Timber Store; The Sump; Lift Floor.

**Secrets:** Long lunch; Behind the fall; The man who counted; Dry socks; Surveyor's perch; Head for heights; Swept up; Night shift.

**Objectives:** Reach the lift; Take the lift down; Take the fuse to the lift; Find a way further down; Take the last fuse to the lift; One more fuse; Two more fuses.

**Prompts:** Fit the fuse; Go down; Let the load go; No power; Start the drill; Three fuses missing. **Items:** Fuse.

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
- `n_measure`: TAPE MEASURES / Issued against signature. / They do NOT shrink. / Stop asking.
- `t_24`: 24.1 / Cosy, isn't it? / Normal for the depth.
- `t_29`: 29.6 / Normal for the depth. / Shirts stay on.
- `t_33`: 33.2 / Normal for the depth. / Drink water.
- `t_35`: 35.4 / Normal for the depth. / Not that water.
- `t_37`: 37.0 / Hasn't moved in nine years. / Gauge is probably stuck.
- `c_measure` (painted): Mon  4.0 m / Wed  3.6 / Fri  3.0 / TAPE?!
- `c_cut` (painted): CUT TO / HERE  4 m
- `c_nine` (painted): Pump 4: one every 9 sec / same all night / Orme stopped it Tues / for the noise / one every 9 sec
- `c_dunmore` (painted): BACK TO WORK / BACK TO WORK / BACK TO WO
- `p_temple` (poster): THE FIRST PEOPLE'S / TEMPLE / Carved by hand! Nobody knows whose. / Tours every second Sunday. Bring a jumper.
- Shared signs used: chalk_arrow, chalk_count, chalk_goodnight, poster_amber, poster_down, poster_sleep, sign_days, sign_shaftdanger, sign_warm, tally, tally_many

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
> East Face have one, because their rig blew theirs. Timber have one, because Timber will take anything that is not nailed down. Orme has one in the Sump and will not say why.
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

> I am asked once a week to do something about the thump.
> 
> Pump Four has not turned since I took it apart. Pumps One to Three make a whine, not a thump. I have written this down so that when somebody asks again I can hand them the paper.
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
> Put your hand flat on the back wall and wait. It is like holding somebody's wrist.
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

