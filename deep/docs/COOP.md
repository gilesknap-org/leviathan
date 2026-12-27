# Two players

Asked for by Giles on 2026-12-24: single player stays exactly as it is, and the same game can be played by two, with problems that
truly need both, in the spirit of Portal 2's co-operative mode. First players: Giles (controller) and Noah (mouse and keyboard), each on their own PC, same house.

## Principles

1. **Solo is untouched.** Everything here is inactive with one player. Same levels, same story; co-op adds and swaps pieces through a layer, never forks a level.
2. **Two minds, not two bodies.** A pressure plate each is not a puzzle. Good ones give the two players different *information*, *positions* or *tools*, so they must talk, plan and trust.
3. **Teach, twist, combine.** Each idea appears safely, then with a complication, then mixed with another idea, then under pressure.
4. **Failure is funny and cheap.** Seconds lost, never minutes. No puzzle can be made unsolvable; anything dropped comes back.
5. **Both always have something to do.** No waiting longer than about 15 seconds. Swap roles within each puzzle.
6. **Fights need both too.** One draws a warden's charge, the other takes the glands; one holds the light, the other shoots.

## Who

Player one is Marlow, in yellow-brown canvas and a copper helmet. Player two is **Moss**, the *Nellie*'s apprentice, in sea green with a cream helmet and a lamp of another colour: no gendered wording. Moss is present in cutscenes and does
not speak in the first version. Tully treats both with equal patience.

## Shared tools

- **The Line** (from the start in co-op). A winch line clipped between the two suits, or from one player to a ring. The anchor braces (crouch) and holds; the other hangs, swings, abseils, or is reeled in.
  Pull a partner out of a grab, trip a charging enemy with it, carry power along it from a live socket to a dead one. Reach 14 m. Either may unclip at any time.
- **The two forks** (after Vance's laboratory). A high one and a low one. High tightens living tissue (bridges stiffen, valves close), low relaxes it (valves open, folds let go). Struck together within half a second they make a chord that
  carries to things neither moves alone. Swap forks by handing them over.
- **Pointing.** A marker both can see, and a few gestures: wave, "wait", "now" (a shared three-count), high five.

## What each level adds (three or four each, replacing a solo gate or guarding a co-op secret)

| Level | Puzzles that need two |
| --- | --- |
| Station Nine | Control room and pipe tunnel: one sees the labelled diagram through glass, the other the unlabelled valves. Crane: one drives, one rides. Carrying power along the Line past water. |
| The Kettle | None needed. Darts, dominoes and a two-handed cooking game against Olwen's timer. |
| Halden Heights | Tandem swan boat, steering and pedalling. Mini-golf with one player moving the course. The wheel: one times the brake while the other jumps between cars. |
| The Workings | Counterweight lifts: each is the other's weight. Swinging a partner across the Bore. A drill rig with separate steering and power. Foreman: one hooks and holds a plate, the other shoots beneath. |
| The Cisterns | Two halves of a cave with opposite tides, joined by a sluice. One hears the stalker's position, the other sees the route. |
| Topside | Flying Kit's kite with the Line to carry a partner over a gap. Raising the mast to free Biscuit. |
| The Fever | Forks: walking a bridge the partner holds stiff, in alternation. Breathing valves in canon. |
| The Garden | Playing the garden as a duet. |
| The Engine | Two feed lines shut in step; the bore pulled by both; the nine-second rhythm struck alternately. |

## Technical contract

- Direct connection over the home network, no outside service: host or join from the menu, automatic discovery on the LAN with an address box as a fallback. Godot high-level multiplayer over ENet. Both must run the same build; say so clearly if not.
- The host owns enemies, encounters, doors, pickups, story and saves. Each machine owns its own player's movement, aim and first-person view, and reports hits; the host applies them.
- Everything saved already has `save_key`, `save_state` and `load_state`: use the same three to keep a level's objects in step and to bring in a player who joins late.
- `Coop.active`, `Coop.players()`, `Coop.partner_of(player)`. Nodes in group `coop_only` or `solo_only` are removed at load in the other mode, before navigation is used and before save keys are gathered. Saves are kept apart.
- **Nothing moves until both are in.** A level listens to its flags, levers and zones from its `_start()`, which comes after `Coop.gather()`. Until then the tree is paused on both machines, whoever was there first; the menu still opens, and the other one is announced as on the way.
- **Down, not dead:** at zero health a player falls and can be helped up by the partner (hold 3 s) for 30 s. Both down: back to the checkpoint, each with at least half health (not on Nightmare).
- Fights scale by number and mix, not by health alone. No friendly fire. Ammunition and injectors are per player; weapons, upgrades and amber are shared finds.
- Enemies choose targets through the `player` group by distance, noise, sight and who hurt them last.
- Cutscenes play for both and are skipped only when both hold the button. Menus do not pause the partner.
- Either player leaving is never fatal: the other carries on, solo gates return at the next checkpoint.
