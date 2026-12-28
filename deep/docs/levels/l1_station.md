# Level 1: Station Nine (`l1_station`)

**Feeling.** Dread, with a few warm lamps to be sorry to leave. **Landmarks:** the lighthouse beam outside, rain falling through the canteen roof
inside, the lit far wall of the shaft below.

Built by `build.sh level l1_station` from `layout.py`; writing in `texts.py`; logic in `l1_station.gd`, which also puts back whoever is held in a cleft of the western headland (`core/level/held_fast.gd`); the waltz from `sounds.py`. North is -Z.
Maps: [surface](l1_station_surface.png), [ground floor](l1_station_ground.png), [below](l1_station_below.png), [the shaft](l1_station_deep.png).

Pictures, on High: [the jetty](../art/l1_jetty.jpg), [the front door](../art/l1_front.jpg), [the lighthouse](../art/l1_lighthouse.jpg), [the canteen](../art/l1_canteen.jpg), [from its balcony](../art/l1_canteen_balcony.jpg), [the workshop](../art/l1_workshop.jpg), [the service tunnel](../art/l1_service_tunnel.jpg), [the overlook console](../art/l1_overlook_console.jpg), [the pump hall](../art/l1_pump_hall.jpg), [the survey gallery](../art/l1_survey_gallery.jpg), [candlelight under the landing](../art/l1_candlelight.jpg), [the door at the bottom](../art/l1_kettle_door.jpg).

## Route

```
 boat -> jetty (jump the break) -> yard -> airlock -> reception (spanner) -> CANTEEN, the hub
                                                                             |      |      |
                                                              dormitories <--+      |      +--> workshop (rivet gun)
                                                              breaker 1             |           breaker 2, up on the gantry
                                                                      service tunnel, by the ladder; breaker 3
                                                                                    |
                         safe room (bench) <- ladder up <---------------------------+
                                |
             overlook -> PUMP HALL: main switch, cs_power, the big fight -> BOILER ROOM (quiet puzzle) -> back to the overlook,
                                |                                                                          the shaft door has thawed
             stairs down the shaft (listening post 1, a yellow lamp off the first landing) -> survey gallery (the arch, a stalker) -> lift station -> cs_descent -> a warm door
```

The breakers can be thrown in any order. Each opens a way back to the hub: the dormitory stair to the canteen balcony, the workshop bridge to the same
balcony, and the ladder into the safe room. Main power also opens a rock passage from the workshop to the pump hall.

| Flag | Set by | Opens |
| --- | --- | --- |
| `l1_dorms`, `l1_shop`, `l1_tunnel` | the three breakers | that wing's lamps and its way back |
| `l1_second` | any two breakers | the ambush in the hub |
| `l1_breakers` | all three | pump hall door, main switch |
| `l1_power` | main switch | workshop back door, every lamp |
| `l1_awake` | end of `cs_power` | the pump hall fight |
| `l1_pumps_clear` | the pump hall fight | boiler room door, under the switch gallery |
| `puzzle_boiler` | the boiler puzzle | shaft door |
| `puzzle_post_1` | the listening post | nothing here: Vance's first phrase |
| `l1_lift` | lift switch | `cs_descent`, end of level |

**Names.** `names.py` hangs the Zones' own titles over every door, on both sides, and on boards across the corridor junctions. They name places; they do
not lead. A breaker is known by its own frame, lamp and light, in its circuit's colour, by its hum and by one BREAKER label. Which rooms are still
to do stands in the objective; Tab and the map do the rest.

**The first weapon.** `DoorHub`, out of the reception, is jammed until the spanner frees it (`JammedDoor`), so nobody meets the first skitter with empty hands.
The spanner lies on the desk under its own lamp. That first skitter holds back a little and is slower to strike (`shy`, `slow_to_strike`). Whoever leaves
the workshop without the rivet gun finds a second one in the pump hall.

**Saves.** One lies at the door of the common room, of the workshop, on the workshop's gantry and at the tunnel's valves, each a few steps before a breaker or the gun
brings on a fight. After a death the player has at least `Game.RETRY`: 75 health, an injector, 40 rivets with the gun; on Nightmare half health and nothing else.

**Quiet places.** `Puzzle_boiler` and `Puzzle_post_1` load `res://puzzles/<id>/`; both real rooms are in. Each lays its own steel sill over the gap the cave leaves outside its door, and saves the game when solved. The boiler room opens only after the pump hall
fight, and nothing is left alive near it; the post has no enemy within 14 m.

**The ending.** The lift stops at the first landing. `cs_descent` rides down a dark well to a shut steel door with warm light round its edges, a doormat,
two pairs of boots, bunting made of hazard tape and a waltz playing behind it. The waltz can just be heard from the lift platform. It is the way into the
Kettle, whose own scene (`cs_kettle`) starts at this door.

## Fights

| Where | Who | Starts | Shape of the space |
| --- | --- | --- | --- |
| Washroom | 1 skitter, waiting | noticed | small room off the dormitory passage, one door |
| Common room | 2 skitters, 1 host | dormitory breaker | tables to circle; they come through the torn wall and two doors. Without the rivet gun the host stays away |
| Workshop | 2 skitters; then 2 and a host | taking the rivet gun | machines for cover, gantry 4 m up, three ways in |
| Canteen | 3 skitters; then a host and a skitter | the second breaker | balcony on two sides, ladder hole, three doors |
| Service tunnel | host; then 2 skitters | the bend | knee-deep water, from both ends |
| Pump hall | 4 skitters; 2 and 2 hosts; 2 hosts and 3 skitters | `cs_power` ends | floor 4 m below the walkway, three pumps, five spawn points |
| Survey gallery | 1 stalker | noticed | big dark cave, pillars, a ledge; it can be crept past |

## Secrets, plainest first

1. **Lost property**: a floor vent in reception.
2. **The keeper's lamp**: up the lighthouse.
3. **The cold store**: a vent on the canteen balcony.
4. **Somebody waited for a boat**: a cave along the shore, past the fence.
5. **Behind the wardrobe**: a dormitory wardrobe stands crooked.
6. **Red in the rock**: crawl under the collapsed pipe in the tunnel.
7. **Thirty-one degrees**: a vent behind a pump, towards the warm wall.
8. **Somebody left a light**: candlelight under the first shaft landing, seen by looking back up; a ladder goes down to it.

## Finds

186 rivets, 10 flares, 9 injectors and 23 red amber, plus what enemies drop. Rivet gun in the workshop, spanner at reception. Bench in the safe room. 30 of the rivets and one injector lie on the barrels and sandbags of the pump hall, and not on Nightmare (`not_on_nightmare`).
Checkpoints: reception, canteen, safe room (heals fully), pump hall, first landing, lift station; the others top health up to 80, so one stalker lunge never decides a retry. The pump hall one saves again once the boiler is thawed.

No ordinary fight waits for a lost enemy: every few seconds the idle are told where the player is, and one that has wedged itself out of sight comes in again by an entrance.

## What it says without words, and what a player will take it for

| Seen or heard | Taken for |
| --- | --- |
| A thump every nine seconds, everywhere; a console prints PERIOD 9.0 s for a pump that has no power | Pump Four |
| Warm walls | the geothermal survey |
| The distress call: same words, different pauses | a damaged transmitter |
| Survey posts on the beach, the water three metres below its mark | subsidence |
| The keeper's star is eleven degrees out | a keeper on his own too long |
| Brine pumped out on Monday is back at the same mark on Tuesday | a leak |
| Thirty-four people had the same dream | bad air |
| A drill bit goes in to 41 m, then 40 m | a bad record |
| A curved stone, chipped, braced and numbered | a temple |
| Chalk counts: it never stops, it never speeds up | nerves |

Other moments: dinner left on the tables; a barricade facing the wrong way, with bodies behind it; a dormitory in bags in the cold store; dead men's boots in pairs;
a wardrobe and a long table piled against a wall that broke anyway; a card game left under a lit lamp; a piano sent back; the lift tally that comes up short.


## Measured

Bot walks on commit `2017dd0a`, boat to lift, with ordinary input and the real puzzle rooms. "Competent" bot, Standard; a death ends the walk (it does not go back to the checkpoint), and it does not go looking for injectors. Five of five finished.

| Walk | Result | Lowest health |
| --- | --- | --- |
| Taking harm, seed 1 | complete in 420 s, 287 health lost | 24 |
| seed 2 | complete in 444 s, 424 lost | 17 |
| seed 3 | complete in 555 s, 327 lost | 1 |
| seed 4 | complete in 477 s, 290 lost | 13 |
| seed 5 | complete in 392 s, 371 lost | 1 |

Taking no harm, the same route has nothing to get stuck on, but a bot that cannot die stays at the bottom if it backs over the shaft edge while fighting the arch
stalker (once in four). A player dies there and is back at the first landing.

Other checks, all through `test/playthrough.gd`: `rooms=1` both puzzle rooms (doorway, floor, solving, thaw), `falls=1` every deep drop, `siege=1` an enemy lost in the rock.

Frame times at 2560 x 1440 on the RTX 3090, still pictures from 59 cameras, no fights in them:

| Tier | Mean GPU | Worst GPU | Worst place | Video memory |
| --- | --- | --- | --- | --- |
| Low | 2.5 ms | 3.5 ms | survey camp | 1.1 GB |
| Medium | 3.9 ms | 4.9 ms | gallery | 1.3 GB |
| High | 6.0 ms | 9.4 ms | gallery | 1.6 GB |
| Ultra | 8.6 ms | 11.7 ms | canteen balcony | 2.1 GB |

In the pump hall fight on High, seen through the player's eyes with 3 to 5 enemies about: median 6.0 ms, worst 8.2 ms, from only 16 frames, as the rest of that
film shared the card with a second copy of the game. The still pictures were timed on commit `02ede411`, before the last furniture went in.

## Every word a player reads

For the copy editor. Spoken lines are in `core/script.json`. The table and the notes come from `tools/world/words.py l1_station`; pictures are listed after them.
Shared prompts from core also appear: `{interact} Open`, `Close`, `Take spanner`, `Take rivet gun`, `Locked`, `No power`, `Sealed`.

### Prompts, objectives and names


| Kind | Words | Where |
| --- | --- | --- |
| Locked | Clear the pump hall first | DoorBoiler |
| Locked | Frozen shut. The boiler might thaw it | DoorShaft |
| Locked | Throw all three breakers | DoorPumps |
| Locked | Throw all three breakers | MainSwitch |
| Objective | Get to the station | at the start |
| Objective | Restore power to the winch | Spanner |
| Objective | Take the lift down | LiftStation |
| Objective | Throw the three breakers: dormitories, workshop, service tunnel | Canteen |
| Objective | Use the boiler below the main switch to thaw the shaft door | PumpFight |
| Prompt | Take the lift down | LiftSwitch |
| Prompt | Throw the dormitory breaker | BreakerDorms |
| Prompt | Throw the main switch | MainSwitch |
| Prompt | Throw the tunnel breaker | BreakerTunnel |
| Prompt | Throw the workshop breaker | BreakerShop |
| Title | Behind the wardrobe | SecretHollow |
| Title | Canteen | Canteen |
| Title | Dormitories | Dormitories |
| Title | Halden Landing | Shore |
| Title | Lift station | LiftStation |
| Title | Lost property | SecretLost |
| Title | Pump hall | PumpHall |
| Title | Red in the rock | SecretVein |
| Title | Safe room | SafeRoom |
| Title | Service tunnel | Tunnel |
| Title | Shaft overlook | Overlook |
| Title | Somebody left a light | SecretShrine |
| Title | Somebody waited for a boat | SecretBoat |
| Title | Station Nine, reception | Reception |
| Title | Surface yard | Yard |
| Title | Survey gallery | Gallery |
| Title | The cold store | SecretCold |
| Title | The keeper's lamp | SecretLight |
| Title | Thirty-one degrees | SecretWarm |
| Title | Upper shaft | Shaft |
| Title | Workshop | Workshop |

**Survey book, shore posts**

> Post A, 3.1 m from the water. Was 0.2 at Easter.  
> Post B, same. Post C, same.  
> Not the tide. Checked the tide.  
> Wrote it down as subsidence. You can't subside up, but there is no box for that.

**Keeper's last entry**

> Lit the lamp at dusk. Took my usual bearing off the North Star.  
> Same lamp. Same star. Eleven degrees out.  
> Left it burning. Somebody out there may know where we are. I don't.

**Supply slip, last boat**

> 41 crates tinned fruit. 2 drums lamp oil. 1 piano, returned.  
> Received with thanks. Tell head office the jetty needs moving again. We moved it in the spring.  
>   
> D. Orrin, quartermaster

**Gate log, last page**

> 21:40  Dunmore says seal the airlock. Says nobody in.  
> 21:55  Asked him who would be coming in.  
> 21:56  He said not in. Out.

**Reception diary**

> Head office rang. They would like the Days Since Incident board to stay at 152 until the visit is over.  
> I said there is no visit. They said exactly.

**Radio log**

> 06:10  Fault. Set is sending the same message over and over.  
> 06:20  Same words. The gaps keep changing.  
> 06:35  Pulled the fuse.  
> 06:36  Still going. Have written it up as a damaged transmitter.

**Sick bay list**

> Rash, 6. Nosebleeds, 11. Lost teeth, 1 (fight).  
> The same dream, 34.  
> I have asked them to stop telling me about it. I already know how it goes.

**Note on a dinner plate**

> Bex, yours is in the oven. Sirens again. Probably another drill.  
> Back in five. Don't let Col have my pudding.

**Scrap of card, taped to a table**

> We put everything we had against the workings door.  
> Then Hal counted heads and there were too many.

**Letter, not posted**

> You asked how I sleep. Badly, then too well. After a month you breathe in time with the pump. You can hear the whole dormitory doing it.  
>   
> I'll be home by spring. I'll sleep on the shed roof if I have to.

**Written small, behind the wardrobe**

> Nine. Nine. Nine. Nine.  
> I counted all night and it never missed.  
> If it stops I am going to scream, and if it doesn't I am going to scream.

**Works order 311**

> Fault: hot tap runs salt.  
> Fault: cold tap runs hot.  
> Action: none. Plumbing is not connected to anything on that side.

**Foreman's note, workshop**

> Rivet guns stay on the bench. I don't care what you think you saw in the vents.  
>   
> UNDERNEATH, ANOTHER HAND: Take one. Take two.

**Bit wear record**

> East spur, 40 m. New bit.  
> East spur, 41 m. New bit.  
> East spur, 41 m. New bit.  
> East spur, 40 m. ???

**Diver's slate**

> Brine again, warm, wrong colour. Pumped it to the sea on Monday. Tuesday it was back at the same mark, to the finger.  
> It isn't leaking in. It's filling up.

**Chalked inside the door**

> Lights on. Door shut. They don't like the lights.  
> Wait for the boat.  
>   
> BELOW: What boat?

**Pump hall handover**

> Pumps 1 to 3 cold since Friday. No draw, no power, stone dead.  
> You can still feel it through your boots. Must be 4.  
> Somebody go down and look at 4.

**Halden visitor card**

> THE FIRST ARCH. Discovered by our own Shaft Team B!  
> Experts agree it is at least four thousand years old, and probably a temple.  
> Please do not touch. Please do not lean. Please do not listen.

**Winchman's tally**

> Down, 14. Up, 9.  
> Down, 6. Up, 2.  
> Down, 1, Dr Vance, with a case of instruments. Said not to wait.  
> Waited.


### Signs drawn for this level (`tools/world/textures.py`)

| Picture | Words |
| --- | --- |
| `sign_halden` | HALDEN DEEP. WE GO FURTHER DOWN |
| `sign_station` | STATION NINE |
| `sign_hub`, `sign_canteen`, `sign_overlook`, `sign_muster` | DORMITORIES. WORKSHOP STORES. OVERLOOK PUMP HALL. SERVICE TUNNEL. / CANTEEN. / SHAFT OVERLOOK. PUMP HALL. / MUSTER POINT |
| `sign_days` | SAFETY IS A JOURNEY! 152 DAYS SINCE LAST INCIDENT. previous best: 3 |
| `sign_warm` | NOTICE. THIS WALL IS WARM. Geothermal survey 11/B is under way. Warmth is normal and expected. Please do not lean, sleep or eat your lunch against it. |
| `sign_menu` | TODAY. Soup (green). Soup (other). Fish pie. Not fish pie. Tinned peaches, 1 each. ONE EACH, DEV. Film night: Thursday |
| `poster_sleep` | SLEEPING BADLY? It is only the pumps. Ask for ear plugs! |
| `sign_arch` | HERITAGE FEATURE 1. Arch of the First People, est. 4000 BC. Carved from a single piece of an unknown stone. Please do not drill it. Please do not drill it again. |
| `sign_kettle` | KETTLE'S ON. Wipe your feet |
| `sign_boiler` | BOILER ROOM |

### Chalk and paint

KEEP THE LIGHTS ON. still warm? it never stops, it never speeds up, it never slows down, PUMPS DO. Mar, Apr, May ?! say hello to the wall, it says it back. THEY LEARN DOORS *(red paint)*.

### The kit artist's signs used here (`tools/kit/art.py`)

| Picture | Words |
| --- | --- |
| `poster_deeper_together` | DEEPER, TOGETHER |
| `poster_pump_four` | HEAR A THUMP? It's only Pump Four! Every nine seconds, day and night, keeping your feet dry. No. 4 |
| `poster_warm_walls` | WARM WALLS ARE HAPPY WALLS. Natural geothermal comfort. Geology says so! |
| `poster_red_amber` | RED AMBER. Tomorrow's warmth, today. LIGHTS HOMES. HEATS HEARTS. Please do not taste the product. |
| `poster_report` | SAW SOMETHING ODD? Have a glass of water and a sit down. Most sightings pass within the hour. Form 27-B is available from your shift lead. |
| `poster_tidy_shaft` | A TIDY SHAFT is a happy shaft! |
| `poster_temple` | TEMPLE OF THE First People. SUNDAY TOURS FROM LEVEL TWO, WEATHER PERMITTING |
| `poster_family` | 41 OF US. One family. STATION NINE - VOTED FRIENDLIEST DEEP SITE |
| `notice_geothermal` | HALDEN DEEP, Survey Office, Station Nine. GEOTHERMAL SURVEY NOTICE. Staff have remarked that walls below Level One are warm to the touch. This is ordinary ground heat. 36.8 C at all depths and in all seasons is within what we expect. Staff are asked NOT to lean on walls for long periods, NOT to listen to them, and NOT to bring bedding. R. Osk, Survey. APPROVED |
| `noticeboard` | SHIFT ROTA: A Osk, Pell, Dray; B Hume, Tarn, Vey; C Lunt, Abbas, Roe; D Sorley, Mott, Kerr (all sick). Night shift cancelled until further notice. / LOST: One left boot, size 9. Last seen on Level 2, standing up. - Pell / CHOIR: Thursdays, mess hall. All voices welcome. We will not be doing the low one again. / MEMO: PUMP FOUR. To: all shifts. From: Site Manager. Please stop asking Maintenance to turn off Pump Four. Pump Four is working perfectly. H. Garrick / FOR SALE: Accordion. Will swap for ear plugs. / TIDE TABLE: In 04:11, Out 04:20, In 04:29, Out 04:38, In 04:47 / REMINDER: The dog on Level One is not a dog. Do not feed. / CAKE FRIDAY (if Friday) |
| Warning plates | DANGER HIGH VOLTAGE. DANGER OPEN SHAFT CLIP ON. WARNING GAS NO NAKED FLAME. CAUTION WALLS MAY MOVE. CAUTION FLOOR WET ALWAYS. HALDEN DEEP SAFETY |
| Console and pump screens | STATION NINE. AIR OK. WATER OK. PUMP 1, 2, 3 OFF. PUMP 4 --. CREW 41. CREW 0. / PUMP 4 VIBRATION. PERIOD 9.0 s. / 2182 kHz. / DOORS |
| `sign_authorised` | AUTHORISED STAFF ONLY. If you are lost, stay where you are. Somebody will come. |
| Way signs | DORMITORIES. WORKSHOP. SERVICE TUNNEL. SHAFT. PUMP HALL. SICK BAY |
