# Halden Heights (`heights`)

Brief from the director. Read ../PEOPLE.md first.

**Feeling.** A company holiday village built in a cavern so that nobody need ever leave: a 1950s British seaside front under a painted sky, with a sun on a rail.
Mint, coral, butter yellow, striped awnings, bulbs, a boating lake with swan boats, a big wheel, mini-golf, an arcade, a tea room, a row of show homes with cardboard dinners. Bright and funny
first, uneasy second: the sky's paint peels to rock, the sun sticks and jerks, there are ropes of webbing under the pier, everyone's deckchair is still out.
**Landmark.** The big wheel against the false sunset, with a lamp blinking at the top: Mr Dobbs, stuck there since August.

**Flow.** `cs_heights` at the turnstile. You come up by the staff stairs from the Kettle and go back down by them. The cable car to the Workings leaves from the Kettle and takes three brass tokens, from three attractions here in any order:
1. **The Arcade:** dark, neon, cabinets that light when you pass. A shooting gallery that really plays (with the rivet gun), then the ducks stop and the skitters start.
2. **Nine Holes:** mini-golf through a haunted windmill, a volcano and a model of the mine. Spanner as putter. Hosts in deckchairs that you hope are dummies. Some are.
3. **The Lake:** swan boats on a chain, a tunnel of love with something in it, the wreck of the lifeguard's tower.
Rescuing Dobbs (optional, rewarded): restart the wheel and hold the control booth while it turns; the ride up is the view of the level.
**Finale.** The parade: the tannoy announces it, the lights go up, and **Happy Haldie**, the company's mascot, a four-metre animatronic drill bit in a bow tie,
rolls out on its float with skitters pouring from its hatches and the jingle running slow. A big, funny, fierce fight along the promenade with fairground machinery to use against it.
**Combat level:** between levels 1 and 3: skitters, hosts, one stalker in the dark of the tunnel of love. Rivet gun, flares, spanner; no breacher yet.
**Toys everywhere:** ring the bell, test your strength, photograph boards, a coin telescope, a piano. Scores go to the Kettle's board. Keepsakes: record, darts, stamp.
**Clue.** The painted sky has cracked along a perfectly regular curve, and the staff have filled the crack four times (dated).
**Direct lines:** dh_tokens, dh_parade.

---

# As built

## The place

x runs along the promenade, east (+x) to west; the lake is south (+z), the town and the hills north (-z). You arrive at the east end and the wheel stands at the west end, so the first
view through the turnstile closes on the landmark. The whole seaside is 120 x 90 m inside a painted dome in a rock cavern; behind the sky is a narrow backstage.

```
 north   ......... backstage: scaffold, spare suns, Sky Control over the cable's hole .........
         [Haldie Crescent, on the shop roofs]  [cable station]  [Nine Holes + Model Village]
 west    [float shed][photo][rock][tea room]   (station stair)   (golf gate)  tram  strength   east
  WHEEL  ==================================== promenade ================================= turnstile <- Staff Passage
         carousel   jetty    bandstand/compass     kiosk            stalls     fortune
         [ Tunnel of Love ]  lake, tower   [ PIER + ARCADE ]   dodgems   helter-skelter   beach
 south
```

Maps: `heights_front.png`, `heights_water.png` (lake and under the pier), `heights_crescent.png`, `heights_gantry.png`. They show marks and rock; most of the level is its own geometry.

**Loops.** Promenade - beach - under the pier - trap door - arcade - pier. Promenade - shops - station stair - Crescent - stage door - gantry - scaffold - golf (through the sky panel once hole nine is
in). Jetty - swans - tunnel - staff door - plaza. Helter-skelter up by ladder, down by the slide.

**The three tokens, in any order.** The sky goes with them: noon, afternoon after one, a sunset that sticks after two, parade night after three.
1. *Arcade.* Shoot 200 points of ducks in 40 s with the house's rivets. The ducks stop, the lights go, skitters come through the cabinets. The token is in the cashier's cage.
2. *Nine Holes.* A quiet place: no fight, no enemies. The way to the token is the Model Village, which holds the puzzle `railway`; the token appears on the stand by its door. The golf is for fun, a
   score for the Kettle's board, and hole nine opens the sky panel to the backstage.
3. *Boating lake.* Ride a swan into the Tunnel of Love. A stalker walks the island in there. The token stands in the middle of it.

A rivet gun lies on the gallery's counter for whoever left Station Nine without one; it is for keeps, and is not there for anybody who has one. The gallery shuts as soon as it is won, and opens again only for whoever dies before the fight is over. The rivets it lends are never saved: meanwhile `Loadout.own` holds the player's, for saves and for the other's game, and what they find goes there.
**A won token is pointed out** (`token_cue.gd`). Both players get the words "Pick up the brass token" for 8 s and a small coin over it, or on a ring round the middle of the view when it is out of sight, until one of
them takes it; also after a load. The winner's own view turns to it once, in 0.7 to 1.5 s: only while they stand still with nothing pressed, no fight and no enemy in sight, with the token behind them and nothing between.
Any touch of mouse, stick or button ends the turn. The winner is whoever made the last hit in the arcade, held GO last at the railway, or stood on the lake's island first; the lake's token is not pointed out before that.
Tests: `proof.gd -- token` for one, `pair.gd -- level=heights only=tokens_host` and `only=tokens_guest` for two.

Whoever wins the arcade fight is sent to the cashier's cage by the objective and its marker. With three tokens the loudspeaker calls everybody to the parade (`dh_parade`) and the marker leads to the promenade, after the parade back out by the turnstile. If somebody stands in the parade's way when the third token is taken, it begins at once. A board by the first tees says where the golf token is.

**The finale.** With three tokens, crossing the middle of the promenade starts the parade: the shed opens, the float rolls out, Haldie gets down. He has three phases. His weak point is the engine behind the
hatch in his back; it opens when he runs into something solid, when he lets the skitters out, or when the fairground gets him: the carousel (lever by the ponies), the dodgem floor (switch), and four crates of
fireworks. Then the gate in the turnstile frees itself.

Haldie does not swim: if you stand in the lake he throws sticks of rock from the promenade. He lets skitters out only when he can see you, and throws rivets to the crowd when you have fewer than twelve.
As the shed opens two bags land beside you, rivets and an injector, again at every try; the game is saved just before. At most two skitters are out at once.

**The way out** (`gate.gd`). Nobody leaves before the parade is over. The gate in the turnstile folds back for whoever comes in from the passage and shuts behind them; from inside it stays shut. Which side of it a player
is on is kept for each of them, so whoever is out there, after a load or a fall or because they lingered, can always come in, and the other one cannot slip out past them. It needs nothing in the save: only `heights_parade_done`.
10.5 s after the parade, when the music and the rockets are done, it folds back for good: a bell, lamps round it, `dh_leave`. The level ends at the far end of the Staff Passage (`WayOut`), for two when both stand there.
The cable station is only to look at: the car hangs behind a closed rail with its gate shut. The hole in the sky and the tunnel behind it stay. `heights_paid` is no longer set or read here.
Test: `proof.gd -- gate old_saves` for one, `pair.gd -- level=heights only=end` for two.
Up again later (`Game.looking`): `Play/CheckStairs` is where one stands, the gate is open, `WayOut` does not watch, and the call plate by the door
(`Play/ToKettle`, the shared `WayBack`) leads down to the Kettle's `StopStaff`. Tried by `test/proof.gd arrive`.

**Mr Dobbs** (optional). Pull the lever and stay within 15 m for 62 s, or ride along. Nobody is left hanging: with somebody in a shut car the wheel goes on until they are down. After that the wheel turns by itself and can be ridden: the view of the level.

**Toys.** Piano, coin telescope (finds Dobbs), photograph board, strength tester (the bell drops amber), slide, fortune teller, 39 cabinets (six games that nearly work; the first of each talks back), gramophone, ponies, dodgem floor.
Scores: flags `score_gallery`, `score_strength`, `score_golf`.
**Keepsakes.** `keep_record` (gramophone in Sky Control), `keep_darts` (behind the ducks), `keep_stamp` (committee house).
**Secrets.** Lifeguard's tower, under the boardwalk, Sky Control, top of the slide, behind the ducks. Six pieces of amber.
**The clue.** The crack in the north sky has the same length and the same curve every time it is filled: four dated boards along it at the west end of the Crescent, `LogSky`, and the notice in Sky Control.
**Height boards.** Haldie with his arm out, underside at 1.31 m (`dress.TALL`; Tully is 1.30 m, see `HEIGHTS_REGISTER.md`): one just inside the turnstile, in view as Tully's line ends, one by the wheel's steps. `cutscenes/cs_heights.gd` ends on the small print of the second,
so that board has to stay at (-38.45, 1.02, 4.9), facing south.

## How it is made

| file | what |
|---|---|
| `layout.py` | rock, passage, views, order of building |
| `front.py`, `town.py`, `golf.py` | ground and buildings |
| `rides.py` | everything that moves, as `part__*` meshes that the scripts copy |
| `dress.py`, `more.py` | stalls with stock, toys, litter, signs, rooms, roofs, backstage |
| `make.py`, `palette.py`, `signs.py`, `sounds.py` | mesh helpers, materials, sign atlases, synthesised sounds |
| `play.py` | what happens; `heights.gd` runs it, `gate.gd` lets nobody out |
| `test/walk.gd`, `test/proof.gd` | a bot from start to exit; golf and wheel by number |
| `test/strays.gd` | whoever gets lost in the arcade's fight comes back |
| `test/pair_loan.gd` | the gallery's rivets are not saved when the other comes to a checkpoint meanwhile |

The sky is a mesh with its own shader (`sky.gd`): colour, sun position, sun light and fog per stage, and separate moods for the arcade, the tunnel, backstage and the passage.
The light, the shaders and the palette are being tuned on a real graphics card on branch `look/heights`. SDFGI is on in `sky.gd`; on a machine without a card it cannot see the painted sky and
turns shadows black, so pictures made there show neither the brightness nor the shade a player gets.
**Falls.** Anyone who stands off the walking mesh in a pit for five seconds, or in a pocket behind the scenery for fifteen, is put back where they last stood (`heights.gd`, `_put_back`).
The sign fonts are from Google Fonts under the SIL Open Font License (Alfa Slab One, Bowlby One SC, Caveat Brush, Chango, Limelight, Lobster, Rammetto One, Rye, Shrikhand). Only pictures of the letters
are in the repository. Everything else, sound included, is original and generated by the scripts.

## Railway

`L.puzzle("railway", 23.6, 0.6, -24.8, 0)`: door in the middle of the south wall, -Z leads in. The village hall is built round it with 0.44 m to spare. The real room
is in place: its doorway and the hall's line up, its floor is level with the sill. The token by the door appears when it is solved.

## Nothing hangs in the air

The scan of `docs/FLOATING.md` found 958 things at first and finds none now; `mended` is set. Nearly all of it is cured in the layout; `rests.json` only sets down the lamp and the book on the night watch's desk.
- `make.py` does the common part: rows of bulbs sit on a wire with stems to the wall behind (`hang`), strings are tied to what is at their ends, `cord(a, b)` is a single line. Strings and lines go into meshes called `Cords…`,
  which the scanner takes for ropes.
- The gantry behind the sky stands on six pairs of legs in lifts, and both backstage stairs have stringers and posts. None of the new legs has collision.
- Exceptions: the painted sky, the sun on its rail, the swan boats, the gulls. Big wheel, ponies, floats, gallery ducks, cable car, mill sails and the railway's table are each `whole`: models of loose parts.
- The wheel, the points levers and the toy big wheel of the railway puzzle stop just short of what carries them. The village hall adds an axle, three brass feet and a chimney (`golf.py`, `railway_fittings`), so the shared
  `puzzles/railway/railway.gd` is as it was. If the puzzle is ever used elsewhere, its own parts want lengthening there.
- The navigation has the same ways: 44 squares of 25 cm went and 36 came, out of 238,929, all beside posts and stands.

Before and after: `heights_float_a.png`, `heights_float_b.png`, `heights_float_ladder.png`.

**The blue paint and the painted sky are two materials.** `sky` is a tin of paint like the others; the dome wears `dome`. They once shared the name `sky`, and every blue teapot, jar, flag and step wore a piece of the dome, holes and all.

**Glow and paint in one mesh.** `glow.gdshader` and `seaside.gdshader` both kept an instance uniform in slot 0, so in a mesh that began with bulbs the paint's 0 put the lights out: the bulbs of the tram, the gate and
the wheel's stand never shone. `loose` now has slot 2. Other shaders with instance uniforms (`world/shaders/emissive.gdshader`, `puzzles/core/rim.gdshader`, `levels/garden/bloom.gdshader`) would do the same to each other in one mesh.

## What has been tested

By a bot that cannot be hurt, in one go from the turnstile to the end of the level (`test/walk.gd`, `calm=1 honest=1 skip=tower seed=`):
- With `honest=1` nothing helps it: no stuck-jump, no teleport, no scripted `use()` or `solve()`, no free rivets. It aims and presses the real keys, prints each jump for a ledge and any frame in which something
  else moves the player, and stops where it sticks. On staging `27f0eb87` (the climbing change in) seeds 1, 2 and 3 all finish, in 330 to 567 s, with all three tokens. The opening cutscene sets the player down past the
  turnstile; nothing else moved them, the put-back rule included.
- After the floating things were mended (branch `float/heights`) seeds 1, 2 and 3 finish again, in 363 to 462 s, never stuck. Seed 1 had been stopping at (14.7, 0.6, 32.6) in the arcade: only the walker did, which stood
  aiming at enemies it could hear under the floor. A player held against the same spot gets away in all 16 directions. The walker now forgets enemies while no fight is on.
- With real fights (`honest=1 retry=1 seed=`, without `calm=1`) it dies as anyone does and goes on from the last save, up to six times from one save. On Standard sixteen walks out of sixteen finish, with none to three
  deaths each, all at the parade. The same seed does not give the same walk twice.
- The attractions are done in one fixed order only.
- `tour=1` goes to every mark on foot: 48 of 54. The other six are the flare on the tunnel's staff ledge, three things in the float shed (shut until the parade has left it) and two on top of the helter-skelter (the bot
  cannot use a ladder). Each is reached with held keys.
- `test/proof.gd held`, `held2` and `held3` walk single spots with held keys. Forward alone does not get on to the lifeguard's tower or the jetty from the lake, nor past the turret on the tunnel's staff ledge; a jump does.
- A swan boat pushes a walker along the lake bed until it has passed.
- No trench at the railway room's threshold: rays every 5 cm from 0.8 m inside to 3 m outside, in seven lines across the door, find nothing below the floor (`test/proof.gd sill`).
- `test/proof.gd traps` floods outward from the walking mesh over real floors: 26 small spots have no way out, and the put-back rule covers all but one, near (64.8, 6.2, 1.8), on the roof of the way in. Nobody gets there: the only place high
  enough to jump from is the helter-skelter, and it falls short (`test/proof.gd roof`); the grapple holds only on its own points, and there are none here.

By bots that can be hurt, which use no ponies, rink or fireworks:
- The parade on Standard, twelve tries each: average skill won 8, competent 11. A fight lasts one to two minutes. Won or lost, they get rivets and injectors dropped within six metres when short of them, which the bot
  does not fetch by itself (`_help_yourself` in `test/walk_stage.gd`).
- The lake token on Story and on Standard, once each at both skills: all four got it. The worst was average on Standard, down to 49 health.

Not tested: a person, a controller, how anything sounds, two players, frame rate.

## Notes for the director

- `core/level/water_volume.gd:45` stops with a script error whenever a player leaves water, in every level: the builder puts water meshes in the group `water` too (`build_level.gd:407`), and the loop
  expects only `WaterVolume`. `player_left` is then never sent. Suggested: `for other: Node in ...: if other is WaterVolume and other != self and other.overlaps_body(body):`.
- `enemies/skitter.gd:267` (`_crawl`): `slerp` between two almost equal normals prints "axis must be normalized" now and then. Suggested: `_normal.lerp(under.normal, 0.35).normalized()`. Not tried.
- Music is the theme `heights`, tense once the sun has stuck; most sounds are the shared recordings (`SHARED` in `parts.gd`). `sounds.py` still makes eleven: the ponies' organ, the sun's squeal, the gallery
  bell, fireworks, Haldie's hello and laugh, the piano, and four small ones. **Nobody has listened to those**, least of all to the ponies' tune.
- `build_level.gd` puts every one-off mesh on one body whose surface is metal. `heights.gd` sorts them again by the first part of their name (`wood__deck`). Suggested for the builder: read the surface from
  the name.
- `CisternGround._walks` takes an enemy under a floor for one beside the player when the storeys are less than 3 m apart, so it is never brought back. `HeightsGround` adds
  `absf(path[-1].y - player.global_position.y) < 1.4`; the original may want it too.
- The gallery's range behind the counter is an island in the walking map: near() in `enemy.gd` sends an enemy there, no way leads in, and it ends on the sand 2.2 m below. `HeightsGround._keep_in` turns
  such goals round to the counter, and `_bring_back` brings back whoever got lost all the same: after 9 s outside, or 25 s without having met a player; the fourth time they are gone, but only once nobody sees them. `test/strays.gd` puts
  them where they got lost. In the shared code two things remain, not changed: `EncounterZone._makes_way` takes the player's steps, or each new lap of a loop, for headway, so that its 25 s start again;
  and `CisternGround._bring_back` gives up when no entrance suits.
- `Keepsake` lives in `levels/l2_workings`; the stamp and the darts use it here too, so it might move to `core`.

## Words the player reads (draft, for the copy editor)

Signs, by key in `signs.py`; a stroke is a new line:

- `welcome`: HALDEN HEIGHTS / where the sun always shines, eight till six
- `way_out`: REST PERIOD OVER / Please resume work
- `arcade`: AMUSEMENTS
- `arcade_sub`: everything here is a game
- `rock_shop`: THE ROCK SHOP
- `photo`: SMILE! Photographs
- `tea`: The Second Shift Tea Room
- `floats`: PARADE FLOATS / keep clear when jingling
- `cable`: CABLE CAR / For the Workings, board at the Kettle.
- `golf`: NINE HOLES / (ten since the subsidence)
- `village`: THE MODEL VILLAGE / everyone is home
- `club`: THE CLUBHOUSE
- `lake`: BOATING LAKE
- `love`: Tunnel of Love / LIGHTS WILL BE DIMMED
- `wheel`: THE BIG WHEEL
- `dodgems`: DODGEMS
- `carousel`: The Galloping Pit Ponies
- `helter`: HELTER-SKELTER
- `gallery`: SHOOT DUCKS, WIN A TOKEN
- `prizes`: PRIZES
- `strength`: TEST YOUR / STRENGTH
- `icecream`: ICE CREAM
- `crescent`: Haldie Crescent / SHOW HOMES  PLEASE WIPE FEET
- `committee`: RESIDENTS' COMMITTEE
- `sky_control`: SKY CONTROL
- `tickets`: TICKETS
- `jetty`: SWANS THIS WAY
- `hours`: DAYLIGHT / Sunrise 08:00 / Sunset 18:00 / (Sundays by arrangement)
- `no_running`: NO RUNNING / unless advised
- `tide`: HIGH TIDE / Tuesday, when Alf fills it
- `gulls`: DO NOT FEED THE GULLS / They are a gramophone
- `height`: YOU MUST BE / THIS TALL / TO RIDE / Hair does not count
- `height_far`: BIG WHEEL: FAR END / Measure here. Save the walk.
- `restart`: IF WHEEL STOPS / pull lever. Stay by it. / It likes company.
- `lost`: LOST PROPERTY / 1 glove. 1 hat. 1 leg / (wooden) (we hope)
- `staff`: STAFF ONLY
- `sky_door`: this is not a door
- `deckchairs`: DECKCHAIRS / Free to staff. Please / report any that move
- `to_village`: TOKEN AT THE / MODEL VILLAGE
- `mercy`: EIGHT STROKES MAXIMUM / After that we both know / how you feel
- `waive`: INCIDENT RULE / In the event of an incident / play all nine holes. / Then report it.
- `cable_shut`: CABLE CAR / Board downstairs / at the Kettle
- `no_exit`: NO EXIT / UNTIL THE PARADE / IS OVER
- `swan_rules`: SWAN PASSENGERS / Keep arms inside the swan. / Whisper in the tunnel. / The swans can hear you.
- `rinkpower`: FLOOR POWER / Feet off, please
- `fireworks`: FIREWORKS / SAVE FOR PARADE
- `beach`: BEACH / Sand counted nightly
- `lifeguard`: LIFEGUARD / back in five minutes
- `piano`: PLEASE PLAY / not after six
- `menu_ice`: FLAVOURS / Pea / Pea Ripple / Vanilla (pea) / Ninety-Nine: one flake, / ninety-eight peas
- `menu_tea`: TODAY / Tea / Stronger tea / Tea for people who drill / Scone, historic / Soup of the day: Tuesday / Cake: ask Olwen. Bravely.
- `scores`: GALLERY CHAMPIONS / 1  K. Sparrow   410 / 2  O. Pike   400 / 3  O. Pike (left hand)   380 / 4  C. Lamb   10
- `fill1`: FILLED 2 MAR
- `fill2`: FILLED AGAIN 14 APR
- `fill3`: AGAIN 9 JUN
- `fill4`: 1 AUG. WIDER. WHY
- `hole1`: ONE / An Easy Start / par 2
- `hole2`: TWO / The Dog's Leg / par 3
- `hole3`: THREE / The Haunted Mill / par 3
- `hole4`: FOUR / The Heaves / par 3
- `hole5`: FIVE / Mount Productivity / par 4
- `hole6`: SIX / The Small Mine / par 3
- `hole7`: SEVEN / Round the Light / par 4
- `hole8`: EIGHT / Mind the Water / par 4
- `hole9`: NINE / Into the Blue / par 3
- `s_floss`: CANDY FLOSS
- `s_ducks`: HOOK A DUCK
- `s_coconut`: COCONUTS (GLUED)
- `s_hats`: HATS & BUCKETS
- `s_hoopla`: HOOPLA
- `s_whelks`: WHELKS, TINNED
- `s_toffee`: TOFFEE APPLES
- `s_news`: YESTERDAY'S NEWS
- `s_fortune`: MADAME HALDEN SEES
- `s_balloon`: BALLOONS
- `tram`: THE FRONT, AND BACK
- `tram_side`: HALDEN HEIGHTS TRAMWAY
- `puppet`: MR HALDIE'S PUPPETS
- `change`: CHANGE
- `claw`: ALMOST!
- `cab0`: DRILL!
- `cab1`: LUNCH
- `cab2`: SHIFT CHANGE
- `cab3`: ORE DEAR
- `cab4`: QUEUE
- `cab5`: LIFT
- `price1`: 3 goes / 1 regret
- `price2`: Free* / *from wages
- `price3`: Fresh / (in spirit)
- `photo_board`: ME ON MY HOLIDAYS
- `huts`: Dun Drillin
- `huts2`: Seam View
- `huts3`: Costa Halden
- `p_hiring`: SWIM / The water is safe. / The other water is not.
- `p_tea`: TEA IS A MEAL / Three meals a day. / Four on Sundays.
- `p_haldie`: DIG IN! / Haldie says: a rested miner / is a deeper miner
- `p_sun`: GET SOME SUN / It is on a rail. / Mind the rail.
- `p_home`: WHY LEAVE? / Your home. Your street. / Your sky, two coats.
- `p_wheel`: SEE THE MINE / from a place where / you cannot see the mine
- `p_swan`: Romance / Couples: Tue & Thu / Others: also welcome
- `p_parade`: THE PARADE / Daily at five / Attendance is a pleasure / and compulsory
- `postcards`: WISH YOU WERE HERE / (You are)
- `map`: YOU ARE HERE / and why not
- `notice`: NOTICE / The sun stuck at 5 again. / Do not hit it with the pole. / The pole is for the clouds. / Sky crack: same place, / same shape. Use more filler. / C. Lamb, Welfare
- `minutes`: COMMITTEE MINUTES / 1. Apologies: everyone. / 2. Hedge at No. 2 is paint. / Complaint upheld. / 3. Neighbours very quiet. / Letter of thanks sent. / 4. Neighbours are cardboard. / Letter withdrawn.
- `glass`: BREEZE / Supplied by ventilation

Prompts, notices and refusals:

- `gallery.gd`: Shoot the ducks
- `gallery.gd`: %d points     %d s
- `gallery.gd`: Score %d to win a token
- `gallery.gd`: Token won. Rivets still free
- `gallery.gd`: %d  %s
- `gallery.gd`: Winner!
- `gallery.gd`: Haldie says try again
- `golf.gd`: Play hole %d
- `golf.gd`: Hole %d   Par %d   Stroke %d
- `heights.gd`: Go back down the stairs to the Kettle
- `heights.gd`: Take the token from the cashier's cage
- `heights.gd`: Find three brass tokens
- `heights.gd`: Find two more tokens
- `heights.gd`: Find the last token
- `heights.gd`: Go to the promenade for the parade
- `machines.gd`: Start the ponies
- `machines.gd`: Switch on the dodgem floor
- `screen.gd`: Insert nothing
- `strength.gd`: Test your strength
- `strength.gd`: {fire} Swing     {interact} Walk away with dignity
- `strength.gd`: %d   You rang the bell
- `strength.gd`: %d   %s
- `token_cue.gd`: Pick up the brass token
- `toys.gd`: You will travel. Mostly down
- `toys.gd`: A tall stranger. Too tall
- `toys.gd`: You will come into money. It will be tokens
- `toys.gd`: Avoid swans
- `toys.gd`: A letter is on its way. From Wages
- `toys.gd`: You will have another go
- `toys.gd`: Play a note
- `toys.gd`: Look through the telescope
- `toys.gd`: Ride the slide
- `toys.gd`: Ask Madame Halden
- `toys.gd`: Take the record
- `toys.gd`: Lovely. One for the file
- `toys.gd`: Lovely. One for the other file
- `toys.gd`: You blinked. They always blink
- `play.py`, the call plate: to go down to the Kettle
- `wheel.gd`: Pull the lever
- `wheel.gd`: Mr Dobbs has gone to put the kettle on
- `play.py`: Halden Heights
- `play.py`: The Pier
- `play.py`: Nine Holes
- `play.py`: Tunnel of Love
- `play.py`: Haldie Crescent
- `play.py`: High score: 99,999. Yours: 0
- `play.py`: Your lunch has been taken
- `play.py`: Game over. Back to work
- `play.py`: Please queue behind yourself
- `play.py`: The lift is not a toy. This is
- `play.py`: Take Mr Lamb's rubber stamp
- `play.py`: Take the darts, one careful owner
- `play.py`: Back in Five Minutes
- `play.py`: Under the Boardwalk
- `play.py`: Sky Control
- `play.py`: Top of the Slide
- `play.py`: Behind the Ducks
- `play.py`: Sky Control, standing orders
- `play.py`: Parade supervisor's book
- `play.py`: Mon: Haldie waved.\nTue: Haldie waved. Arm still going at midnight.\nWed: asked Haldie to stop. Haldie waved.\nThu: took his fuse out. Put it in my pocket.\nFri: Haldie waved.\n\nFuse is in my pocket.
- `play.py`: Lifeguard's log
- `play.py`: 09:00  One bather.\n09:10  No bathers.\n09:15  Asked the bather's wife. She says he does not swim.\n09:30  The swans have gone round without being switched on. Going out to look. Back in five minutes.
- `play.py`: Show home No. 2, visitors' card
- `play.py`: Do sit down! Dinner is always ready.\n\nMother, Father and Little Tom are here to show you how much room there is. The fourth chair is for you.\n\n(In pencil) Why is the chair warm?
- `play.py`: Notice to swan operators
- `play.py`: Fourteen couples went in on Saturday. Thirteen and a half came out.\n\nDo not count aloud in front of the queue.
- `layout.py`: Use the plate beside the door to go down to the Kettle.

Logs (`play.py`): Sky Control, standing orders; Parade supervisor's book; Lifeguard's log; Show home No. 2, visitors' card; Notice to swan operators.
On screen (`*.gd`): objectives in `heights.gd` and `wheel.gd`; golf words, "It is only a game", "Haldie saw nothing"; strength words, "Office staff", "Tea trolley", "Loaded tea trolley", "Foreman", "Two foremen", "You rang the bell";
fortunes and photographer in `toys.gd`; cabinet messages in `play.py`.
