# The Induction

**For two only.** The Halden Deep Induction Course: the compulsory safety training every miner had to pass in pairs, run down, sabotaged by damp, and still cheerfully announcing itself. The two-player menu starts here.
Story chapters stay hidden from two players until each is marked `pair = true` in `Game.LEVELS`.

Files: `deep/game/levels/induction/`. The ten puzzle rooms are those of `coop_test`, unchanged; their solutions are in [COOP_PUZZLES.md](../COOP_PUZZLES.md) (spoilers).
Nothing in here may hint that the island is alive. The soft floors, the frills and the gate that breathes are "damp", and Halden is quite sure of it.

## The way through

| | Stretch | New | Why here |
| --- | --- | --- | --- |
| – | Arrivals | the two-handled door | nothing else to think about |
| 2 | The Labelled Room | talking | no tools, nowhere to fall |
| – | Take the Line | clip, brace, let out, haul | one switch straight down; below is a puddle |
| 1 | The Window Cleaner | swinging | the same, now sideways |
| 3 | Live Wire | the Line carries current | on the flat: only slack matters |
| 5 | Dead Weight | the Line weighs | rings |
| 4 | Cargo | riding, and leaping off | everything about hanging, at speed |
| 6 | Push Me | the pusher | the longest swing: the Line's last word |
| 7 | The Lock-keepers | giving way | no tools: a rest for the hands |
| – | Take the forks | high and low | a gate that wants both; no drop, no hurry |
| 8 | Hold Me Up | my fork, your feet | |
| 9 | Canon | in turn | |
| 10 | In Step | together, out of sight | |
| – | The photograph | | both stand on the painted feet |

Between any two: a passage with a turn in it, a checkpoint that also makes both players whole, and at the end of each room its two-handled door.

## How it looks

The rooms stay plain slabs from `coop/puzzles`; `dress.gd` puts surfaces over them by their colour, so a changed room is dressed by itself. Cream over green tile, a striped lip on every high ledge, yellow doors
for two, plain wet rock for "damp" (never the living kind). `dress_ways.gd` fills the passages: Happy Haldie at each corner (`haldie.scn`, copied from the Heights by `make_haldie.gd`), posters, a loudspeaker, a numeral
before each room, and painted footprints that stop, turn back, go in a circle, cross over or stand politely face to face. More damp on everything from room 7 on, Haldie included. Only the passages and the two halls hold anything solid.
At the end both stand on the marks; the camera takes a real picture of the two of them (`photo.gd`), which each machine puts on its own certificate.

Pictures without a graphics card: `run.sh render --script res://levels/induction/tests/views.gd -- <folder> [only=way2,room5,certificate]`.

## Every sentence a player reads

All of the course's own words are in `words.gd` in that folder. One place to edit; the ids below are its keys.

### The loudspeaker

Caption `LOUDSPEAKER`. No voice recorded yet: a file `audio/voice/ind_<id>.ogg` is picked up by itself. Each is said once, as the first of the two walks in.

| id | Where | Line |
| --- | --- | --- |
| `arrivals` | Arrivals | Welcome to your induction. It is compulsory, and you will enjoy it. |
| `2` | Room 2 | Room one: speaking to a colleague. Please allow extra time. |
| `line` | The Line counter | Please take one Line between two. Budgets are what they are. |
| `1` | Room 1 | Two people cleaned this window last time. We still have one of the buckets. |
| `3` | Room 3 | The water in here is perfectly safe. So is the electricity. |
| `5` | Room 5 | You have both been weighed. We have agreed not to say. |
| `4` | Room 4 | The crane has passed its inspection. The inspector is resting. |
| `6` | Room 6 | Swinging on company equipment is forbidden. Please swing. |
| `7` | Room 7 | After you. No, after you. |
| `forks` | The fork counter | These forks test for damp. We have plenty. |
| `8` | Room 8 | Mind the floor. It is mostly damp. |
| `9` | Room 9 | Whistling underground is bad luck. Forks have not been ruled on. |
| `10` | Room 10 | You must finish together. Nobody has ever come first. |
| `end` | The photograph | Smile for the photograph. Your certificate expired this morning. |

### How the controls work

Shown low on the screen, once each, to the player it matters to. Buttons in braces are drawn. They say what a button does, never what to do in the room. Worded after Astra's page of two-player tools.

| id | When | Text |
| --- | --- | --- |
| `door` | first at a two-handled door | Take a handle each. Both hold {interact}. |
| `clip` | has a Line | Look at your partner and tap {grapple} to clip on. |
| `brace` | the Line is on | On solid ground, hold {crouch} to brace. Keep holding while you work the winch. *(or, where crouch is a toggle:)* On solid ground, press {crouch} to brace. Press again to stand. |
| `reel` | feet planted | Hold {move_back} to haul in the Line or {move_forward} to let it out. *(or, on a controller:)* Pull the left stick back to haul in the Line. Push forwards to let it out. |
| `hang` | first hanging | Lean to swing. Hold {grapple} to climb or {crouch} to slide down. |
| `ring` | first looking at a ring | Aim at a ring and tap {grapple} to clip on. |
| `unclip` | on the Line a long while, doing nothing with it | Look away from rings and your partner. Tap {grapple} to unclip. *(and, only while someone is hanging:)* Tap twice if either of you is hanging. |
| `fork` | first looking at a frill with a fork | Aim at a frill and press {melee} to strike your fork. |
| `trade` | has the wrong fork, half way through room 8 | Face each other. Both hold {interact} to swap forks. |

### Posters

Five of the course's own, drawn by `signs.py` in that folder (edit there, run it, import). All show Happy Haldie, the mascot from the Heights. The rest are the kit's existing posters.

| Way to | Headline | Under the picture |
| --- | --- | --- |
| the Line | TWO BY TWO | A lone miner is a late miner |
| Room 3 | DAYS SINCE AN ACCIDENT | Please ask somebody else |
| Room 4 | SAFETY COSTS NOTHING | So that is what we spent |
| Room 7 | MIND YOUR PARTNER | A new one takes six weeks |
| the forks | IT IS ONLY DAMP | Wipe it and move along |

Banner over the camera at the end: `WELL DONE, BOTH`. Large yellow numerals on the floor count the ten rooms.

### The certificate (`certificate.gd`, in place of the usual end screen)

HALDEN DEEP / **Certificate of Induction** / This is to certify that / **Marlow and Moss** / have been inducted together, as required / *(the photograph just taken)* /
Time taken · Times Marlow fell in · Times Moss fell in / Valid until this morning. Button: Go on.

### Titles, objective, switches

| Where | Text |
| --- | --- |
| Chapter title, menu, end screen | The Induction |
| Objective | Pass the induction together |
| Switches (after the button) | Take the Line · Take the forks · Throw latch |

### Menus (in `coop/ui/`)

| Where | Text |
| --- | --- |
| Host's lobby, under the buttons (replaces "Start when you like. Moss can join wherever you are.") | The Induction takes two. You can start when Moss arrives. |
| Host, when Moss leaves (`alone_screen.gd`) | **Moss is not here** / This chapter takes two. Your progress is saved at the last checkpoint. / To rejoin, Moss can choose Two players, then Join a game. / *(existing: Waiting for a partner. Your address is …)* / buttons: Wait for Moss · Return to title screen |
| Moss, when the host leaves | the existing "Lost connection to Marlow" screen, without "Carry on alone" |
