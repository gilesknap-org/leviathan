# Building for two: the `Coop` interface

For anyone who makes levels or puzzle pieces. The design is in [COOP.md](COOP.md). The code is in `deep/game/coop/`; the example below is real:
[`coop/example/shared_valve.gd`](../game/coop/example/shared_valve.gd).

**The rule.** The host decides, the guest asks and shows. Write your object as for a solo game and let the host run it. In a solo game every
call here still works and means "this machine", so there is no need for `if Coop.active`.

## An object both can use

```gdscript
class_name SharedValve extends Interactable

var quarters := 0

# 1. Pressing "use". Runs on the host only, whoever pressed. `player` is Marlow or Moss.
func _use(_player: Player) -> void:
	_turn()

# 2. Anything else a player does to it: ask. The host gets coop_asked().
func kick() -> void:
	Coop.ask(self, &"kick", 3)

func coop_asked(player: Player, what: StringName, value: Variant) -> void:
	if what == &"kick" and player.global_position.distance_to(global_position) < 4.0:   # Never trust, always check.
		# `value` is plain data of any type at all: test `value is float` before using it as one.
		_turn()

# 3. A moment both should notice: tell. Both get coop_told(), the host at once.
func _turn() -> void:
	quarters += 1
	Coop.tell(self, &"creak", quarters)

func coop_told(what: StringName, value: Variant) -> void:
	Sfx.play(&"switch", global_position)

# 4. What lasts. Group "persistent", as for saves. Checked ten times a second.
func save_key() -> String: return Persistent.key(self)
func save_state() -> Variant: return quarters if quarters else null
func load_state(value: Variant) -> void: ...    # From a save, and for someone who joins late: at once.
func show_state(value: Variant) -> void: ...    # Optional. On the guest, as it changes: animate. null = back to the start.
```

Without `show_state`, the guest gets `load_state`, and never hears of a change back to `null`.

`Pickup.drop()` needs nothing more: the host's is shown to the guest and goes when it is taken; on the guest the call does nothing.
A level's `_start()` runs once both are in. Until then the world stands still for whoever is there first, so signals connected there miss nothing.

## Things that move

Put the node in group **`coop_moving`**. The host's transform is copied 20 times a second and shown smoothly; on the guest its own
`_physics_process` and `_process` are off. People standing on it stay on it. Already in: `ElevatorPlatform`, `WaterVolume`, every
`AnimatableBody3D` outside a `Door`. Not needed for anything that is a function of `WorldFx.current.time` (tides, rafts) or `Coop.clock()`, which agree already.

## Who

| | |
| --- | --- |
| `Coop.players()` | Marlow first, then Moss; the same order on both machines. One player in a solo game. |
| `Coop.partner_of(player)` | The other one, or null. |
| `Coop.mine(player)` | Whether this machine's person moves this one. Only those have a view, hands and a HUD. |
| `Coop.number(player)`, `name_of(player)` | 0 Marlow, 1 Moss. |
| `Coop.together()` | Both are in the level now. |
| `Coop.host`, `Coop.guest` | Who decides. A solo game is its own host. |

Read `player.motor.crouched`, `view.yaw`, `view.forward()`, `velocity`, `alive`, `health` on either. **Only move your own:** `if Coop.mine(player): player.motor.push(...)`.
`take_hit`, `place` and `top_up` may be called on both from the host; they find their way.

## Often, and in step

- `Coop.ask(self, &"steer", x, true)` for steering and the like: many times a second, only the newest matters, some may be lost.
  Show the result from state, `coop_moving`, or `Coop.tell(..., true)`.
- `Coop.clock()`: seconds on a clock both share, to a few milliseconds. Judge "within half a second" by it:
  send `Coop.clock()` as the value of `ask` and compare the two on the host. Refuse values more than half a second from the host's own.
- `Coop.signs.count(when)` shows the shared three-count. Signals `Coop.pointed(player, at)` and `Coop.gestured(player, what)`.

## Two layers of one level

Group **`coop_only`**: gone in a solo game. Group **`solo_only`**: gone when two play. Taken out as the level enters the tree, before any `_ready`, navigation or save key.
Nothing outside a layer may refer to a node in it. Bake navigation with both present and keep gates out of it (doors already are). A mesh of its own that is there for one only and can be walked on (`L.mesh(..., group=)`, solid) gives two a walking map of their own, `nav_two.res`; `Coop.prepare()` puts it in, and `run.sh test one_way` sees that nobody walks on what is not there.

## Which machine runs what

| | Host | Guest |
| --- | --- | --- |
| `TriggerVolume`, `EncounterZone`, `Checkpoint`, `Secret`, `HazardVolume` | For both players | Off. Put one in group `coop_local` to run it here for this machine's player. |
| Your own subclass of `TriggerVolume` or `Area3D` | Runs | Runs too: start with `if Coop.guest: return`, or look only at `Coop.mine(player)`. |
| `Interactable.use` | For both | Asks the host. Group `coop_local` uses it here. |
| Anything that takes the camera or the controls (`TableGame`) | Must be in group `coop_local`, or the guest's press takes over the host's screen | The same. What lasts goes to the host by `Coop.ask` |
| `used` and `_use` of what the guest pressed | Yes | **No.** React to the flag it sets, or let the host `Coop.tell` both |
| `Game.set_flag`, `set_objective`, `Story.direct`, `recording`, `cutscene` | Repeated on the guest | Do nothing, so a level script may simply run on both |
| Signals `switched`, `opened`, `taken`, `completed`, `broken`... | Yes | Yes, when the change arrives: good for lights and dressing |
| Enemies: spawn, `take_hit`, `died` | Yes | Copies. **Never spawn one on the guest:** `if Coop.host:` |
| `Sfx.play` with a place, `Fx.*` | Repeated on the guest | Heard here only |
| `Sfx.play(x)` without a place | Here only | Here only |

A fight kept asleep (its enemies taken out of the group `enemy`, the zone hidden or its processing off) is woken on the host only, and copied.
Ask where anybody is, not where `player` is: `Coop.players().any(...)`. On the host `player` is only Marlow.

`enabled` on interactables and grapple points and `active` on hazards are copied too.
Anything of your own with `take_hit(hit)`: make its first line `if Coop.relay(self, hit): return`.

## Fitting a room for two into a level

As Station Nine does it: `levels/l1_station/pair.py` puts the nodes and takes the furniture out, `pair_*.gd` hold one room each and use the pieces of `coop/puzzles`.

- `layer="solo_only"` or `"coop_only"` works for `L.piece`, `L.stairs`, `L.rail` and `L.slope`; for an `L.mesh` without collision use `group=`. Navigation counts both layers. A wall that two have and one has not is better built in the script, or one player's enemies walk round nothing.
- Write the class, then `run.sh import`, then build. Otherwise the log says `no usable class` and the node is a bare marker.
- `ValveSet.places` moves its wheels, cards and dials to where the level has walls. `LiveShutter.open_for_good` keeps a shutter up once a flag is set. `FallCatcher.splashes = false` for a drop without water.
- Glass: put the body in the group `pane`, and they can point through it.
- A swing carries somebody about 2.5 m from the lip on to a deck 4 m down. The jump lets go of the Line.
- Look for the way round: a ladder from above, a secret below, a ledge a fall ends on. Whoever can get somewhere must be able to get on, or be caught.
- Each room opens by itself when its partner has been gone for `CoopTale.ALONE` seconds.

## Quiet puzzles

`QuietPuzzle` does it for all of them. Each player's hand moves pieces on their own machine at once, and the host is told: a move of a
piece is asked for as a place, a struck `KeyPiece` is struck on both machines, so timers, voices and boards run alike on both. The host alone
finds the answer. In a puzzle: keep everything that is not a piece's place in `_more()`; for a key that the puzzle strikes by itself
on both machines call `strike()`, not `press()`; and `_celebrate()` runs on both.

## Trying it

`GODOT=~/tools/godot-4.7.2 deep/tools/run.sh headless --script res://coop/tests/pair.gd -- delay=40 loss=2` plays two real processes against each other.
Add `only=doors,fight` for a part of it, `only=hostile` for a guest that sends rubbish, `only=friend` for a warden after the truce, or `level=l2_workings` to work every switch, door and lift in a level of the game and compare.
A `level=` run also climbs every ladder, plays the first three fights and the level's own boss, and should end in PASSED. It works for every level.
`run.sh test coop` checks who may join and what is accepted. Runs side by side on one machine do not see each other: `run.sh` gives each its own `COOP_FIND_PORT`. Import first when classes or assets are new.
By hand, start the game twice: Two players, Host a game; then Join a game, address `127.0.0.1`.
