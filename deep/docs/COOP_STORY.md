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
| Model railway, Halden Heights | the trains and what they carry | the points and the orders | later |
| Ore carts, the Workings | drives the engine from its cab | points and hook, on the ground | later |
| Word cards, the Cisterns | reads her log | strips and cards | later |
| Lighthouse, Topside | shutters, and the marks on the coast | the prisms | later |
| Frightened nerve, the Fever | a drum | a drum | later |
| The Garden's song | half of the flowers | the other half | later |

The five optional puzzles stay as they are: either player can solve them.

**Parked: Induction rooms 4 to 10.** They are not fitted into any level. Do not build from older versions of this page, which gave them places in the Workings, the Cisterns, the Fever and the Engine. Until the Eye opens, no word and no frill may hint that the island is alive.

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
3. **Only on the director's word:** the other six main puzzles for two. Railway and lighthouse last: they lean on a lever somebody has to hold.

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
