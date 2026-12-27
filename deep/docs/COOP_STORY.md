# One story, for one or two

*As decided on 25 December 2026. It gives the story away. Room numbers are those of the Induction, described in [COOP_PUZZLES.md](COOP_PUZZLES.md).*

One game, one map, one story. A second player changes three things: the main puzzles are shared out so that both are needed, a few extra puzzles stand in places that are on the map already, and more enemies come. No rooms are added, and **one player's game stays as it is**.

## 1. What two have that one has not

**Station Nine keeps four places for two**, in playing order. One player finds each as it always was.

| Place | Taught | Why it is there |
|---|---|---|
| Broken jetty | **The Line** (clip, brace, haul), **pointing** | The *Nellie*'s winch line. The planks are gone |
| Service tunnel, room **3** Live Wire | Carrying power | The tunnel's shutters are dead; two suits and a line can bridge the gap |
| Valve room, room **2** Labelled Room | Asking first; signs through glass | The breaker will not close on a flooded main |
| Upper shaft, room **1** Window Cleaner | Lowering, swinging | The stair has fallen into the shaft |

**The seven main puzzles for two.** Same room, same answer; each player has half of it, and neither only waits. When one of them has gone, it is the puzzle for one again, as it lay.

| Puzzle | One | The other | State |
|---|---|---|---|
| Steam pipes, Station Nine | the pipes, and where they leak | gauges, steam lever, the urn's tap | built |
| Model railway, Halden Heights | the trains and what they carry | the points and the orders | section 11, with the first delivery |
| Ore carts, the Workings | drives the engine from its cab, and feels the weight | points and hook, on the ground | designed, section 8 |
| Word cards, the Cisterns | reads her log, and holds the lamp | strips and cards | designed, section 12 |
| Lighthouse, Topside | shutters, and the marks on the coast | the prisms | later |
| Frightened nerve, the Fever | a drum | a drum | later |
| The Garden's song | half of the flowers | the other half | later |

The five optional puzzles stay as they are: either player can solve them.

**Induction rooms 4 to 10** are used only where a section below names one: rooms 5 and 6 in the Workings (section 8), room 7 in the Cisterns (section 12). Do not build from older versions of this page, which gave all of them places. Until the Eye opens, no word and no frill may hint that the island is alive.

## 2. The opening and the other scenes

"Two players" starts the story with the opening, on both machines at once. Marlow is at the wheel, Tully beside. **Moss is the line hand:** first behind Tully, listening; from "The jetty is not where the chart puts it" on the foredeck, seen through the glass; coming in to the berth Moss stands there with the Line coiled and ready to throw, and is looking at the jetty, not at the sea, when the wave takes the boat; it throws Moss down and the Nellie into the jetty. (That coil is the one found on the post.) Each wakes on the planks behind their own eyes, 1.5 m apart, and sees the other move. No line changes. In the first version Moss's player sees Marlow's pictures up to the waking; the approach seen from the foredeck can follow.

**Everywhere else:** each scene has one mark for the partner, and each machine puts *the other one* there, so nobody sees themselves. Scenes through Marlow's eyes run through each player's own. Afterwards the two stand side by side.
Where the partner is: *power* at the rail, lamp on the dark hall. *descent* in the cage behind Tully. *kettle* on the mat, with the second mug. *heights* behind Tully at the turnstile. *pump_four* by the bucket. *foreman* a pace behind. *lift* at the far rail. *lab* at the opening, hanging back. *eye* on the shore, a pace behind. *topside* in the grass. *biscuit* beside Tully, very still. *warden* a pace to the right, hands open. *garden* kneeling. *heart* along the rail. *bore* across the collar, both hands on it. *ending* in the stern, by the winch.

## 3. How it is placed

- Shared things are in no layer; the partner's half is `coop_only`, the solo gate or stand-in `solo_only`. Rock, navigation and map are made once, with both present.
- **Taken over:** the pieces with their rules, network code and tests. **Made again in each level:** walls, stands, lamps and sockets from its own kit; then navigation, map, walk test, and the floating scan in both modes.
- For two, `TunnelFight` begins when the last shutter opens, and room 2 closes only when it is won. The grate over the safe room's ladder is bolted until then, or the tunnel could be walked round.

**Keep clear, please: no dressing and no cliffs here** (x, y, z in metres).
- **Station Nine:** jetty x -1 to 5, z 58 to 70. Tunnel walls at (-0.4, -2.7, -24.4), (2.4, -4.9, -44.6), (-3, -5.3, -49.3). The whole valve room. Shaft below the overlook's edge, x -5 to 5, z -74 to -66, down to y -9; both landings, x -13 to -7, z -84 to -69.
- The other levels need nothing kept clear for two at present.

## 4. One player

One player gets no versions of the rooms for two: the breaker, the tunnel, the stair and the jetty are as they always were, and so is every puzzle. The only trace is the three open bulkhead frames in the service tunnel, which stand there in both games, for the map is the same. No node, flag or save key is renamed, so old saves load.

## 5. The separate course

**Decided: it goes.** It leaves the menu and the lobby on the day Station Nine becomes `pair = true`, and not before. Its rooms stay in the repository as test ground. Two-player saves name their chapter since 25 December, so taking the course out of the list does not shift them.

## 6. Order of work

1. **Station Nine whole:** its four places, the steam pipes for two, every fight, down to the lift. It goes into the ninth build.
2. `pair = true`, and the course leaves the menu: two begin with the opening. After the descent a card says that there is no more for two yet (`rest_screen.gd`), and both go back to the page where a game is chosen, still joined. The save waits (`waiting`, `Game.open_what_waited()`) and stands at the next chapter as soon as that is `pair`. Two people play it.
3. **Released on 26 December 2026:** every other level, one at a time, the Workings first (section 8). What stands in the way of the rest is in section 10.

**Who.** *Shared mechanics, one owner (me):* `game/coop`, pieces, Line, the partner's mark, the two-copy test; and Station Nine. *Each level's builder:* layout, layers, dressing, navigation, map, scan and walk of that level. Builders ask for a change to a piece; they do not copy it.

**`pair = true` means**, with two real processes, real keys and stick, 40 ms delay and 2 % loss:
- opening to lift without help, every fight won, every prompt offered to whoever may use it;
- the same flags, doors, pick-ups and objectives on both sides at each checkpoint;
- one down, both down, leaving and rejoining in every part, save and reload; no gate passed alone, none left unsolvable;
- nothing left from the other mode; navigation, reach, map and scan clean in both; an exported build;
- the solo walk complete; old solo saves load.

Whether it is fun, no test can say: two people play each step before the next is begun.

## 7. Words

**New, for Astra:** the lines and prompts in [copy/station_coop_draft.json](copy/station_coop_draft.json), Station Nine only, as she left them in [copy/station_coop_review.json](copy/station_coop_review.json); the end and the player guide as she left them in [copy/station_coop_end_review.json](copy/station_coop_end_review.json).
**Kept:** the control hints, at first use; five posters. **Thrown away:** the loudspeaker lines, the certificate, "The Induction" in menu and lobby.

## 8. The Workings for two

*Design of 26 December 2026, for the director. Being built from 26 December, the Switchyard first. The rooms in [COOP_PUZZLES.md](COOP_PUZZLES.md) 8, 9 and 11 hold the drawings; where the two pages differ, this one counts.*

The level's word is **weight**. Station Nine taught them to hold each other; here they are each other's load.

### The main puzzle: the Switchyard

*Built* (`puzzles/switchyard/engine_yard.gd`). The same yard, wagons, cells and answer; both wagons are sheeted over, and the controls are parted:

| | In the cab | On the ground |
|---|---|---|
| **Does** | drives, one way or the other, while the lever is held | holds the points over at the frame (they are on springs, and lie for the near road by themselves); throws the hook by hand at the engine's nose |
| **Knows** | the gauge: tons on the hook or in front (6 full, 1 empty). The signals, turned to face along the rails: which road each point is set to | where both wagons stand, and what the engine is about to touch |
| **Cannot see** | past the cab's blind ends: which wagon it is, or how far | what is under the sheets |

*They say:* "What have you got?" "One ton." "Wrong one, back." *First step:* the cab is lit and open, and three of the frame's five handles are bare holes. *Safe:* the engine sounds its horn and stops for anybody on the rails. It never moves unless somebody stands in the cab and holds a lever, and points do not turn under it. Alone for 30 s: sheets off, and all five handles are back at the frame; Tully can finish it from any place. `tests/test_yard_two.gd`: 854 places, all with a way on, and never both points at once.

### Places for two on the way

**1. Timber Store: Dead Weight** (*built:* `pair_store.gd`, `CounterLift`, room 5), in place of `StoreStair` and `LadderUp`. One hangs on the cage to weigh it down, the other boards; then the other side is filled. Whoever is up hauls the partner up. *New:* your own weight is the tool. *First step:* the skip stands on the floor and trickles ore, the cage hangs at the deck with its ring lit, and one chain visibly joins them. It waits until `FightStoreHall` is won. *Afterwards:* once both have been on the deck a ladder comes down from the gap in its north side, and stays.
**2. Lower ledge: Push Me** (`LineRing`, room 6), in place of the stair from phi -16 to 36. One swings under the bridge, the other hauls and pays out in time with it. *New:* rhythm. It is the nearest to Station Nine's shaft, so it is built last, and dropped if two people call it the same again. *First step:* the broken end of the stair hangs in plain sight, with a lamp on the stage and the wheel lit under the bridge between them. *Correction:* the stage at y -7.2 is too low. By my sums somebody swinging alone gets their hands to about -6.4, so it goes to about -5.5; the greybox decides.
**3. East Face: the drills.** Nothing to build but the cue. The switches stand 20 m and 10 m from their bits (`SwitchRig1`, `SwitchRig2`): one lures, the other throws the switch. *First step:* the bit turns over once as the fight begins (*built*).

**The two-hander** (*built:* `pair_culvert.gd`) stands in the culvert in place of `CulvertGate`, so that both are there before the ledge. A step beyond the last arch, for the pipe along the wall ends there: a leaf across it would slide through it. *Pictures of any place as two see it:* `coop/tests/stills.gd`; *bodies held there:* `levels/l2_workings/test/held.gd -- two at=…` (without `two` the pieces for two are not in the level).

### The big fights

| Fight | One | The other |
|---|---|---|
| Store hall | the spitters on the deck, from the stacks | what comes along the floor |
| East pit, terrace | lures | the drill, then the one who lures |
| The warden | holds its eye, with the tank between them | shoots from the side, then they change |
| Pump House, yard | one side of the doors | the other side; more come for two, as everywhere |
| **The Foreman** | hooks an arm plate, and takes a turn round a pillar | shoots what the plate hid; he then goes for the shooter, and the jobs change |

For the Foreman, *built* (`pair_floor.gd`, `coop/puzzles/foreman_arms.gd`): a ring at knee height on each of the six pillars; a line from one to the next trips whatever charges across it. A lug on each arm, **bare once the grapple has torn off its plate**: so the plates come off as they do for one player, and the Line never takes the grapple's place. A line from the lug that runs round a pillar to somebody braced, or to a pillar's ring, brings him to his knees for 4 s, open. Then he goes for the other one, and that lug is good again after 20 s. With no pillar between them the holder's feet slip. All of it is extra: the fight is won as before without it, also when one is down, and the fight for one has none of it.

### Shut in, left behind, gone and back

| Where | What can happen | What is done |
|---|---|---|
| Three spurs | they part and go to two of them | allowed; a fuse counts for both. The gates above bring them together |
| Switchyard door | sealed during a yard fight with one inside | for two it always opens from inside. Solving it ends the yard fight only if nobody is out there |
| Timber Store | one up, one down | up: haul the other, or go on by the boards. Down: the way in is open |
| Timber Store, left alone | the lift needs two | after 30 s the skip fills by itself once somebody stands in the cage; the ladder then comes down for one |
| Ledge | one on the stage, one below | haul them up; the culvert back to the yard stays open |
| Ledge, left alone | no stair | after 30 s a ladder drops from the stage |
| The Bore | whoever swings hangs up to 0.7 m below the depth that counts as a fall (`DEEP`) | nobody on the Line has fallen; at the ledge a fall costs no blood |
| Fuse board, lift | one missing | the lift waits for both and comes back for whoever is left on the bridge (built) |
| Lift, both ways | one in the yard, one on the lift floor | either calls it; the Foreman sleeps until both are below |
| Lift floor | one leaves in the fight, or comes back into it | the fight goes on for one; whoever returns stands on the lift |
| Any fight | the host is down as it ends | nothing is saved today. `keep_progress()` and `_keep()` will wait until the host is up, if two play |

### Scenes and words

Partner's places as in section 2: *pump_four* by the bucket, *foreman* a pace behind, *lift* at the far rail: all three are in.
**New words** for Astra: `docs/copy/workings_coop_draft.json`. Tully's lines are asked for in the level already and stay unsaid until their words are in `script.json`.

### Order

`keep_progress`, the Switchyard, Dead Weight, the traps, rings on the pillars, Push Me, the arm plates, the scenes. Then `pair = true`.

*27 December:* all but Push Me is built, and `pair = true`. Played from the balcony to the bottom of the shaft by two processes with keys and mouse (`levels/l2_workings/test/pair_shift.gd`), without wounds and with real fights: 16 to 26 minutes. The four places for two are played by `pair_rooms.gd`; the hoist twice in a row as well (`rooms=store+store`), for when both have fallen off the deck: the ore runs out of the skip, and it can be worked again. Not tried by people. For one player too: at the lift floor the way now leads to where the fight begins, and Tully names the grapple only to those who have it (`d2_boss_bare` is a draft).

## 9. The first step, in Station Nine

Rule: from where both arrive, one thing is lit, one thing visibly leads from it to what is shut, and the hands find the rest. Tully speaks only after that.

| Place | What shows the first step |
|---|---|
| Jetty | **Missing, as Giles found.** The release is under the planks and nothing above points to it. A chain should run from the hanging span down its tower, along the edge and over the lip to the release, with the lamp's light coming up through the boards. Tully says nothing to one alone, for both lines need two in the game. One alone should hear the first; after 30 s the bridge comes down by itself, as now |
| Tunnel | the first socket is lit by the entrance; a cable should run from it to the dead shutter. The drum (24 m) is almost out two metres past the second socket (23.5 m measured), and whoever walks on is held without knowing why: the gauge should say so |
| Valve room | wheels one side, cards the other, glass between. Enough |
| Shaft | the cradle hangs in sight; a light on each latch and its chain to the cradle |

The jetty and the tunnel are a small job. I would do them before the Workings.

## 10. What stands in the way elsewhere

*From reading the scripts, and from the two-machine test of 26 December (40 ms, 2 % loss), which all eight chapters after Station Nine pass: doors, switches, lifts and some fights agree on both sides. It does not play a level to its end. Where I read the end of a level, one player can start it alone, the Workings excepted.* In story order; within a level, the largest first.

- **The Kettle** (twice). Small. Either player's door takes both away at once: it must wait for both. The figure at the round window goes only for the host's eyes.
- **Halden Heights.** Large. The railway for two. Golf, telescope and strength tester take over one player's screen: try each from both sides. Falls are minded per machine already. Two scenes.
- **The Cisterns.** Large. The word cards for two. *Cured: with the host down as the last stand stopped, the Eye never opened.* Each machine runs that stand, the stampede and the breath for its own player; they must become one. The tide locks when only one is through. Two scenes, one of them the reveal.
- **Topside.** Medium. The lighthouse for two. The rope lowers whoever takes it and ends the level for both. The mast: one lifts, one scene. Biscuit follows the host.
- **The Fever.** Large. The nerve for two drums. A raft on the canal knows one rider. Each machine measures the ride through the bore by its own player. The meeting with the wardens moves only the host, and afterwards the wardens stay by the host. The siege.
- **The Garden.** Medium. The song for two. The strider sets off with whoever is on it and listens only for the host when it is called back. The last ring takes both as soon as one is through.
- **The Engine.** Largest. Each column of her breath lifts one body at a time. The rising water is measured by one player's height, so the other may be far above or below it. The bore is pulled by one. *Cured: with the host down as she was answered, the end never came.* The rope waits for both. Two scenes and the ending.

**Common to all, done on `coop/cues-and-ends`:** ways out wait for both and for whoever is down (`Level.way_out()`, `Interactable.takes_all`); what the story does next waits for the host to be helped up (`Coop.until_up()`), and so does a save; the partner has a place in every scene. **Still to do in each level:** `player` where any player is meant.

**Order, decided by the director on 26 December: strictly that of the story.** Two play each part as it is ready and jump over nothing. First delivery: the Kettle, Halden Heights with the railway for two, the Kettle again. Second: the Workings. A place for the third spur of the Workings comes last, and only if Giles and Noah do not find the shaft too much the same.

## 11. The railway for two, and the rest of Halden Heights

**The railway.** One player: untouched. The table fills the middle of its room, and both long sides can be reached. For two it gets two posts, one on each side, back to back over the village.

- *In front, by the door: the driver.* Turntable, GO and ALL HOME, as now. The wagons are covered; what is under the canvas is chalked on the end of each stall, which faces the front. GO becomes a handle: the train runs for as long as it is held, and stops on the line when it is let go.
- *Behind: the signalman.* The three points are worked from a frame of three levers here, and the boards at the four ends face this side: who gets what. The levers have springs. One goes over for as long as it is held, and nobody can hold two.

As now, every train throws the points behind it, so each train finds them differently. A train passes two sets, and often both must be put right: the signalman holds the first, calls, runs along to the second, and the driver keeps the train waiting on the line between them. The driver knows the freight and not the address, the signalman the address and not the freight. A train that ends up wrong comes home by itself, alone; the others stay. The quarry is still shut.

*Why it needs both:* GO and a lever must be held at once, on opposite sides of a table 4 m deep. *Why nobody is held up for long:* any order of trains can work, and nothing is lost but one trip. *Left alone for 30 s*, or having asked Tully for help, one has the railway of one player. The rules underneath stay `route()`; saved is which trains have arrived, so an old save loads. What tells the two what to do: a chalked arrow from stall to handle, the boards, and the frame with its three numbered levers and the same numbers at the points. No new words but the plates; "GO", "ALL HOME" and the names of the freight are on the table already.

*Built* (`puzzles/railway/signal_frame.gd`). Found while building: the boards have the colours of the trains, so the signalman could have matched them without a word; for two all three engines are green. Each set of points has its number on a post, with an arrow over it that only the back can see. The levers stand 2.3 m apart. Tried by `test railway_two` (every state of the points and three orders of trains; stopping on the line; saves; going on alone) and by `pair.gd level=heights only=railway` (two processes, real keys, both in both places). New words: `docs/copy/heights_coop_draft.json`.

**The ways out** (built): the end of the Heights' passage waits until both stand there, the Kettle's cable car until both stand in it, its other doors until both are near and on their feet. Whoever comes first reads "Wait for Moss" or "Wait for Marlow".

**Golf, telescope, strength tester.** *As they are, whoever plays them as the guest takes over the host's screen, because the host carries out what the guest presses.* Each gets the same cure: the hands and the camera run on the machine of whoever plays, and only what lasts goes to the host.

- *Golf:* one ball for each hole, as now. Whoever stands at a tee plays that hole; the other sees the ball roll and may play another hole meanwhile. Strokes count together on one card. The mill and the cloud run on the shared clock.
- *Telescope, slide, photograph:* for each their own. The wheel hears of a look through the telescope from either.
- *Strength tester:* one swings, the other sees the puck and the score. One thing extra for two, on the same spot: if the other one swings a spanner at the plate in the same moment, the bell rings, and the card says "Two foremen", which it can say already.

*Built* (`levels/heights/golf.gd`, `toys.gd`, `strength.gd`). All five are in `coop_local`, as the table games are. In golf the one who plays sends the ball thirty times a second and says each stroke, and the host counts it. A tee is closed to the other one for as long as somebody stands at it; if both reach for it at once, the host was first. The photograph's flash is seen by both. "In the same moment" is 0.45 s either way; the blow counts as a hundred and rings like any bell, with its one piece of amber. No new words. Tried by `pair.gd level=heights only=toys` (two processes, real keys: the guest uses each while the host walks) and, for one player, by `levels/heights/test/proof.gd -- five`. Not handled: a second player who joins while the first is in the middle of a hole sees that ball at its tee until the hole is finished or left.

**Built besides** (branch `coop/heights`), each found by letting the guest use it while the host was elsewhere (`pair.gd level=heights only=pastimes`, `level=kettle only=pastimes`):

- *Shooting gallery:* either starts it, both shoot for one card, and each has the house's rivets for as long as they stand there. It ends when the time is up or nobody is near.
- *Big wheel:* it is held as long as one of the two is near. The other may fight, or watch. Both ride in one car.
- *Tokens, keepsakes, jukebox, desk bell:* gone, played or rung on both machines.
- *A meal* is each player's own, one a visit: own plates, own benefit, own flags (`meal`, `meal_level`, `ate_k1` are Marlow's, the same with `_moss` are Moss's). A game saved while there was one order for both counts it for both.
- *Darts and dominoes:* each on their own machine, also at the same time; one scoreboard, kept by the host.
- *Being measured* is for each, one at a time. Marlow has the words of the visit; Moss has `chatter.measure.moss` the first time, whenever that is, and after it the words of a later visit if Marlow has not had them. Marks and register entries are for both to see.
- *Chats:* one at a time for both; either may start one, and both hear and read it. It ends when whoever began it walks off.
- *The parade's bags* are one for each. Later gifts land by whoever has fewest rivets.

**From start to end:** `levels/heights/test/pair_day.gd`, by `net.gd acts=…`: two processes take the Kettle, the Heights and the Kettle again, on foot, with keys and mouse, taking turns at what one can do.

**The end card** names the chapter it comes after, and no longer always Station Nine.

**Also there:** falls are minded by each machine already; the parade and the arcade are fights and pass the test with two machines. The swans and the wheel are to be ridden by two in the test from start to end.

**By whom.** I build the railway for two, the shared pieces and the test that plays all three from start to end. The Heights builder mended the toys above, on `fix/heights-pastimes`.

## 12. The Cisterns for two

*Plan of 27 December 2026, approved by the director. Built so far: steps 1 to 5 of the order below. The rooms in [COOP_PUZZLES.md](COOP_PUZZLES.md) 12 to 15 hold the drawings; where the two pages differ, this one counts.*

The level's word is **time**: her tide does the lifting, and what one can hear or light the other cannot. The map stays: no rock is cut or added. What is new are Vance's own things (stages, paddles, a lamp, a listening post), all `coop_only`. One player's level is not touched.

### The main puzzle: the word cards

The room, the five strips, the five leaves, the cards and the answer stay. Her strips are written in an ink that shows only under her violet lamp, and she has hung a sheet before the string they wait on, along the left wall. The lamp is behind the sheet; its switch is a handle on a spring at the log, on the right wall, 8 m away.

| | At the log | At the strips |
|---|---|---|
| **Does** | holds the lamp on | carries strips and hangs them under the cards |
| **Knows** | what was happening when each answer came, and its rise and fall | the shapes, while the lamp burns; which card is where |
| **Cannot** | see behind the sheet | see the log past it, or read a strip in the dark |

*They say:* "This one goes up, and then down twice." "Then it is the third card." *Why it needs both:* whoever lets go of the switch to walk over finds blank paper, and a strip carried out from behind the sheet is blank as well. *To mind:* a strip sings its notes when it is taken, so one alone could solve it by ear; for two it sings only while the lamp burns, and softly. *First step:* the lamp lights the strips once as they come in, then the handle springs back. *Alone for 30 s*, or having asked Tully: the lamp stays on, and it is the puzzle for one. Saved is what hangs where, as now, so an old save loads.

### The three ways up

Any one of them still leads to the middle terrace, and two may choose. So each needs both, or the pair would walk round the others.

**1. The Drowned Stair: the Lock-keepers** (*built*, `pair_locks.gd`; the drawing in the other page is of the room in the test level). Four hand pumps of Vance's between the two shafts; what is pumped into the one comes out of the other, for as long as somebody has the handle, and then it runs back fast. At rest the water stands so low that nobody gets up by it, from the raft or swimming, at any tide. A pump never stands where its own water would lift whoever works it: *Shore* lifts the one on the raft to the ledge at y 5.5; from there *Ledge* brings up the other; *Brink* carries one over the second shaft to y 10.2, and *Far* from there the last. While the first shaft is full the second is dry enough to walk to the lance, as at low tide. A landing below the way in leads out of the second shaft again, and not across. Rafts and swimmers' links stay for both games: what is different is the height of the water. Nothing of it is saved: the water comes to rest by itself.
**2. The Threads: Where the Light Is Not** (*built*, `pair_threads.gd`). The curtains knit in the dark and carry a person; in light they draw up. Vance's big lamp stands on the shore at (14, 3.1, 14), and whoever holds it points it with their eyes. The other goes up from a floating cap over seventeen knitted steps: three to the first column, seven to the second, seven to the terrace lip. Three curtains hang across that way, one on each stretch. A curtain is open while light is on it and for three seconds after; a step that light has been on for three quarters of a second is gone, and knits again after three seconds of dark. So the light has to go past the climber, above or below, and may not be dragged across the steps on its way to the next curtain.

- *First step.* At rest the lamp shines up at a mirror on the lip, and a sample step hangs in that beam, five metres before the lamp: drawn up while the lamp rests, knitted as soon as somebody turns it away. Nobody has to stand on one to find out.
- *Swap.* The first one up takes the mirror and sends the resting lamp's light down again for the partner. Left alone the mirror looks up the throat of the bell, where both can see that light comes from it.
- *The spitters* neither see nor hear while the light is on their hole; from the shore that is the east one only. It cannot be there and on a curtain as well.
- *A fall* ends in the water, a few strokes from the cap. Nothing is saved, and nothing can jam: both lights go back to rest by themselves.
- *Alone for 30 s, or once both have stood on the terrace:* the hooks are there, the curtains up, the light harmless. Until then every hook in the bell but `HookHollow` is off for two; the perches with their finds are for afterwards.
- `test/light.gd` measures what the lamp and the mirror can reach; `test/pair_dive.gd` with `rooms=threads+calm` climbs it.

**3. The Choir: the Listener** (*built*, `pair_choir.gd`). In the nave, beside Vance's horn and bench, stands a board (43, 4.85, 1.9): the two galleries and the way across, in brass, as they run up there, and a pipe to each of five places: `Low`, `LowThreads`, `High`, `HighThreads`, `Loft`. Threads hang across both galleries below the loft, and they draw up only while the pipe beside them rings. Whatever hunts by ear goes to look where it rings. So:

| | At the board | In the galleries |
|---|---|---|
| **Does** | knocks, for as long as the pipe's handle is held: parts the threads there, or sends the hunter away | stands before the threads and goes through while they are up |
| **Knows** | where it is and where the partner is | what is really in the way |
| **Cannot** | reach the threads in time (31 m, and they fall in 2.3 s) | make a pipe ring |

*They say:* "It's at the low one. Go high. Wait, I'll send it back." *Swap:* a second board hangs in the loft (31.2, 12.45, -37.1); whoever has gone up knocks for the other. *Wind:* while it blows the boards tell nothing and nothing up there hears a knock, but the threads feel it all the same: the moment to go blind.

- *With the sound off:* the bristles in a pipe's mouth stand out white and tremble for the thing that walks there; its throat glows amber for the partner; in the wind all bristles lie over one way. Two shapes, not only two colours. Steps and clicks come softly out of the same pipes.
- *A try and a success* sound different: a plain pipe thuds, a pipe beside threads rings like a bell and they part; when both are up the bell answers twice and all threads stay up.
- *For two* the hunter of the nave walks round through the galleries, and the loft's keeps to the east side, away from the board there. Both have their old round again afterwards. However long somebody knocks, nobody is found out by it. Killing them is allowed; it takes the danger away, not the threads.
- *Somebody down* in there: the threads are up until they stand again. *Alone for 30 s, or once both have stood in the loft or on the terrace:* they stay up, and the boards are only to look at.
- Clue (`d3_choir_two`) after 75 s below, whatever they have touched. `test/pair_listen.gd` checks it with two processes, `test/pair_dive.gd` with `rooms=choir+calm` walks it.

### Extra, in places that are there

**Air Line** in the drain of the upper pool: one dives, one pumps in time with the water. Optional, for the secret there; the way into the laboratory stays open, unlike in room 15's drawing. Last, and only if there is time.
**No two-hander.** Its place would be before the laboratory, which must stay quiet.

### Shut in, left behind, gone and back

Each way can be left at any time by the way one came. Whoever is left alone gets the way of one player after 30 s: the hooks are back, the locks move with the tide, the threads are up. So has each of them, once both have stood on the terrace, by whichever way they came. Who joins again stands by the partner.

### What must become one thing for both

The host runs these, and each machine shows them: the last stand and what flees past it; the breath that takes both; `cs_lab` and `cs_eye`, both skipped only together; the swim and the tide's push stay with each player's own machine, on the clock both share already. Flags that ask for "the player" ask for either (`CisternFlag`), but the lake waits for both and for whoever is down.

### Order

1. The level safe for two, start to end, by the ways of one player. 2. The word cards. 3. The Lock-keepers. 4. The Threads. 5. The Choir. 6. The Air Line. It may be offered to two after steps 1 to 3, with the Threads and the Choir as one player has them, as long as both can use those ways; a whole safe level comes before more rooms. Before that it is played through by two processes.

## 13. Topside for two

*27 December 2026. Built in one go under the standing order to go straight on; not reviewed yet.*

The level's word is **light**: one gives it, the other bends it. The map stays: no rock is cut or added. One player's level is not touched; what is new is there only with two.

### The main puzzle: the lamp room

The slats, the lens, the prisms, the four marks and the answer stay (`puzzles/lens/sun_shutter.gd`). A sliding board stands between the panes and the slats and falls to by itself; a cord by the window holds it open. A dust sheet hangs before the marks.

| | At the window | At the prisms |
|---|---|---|
| **Does** | holds the cord; there is sun for as long as they do | turns the prisms, and the slats |
| **Knows** | which marks are lit and what goes out to sea: from there one looks in behind the sheet | where each bar goes and how a prism bends it; the rule on the wall |
| **Cannot** | touch a slat or a prism without letting go of the light | see a mark: the sheet hides all four from wherever a prism can be reached |

*They say:* "Harbour's on. Two in the sea, high up." "Then I'll shut one." *Why it needs both:* in the dark there are no bars to turn by and nothing counts, however it stands. *First step:* the board stands open for seven seconds as they come in. *A try and a success:* each mark that catches light rings; when all four have it the horns answer along the coast, the sheet comes down and the board stays open. *Alone for 30 s,* or having asked Tully: board open, sheet down, the puzzle for one. Saved is where slats and prisms stand, as now, so an old save loads.

### The fallen mast

Two bars, one at each end of what must come up, 5.2 m apart (`levels/topside/pair_mast.gd`). One end alone comes up a hand's breadth, groans and lies down again, and the screen says why; together it goes up in a second and a half. Alone for 30 s, or when the other has left, it is lifted as by one.

### What had to become one thing for both

- **Biscuit** is one: the host's. It keeps to whoever is clearly nearer, and to whoever strokes it. The guest's shows place, clip, mood and what is in its mouth, fifteen times a second.
- **The way down:** the one rope takes both at the same time, one above the other; before, only whoever pressed went.
- **The kite:** one flies it, both see it fly, and both are shown the picture.
- **The boat:** the hauls, and the hauls that come to nothing, are seen and heard by both.
- **The drill** falls silent for both. Whoever drops into the hole is thrown out by their own machine.
- After both scenes the two stand 1.2 m apart (`coop/tests/stands.gd` looks at every scene in the game).

### Left out

A second kite and a climb by the cliffs: both would need new rock, or be the same task twice.

*Checked by* `levels/topside/test/pair_top.gd` (rooms lens, mast, kite, drill, boat, sneeze, descend).

## 14. The Fever for two

*27 December 2026. Built in one go under the standing order to go straight on; not reviewed yet.*

The level's word is **in turn**: one, then the other, or one for the other. The map stays: no rock is cut or added. One player's level is not touched.

### The main puzzle: the frightened nerve

The knot, its four quick beats, the threads with the beads and the rule stay: answer a little slower, and it comes with you (`puzzles/rhythm/rhythm.gd`). With two there is a skin on either side of the knot, 8 m apart, and none in the middle. It calls from side to side, begins on one of them, and wants its answer the same way: a tap from the one, a tap from the other, beginning where it began. After each answer that it can follow it begins on the other side.

| | Left skin | Right skin |
|---|---|---|
| **Does** | the first and third tap, or the second and fourth | the others |
| **Knows** | whose turn it is to begin: the skin on their own side lights up and sounds | the same of theirs |
| **Cannot** | reach the other skin before the beat is gone | |

*They say:* "It starts with you this time." "Slower than that. One … two …" *Why it needs both:* two taps from one side are none. *First step:* it calls as they come in, and the skins light up in turn. *A try and a success:* tapped out of turn, or begun on the wrong side, it starts with two high notes and the beads go out, and nothing is lost; answered well it sighs, grows slower and warmer; answered much too slowly the beads lose hold of the thread and sink, with the notes, for one player too. While it is still quick, two have a wider window than one. *Alone for 30 s,* or having asked Tully: the skin in the middle comes up out of the floor, the puzzle for one. Saved is how calm it is, as now, and an old save loads.

### The two sick nodes

When its feeders are gone a node opens with a scream, stands open for five seconds, and folds up again. A sinew runs from its petals to a ring in the crook of a rib, 6.2 m away (`levels/l4_fever/node_sinew.gd`): the node is open for as long as somebody hangs on to the ring. One holds and the other burns, with what the scream has called all round them. Garden: (-54, 26, 11.3). Basin: (17.6, -5, -56.8). What it shows by itself at first is only to be looked at: it burns only while somebody really holds the ring. Alone for 30 s it stands open.

### The ride

The two lean a clot together: what counts is where they stand on the whole. One alone brings it half the way, and against each other it goes straight on. It does not leave the dock without the second one, for twelve seconds.

### What had to become one thing for both

- **The meeting:** a ring of muscle closes the passage behind the court until it is over, only with two (`Throat`): one could walk past to the hall while the other was still at the rope, and then nobody ever came along. Both are placed before the wardens, whoever came first, and both hear the fork. Of the pair that comes along each keeps to whichever player is nearer, lets both by, and is fetched when nobody sees it.
- **The rig** keeps ahead of the first of the two, stands in the same place on both machines, and breaks through on both.
- **The torn lines** blow on the clock that both share; before, the guest neither saw nor heard them, and was burnt all the same.
- **The air** carries each player on their own machine. The host's used to take hold of whichever came last.
- **The great valve** is held open on both machines while a clot goes through. **The siege** begins when both are in the hall, with its supplies laid out, and says so to whoever waits.
- **Biscuit** stays on land when the one it is with floats. **The small ones** look up at either.
- **Whoever comes late** hears where the rig is, or that it has gone; a scene that is on is shown from where it stands. The meeting does not begin before both are within 17 m of the court, and says so to whoever waits.

### Left out

*Hold Me Up* on the gallery and *Canon* before the dock need new openings in the rock. The chord that burns a node needs the forks, which nobody has by then.

*Checked by* `levels/l4_fever/test/pair_fever.gd` (rooms nerve, slow, apart, back, early, held, siege, rings, garden, canal, ride, wardens, chase, winds).

## 15. The Garden for two

*27 December 2026. Built under the standing order to go straight on; not reviewed yet.*

The level's word is **listening**: each hears something that is meant for the other. Nobody can fail here, and that stays. The map stays; one player's level is not touched.

### The main puzzle: the song

The garden sings the beginning of a word and leaves out its last two notes, as before (`puzzles/duet/duet.gd`). With two the eight flowers stand in two bows, 9 m apart, and neither bow has both notes of any answer. Beside each bow sits a lantern-snail. For whoever stands by it, and for nobody else, it hums one note and shows its shape: the note that the *other* one has to play.

| | Left bow | Right bow |
|---|---|---|
| **Has** | D, F sharp (the bud), G, A | F, B flat, C, high D |
| **Hears from the snail** | what the right one must play | what the left one must play |
| **Does** | plays their own note while the other's still hangs in the air (2.8 s), in either order | the same |

*They say:* "I've got your tune. Tall and thin, near the end." "Then yours is the round one. Now?" *Why it needs both:* one alone hears half, and is not at the other bow before the note has gone. *First step:* it asks as they come in, and the snails light up. *A try and a success:* one voice alone goes out with a sigh and leaves its ring; a wrong pair is answered with the whole of it, softly, as for one; a right one is sung back loud and a bed comes into flower. *The last word:* the snail on the right has only an empty ring, for the note that nobody ever had; it is the bud on the left. When all is sung the two bows sink into the moss and come up as one. *Alone for 30 s,* or having asked Tully: one bow in the middle, the puzzle for one. Saved is how many words are sung, as now, and an old save loads.

### The two cuts that are mended by hand

- **Water:** with two the cushions come up again in a second and a half, so it takes one on each, and Biscuit leaves it to them. Alone for 30 s they rise slowly and Biscuit helps, as for one.
- **Light:** stays as it is. Two flowers, one for each hand, are for two by themselves.

### The strider

It waits up to fourteen seconds for whoever is near and not on its back yet, and says so to the other. Left behind, or down in the hollow, either is fetched. Whoever has ridden may stay on its back: it still goes for the other, and sets off once they are on it too. Biscuit rides with the one it is with.

### What had to become one thing for both

- **The first sight** waits until both have come through the door.
- **The strider's legs** are worked out on both machines from where the host has its body; before, the guest's would have hung still.
- **The flowers of light and the cushions** turn, sink and pour on both, by the host's word.
- **The shy ones** shut for either, and for both when one is touched. All 46 have names, the same on both machines.
- **The chimes** ring and glow on both. **The grass** parts for both. **The small lives** look at whoever is nearest; where a snail has crept to is each machine's own.
- **The hands** come up for both in the one fight, also for somebody who comes in the middle of it.

### Left out

*Shy Things* as stepping stones, and leading the strider with fruit (*Mahout*): both need new rock or a new body to walk beside, and nobody misses a gate where nobody can fail.

*Checked by* `levels/garden/test/pair_garden.gd` (rooms leave, late, ferry, aboard, arrive, small, light, water, duet, strider, ending).

## 16. The Engine for two

*27 December 2026. Built under the standing order to go straight on; not reviewed yet.*

The level's word is **as one**: in turn first, then in the same breath. The map stays; one player's level is not touched. The three feeds and the fights on the way are as for one, and two may share them out. What needs both is the end: the bore, the strokes, the words.

### The bore

A grip on either side of the clamp (`levels/l5_engine/pair_pull.gd`). Arms tire in 3.6 seconds and rest in 1.9. While nobody pulls, the bore slides back to where it last bit. So they pull in turns. Three times it bites: there one alone only holds it, and it takes both at once for a good second.

| | One | The other |
|---|---|---|
| **Does** | pulls while the other rests | the same, turned about |
| **Feels** | in the hands: how tired the other one is | the same |
| **Cannot** | bring it from one bite to the next alone, or past a bite | |

*They say:* "I'm slipping. Take it." "Got it. Rest. Both on three." *A try and a success:* it groans and slides back; or it gives with a crack and sparks. *Alone for 30 s:* it comes out as for one.

### Nine seconds

Three strokes, nine seconds apart, on the same nine lamps. The first is anybody's, the second has to be the other one's, and the third is struck by both within 1.3 seconds of one another. A stroke by the wrong hand rings dull and costs nothing. One that comes too late starts the nine seconds again and changes nothing about whose turn it is. Alone it is three strokes, as before.

### The words

The same four words on the same seven irons, said together: no two notes of a word by the same hand. The same hand twice, and the word begins again with that note. When nothing has come for a while the next iron glimmers, only for the one whose turn it is. Alone it is as before.

### What had to become one thing for both

- **Everything after the bore** was the host's alone: the bore flying out, the silence, the collar's lamps, the cards, her answer, the water, the end of the wind, the last picture. The host decides now, and both machines show it. Whoever comes late is told how far it is, which stroke, and which word. The first save up on the shore waits until both are out; if whoever is up first leaves the game, the one below still has the whole way before them.
- **The first look, the last fight and the wound** wait until both are there and on their feet, and say so to whoever is first.
- **The Brood Mother** is let out of her case on both machines. The guest's copy used to sleep on.
- **The water on the way out** has one height, and waits for the lower of the two. It hurts whoever is under it.
- **The draughts** carry each player on their own machine.
- **The feeds, the stamps, the loader's noise and the scar** are seen and heard by both. The collar and the irons have names.

### Left out

*In Step* at the feed lines wants a second wheel out of sight of the first, and there is no place for one. The chord that stuns the Brood Mother needs two forks.

*Checked by* `levels/l5_engine/test/pair_engine.gd` (rooms sight, feeds, ring, leave, come, rise, iron, last_word, bore, strokes, words, out).
