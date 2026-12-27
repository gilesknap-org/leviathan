class_name PairLocks extends CoopPiece
# The Drowned Stair for two (group coop_only). Four hand pumps of Vance's between the two shafts: what is pumped into the one
# comes out of the other, for as long as somebody has the handle. Nobody can lift themselves: the pump that raises a
# lock stands where one cannot float in it. So one goes up, and then has the other's way in hand.
#   Shore   at the mouth of the first lock: up goes whoever is on the raft
#   Ledge   past the first lock's far ledge: up comes the one who stayed
#   Brink   before the second lock: over goes whoever swims in it
#   Far     beyond it: over comes the last one
# While the first lock is full the second is drained, and one can walk its bed, and dry-shod to the lance.
# Whoever is left alone gets the tide back as one player has it: `one`. So do both, once they have been beyond the locks
# together: whoever is thrown back into the water later comes out again without calling the other all the way back.

## First lock, second lock: the middle of the shaft on the ground plane, and the mean water of one player's game.
const POOLS: Array[StringName] = [&"StairPool", &"WellPool"]
const MEAN: Array[float] = [2.2, 8.3]
## Where the water lies while nobody pumps, and what the tide still does to it.
const REST: Array[float] = [1.0, 7.6]
const SWELL := 0.4
## How far each goes up when it is filled and down when it is drained.
const FULL: Array[float] = [2.4, 1.75]
const EMPTY: Array[float] = [0.6, 1.1]
## Share of the way per second, with a hand on the pump and without.
const PUMP := 0.25
const LEAK := 0.8
## Name, which lock it fills, where it stands (put on the ground from here), which way whoever works it looks.
const PUMPS := [
	["Shore", 0, Vector3(-29.9, 4.2, 4.75), 90.0],
	["Ledge", 0, Vector3(-41.3, 7.2, 3.0), -112.0],
	["Brink", 1, Vector3(-46.7, 10.6, -6.3), 0.0],
	["Far", 1, Vector3(-47.2, 11.4, -20.4), 180.0],
]
## The first lock and its mouth, up to under the far ledge.
const FIRST := AABB(Vector3(-42, -1, 0), Vector3(14, 6, 12))
## Past the far pump, and up on the terrace, by whichever way.
const BEYOND: Array[AABB] = [AABB(Vector3(-50, 9.5, -37), Vector3(30, 11, 16.2)), AABB(Vector3(-21, 16.3, -52), Vector3(42, 9, 35))]
const STAGE := Vector3(-46, 8.25, -8.5)

## 1: all in the first lock. -1: all in the second.
var q := 0.0
var one := false
var been := false
var _shown := 0.0
var _aside := 0.0
var _alone := 0.0
var _puzzled := 0.0
var _flow := 0.0
var _swing := 0.0
var _handles: Array[Handle] = []
var _beams: Array[Node3D] = []
var _afloat: Array[Array] = [[], []]
var _raft: CisternRaft
var _rush: Array[AudioStreamPlayer3D] = [null, null]

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [snappedf(q, 0.005), one, been]

func take(value: Variant, now: bool) -> void:
	q = value[0]
	one = value[1]
	been = value[2]
	if now:
		_shown = q
		_aside = float(one)

## The water comes to rest by itself. Only that they have been over it is kept.
func save_state() -> Variant:
	return been

func load_state(value: Variant) -> void:
	been = value is bool and value

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	been = been or Coop.together() and Coop.players().all(func(p: Player) -> bool: return Pair.is_up(p) and BEYOND.any(func(at: AABB) -> bool: return at.has_point(p.global_position)))
	one = been or not Coop.together() and (one or _alone >= CoopTale.ALONE)
	var want := 0.0
	if not one:
		for pump: Array in PUMPS:
			if hands(pump[0]) > 0:
				want += 1.0 if pump[1] == 0 else -1.0
	want = clampf(want, -1.0, 1.0)
	# Both still in the first lock. Trying a pump does not cost them the clue
	var below := Coop.together() and Coop.players().all(func(p: Player) -> bool: return FIRST.has_point(p.global_position))
	_puzzled = _puzzled + delta if below else 0.0
	Pair.hear(&"d3_locks_two", _puzzled > 90.0)
	# Back towards the middle it runs by itself, and fast: nobody pumps and then gets to the raft in time
	q = move_toward(q, want, (PUMP if want * q >= 0.0 and want != 0.0 else LEAK) * delta)

## Height of the water in a lock when `share` of it all has been pumped one way or the other.
static func level(lock: int, share: float, tide: float) -> float:
	var here := share if lock == 0 else -share
	return REST[lock] + SWELL * tide / 1.25 + (FULL[lock] if here > 0.0 else EMPTY[lock]) * here

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	var was := _shown
	_shown = q if not Coop.guest else lerpf(_shown, q, 1.0 - exp(-10.0 * delta))
	_aside = move_toward(_aside, float(one), delta * 0.2)
	_place()
	_flow = lerpf(_flow, clampf(absf(_shown - was) / maxf(delta, 0.001) / PUMP, 0.0, 1.5), 1.0 - exp(-5.0 * delta))
	for player in _rush:
		if player:
			player.volume_db = linear_to_db(clampf(_flow, 0.0, 1.0) * 0.6 + 0.0001)
	_swing += delta * 5.0
	for i in _beams.size():
		_handles[i].enabled = not one
		var worked: bool = hands(PUMPS[i][0]) > 0 if not Coop.guest else _flow > 0.3 and (q > 0.0) == (PUMPS[i][1] == 0) and _near(_handles[i])
		_beams[i].rotation.x = lerpf(_beams[i].rotation.x, sin(_swing) * 0.32 if worked else 0.3, 1.0 - exp(-12.0 * delta))

## The guest is not told whose hand is on which: whoever stands at it.
func _near(handle: Handle) -> bool:
	return Coop.players().any(func(p: Player) -> bool: return p.global_position.distance_to(handle.global_position) < 2.2)

func _place() -> void:
	if not WorldFx.current:
		return
	for lock in 2:
		var by := lerpf(level(lock, _shown, WorldFx.tide) - WorldFx.tide - MEAN[lock], 0.0, smoothstep(0.0, 1.0, _aside))
		for thing: Node3D in _afloat[lock]:
			WorldFx.current.lift(thing, by)
		if lock == 0 and _raft:
			_raft.lift = by
		if _afloat[lock]:
			(Game.level as Node).call(&"lift_shore", POOLS[lock], by)

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	var play := get_parent()
	_raft = play.get_node(^"RaftStair")
	for lock in 2:
		var pool: CisternPool = play.get_node(NodePath(POOLS[lock]))
		_afloat[lock].append(pool)
		if play.has_node("Pads" + POOLS[lock]):
			_afloat[lock].append(play.get_node("Pads" + POOLS[lock]))
		# The sheet over it, which knows neither pool nor name
		for sheet: Node in get_tree().get_nodes_in_group(&"tidal"):
			if sheet is MeshInstance3D and Vector2(sheet.position.x - pool.position.x, sheet.position.z - pool.position.z).length() < 0.5:
				_afloat[lock].append(sheet)
		_rush[lock] = CisternSound.loop("fall", pool, -80.0, 7.0, &"Sfx")
	_stage()
	# The rock can be felt for only when the world has turned once
	await get_tree().physics_frame
	await get_tree().physics_frame
	for pump: Array in PUMPS:
		_pump(pump[0], _ground(pump[2]), pump[3])
	_hoses()

func _ground(from: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, Layers.WORLD))
	return hit.position if hit else from + Vector3.DOWN * 1.5

## A timber post on a plate, a pump barrel before it and a long iron beam across its head.
func _pump(id: String, at: Vector3, yaw: float) -> void:
	var stand := Node3D.new()
	stand.name = "Pump" + id
	stand.position = at
	stand.rotation_degrees.y = yaw
	add_child(stand)
	var m := Mold.new()
	m.grime = 0.35
	m.block("wood_dark", Vector3(0.7, 0.1, 0.62), Vector3(0, 0.02, 0), 0.012)
	m.block("wood_dark", Vector3(0.15, 1.12, 0.15), Vector3(0, 0.58, -0.12), 0.012)
	m.block("steel_dark", Vector3(0.18, 0.07, 0.18), Vector3(0, 1.0, -0.12), 0.004)
	m.drum("rust", 0.105, 0.72, Vector3(0, 0.43, -0.34), 18)
	m.drum("steel_dark", 0.125, 0.05, Vector3(0, 0.8, -0.34), 18)
	m.drum("steel_dark", 0.125, 0.05, Vector3(0, 0.12, -0.34), 18)
	for s: float in [-1.0, 1.0]:
		m.block("steel_dark", Vector3(0.025, 0.2, 0.09), Vector3(s * 0.09, 1.14, -0.12), 0.004)
	m.block("steel_dark", Vector3(0.22, 0.02, 0.025), Vector3(0.17, 0.98, -0.12), 0.003)
	m.solid_box(Vector3(0.4, 1.1, 0.5), Vector3(0, 0.55, -0.24), &"wood")
	m.build(stand, "Stand")
	var beam := Node3D.new()
	beam.name = "Beam"
	beam.position = Vector3(0, 1.18, -0.12)
	stand.add_child(beam)
	var b := Mold.new()
	b.grime = 0.2
	b.block("steel_dark", Vector3(0.04, 0.05, 0.95), Vector3(0, 0, 0.2), 0.006)
	b.tube("steel", [Vector3(0, 0, -0.22), Vector3(0, -0.36, -0.22)], 0.014, 8)
	b.tube("steel_dark", [Vector3(-0.2, 0, 0.66), Vector3(0.2, 0, 0.66)], 0.016, 10)
	for s: float in [-1.0, 1.0]:
		b.tube("paint_orange", [Vector3(s * 0.08, 0, 0.66), Vector3(s * 0.26, 0, 0.66)], 0.024, 10)
	b.build(beam, "Mesh")
	_beams.append(beam)
	var h := Handle.new()
	h.name = id
	h.verb = "to pump water into this shaft"
	h.extra_reach = 0.4
	h.position = Vector3(0, 1.1, 0.4)
	stand.add_child(h)
	_handles.append(h)
	# One of her lamps on a bracket, to be found by
	var light := CisternLantern.new()
	light.name = "Lantern"
	light.reach = 5.0
	light.energy = 1.6
	light.position = Vector3(0.24, 0.6, -0.12)
	stand.add_child(light)

## A canvas hose from each pump over the ground and down into its lock, and one between the two that work the same water.
func _hoses() -> void:
	var m := Mold.new()
	m.grime = 0.5
	var ends: Array[Vector3] = [Vector3(-31.9, 0.3, 4.6), Vector3(-39.2, 0.3, 3.6), Vector3(-47.45, 6.4, -8.9), Vector3(-47.3, 6.4, -19.0)]
	for i in PUMPS.size():
		var stand := (_beams[i].get_parent() as Node3D)
		m.tube("rope", _lie([stand.to_global(Vector3(0.0, 0.2, -0.46)), stand.to_global(Vector3(-0.35, 0.1, -0.75)), ends[i]]), 0.04, 8, true, 3)
	# Along the wall of the tunnel from the one lock to the other
	var ledge := _beams[1].get_parent() as Node3D
	m.tube("rope", [ledge.to_global(Vector3(-0.2, 0.16, -0.36)), ledge.to_global(Vector3(-0.5, 0.1, -0.1))] + _lie([_ground(Vector3(-42.3, 7.9, 2.3)) + Vector3.UP * 0.05, Vector3(-43.0, 7.6, 2.2), Vector3(-44.3, 7.9, 1.0), Vector3(-45.6, 8.6, -0.8), Vector3(-46.5, 9.4, -2.6),
		Vector3(-46.9, 10.0, -4.4), Vector3(-46.95, 10.4, -5.9)]), 0.045, 8, true, 3)
	m.build(self, "Hoses")

## These corners and the ground between them, every quarter of a metre. Past an edge it hangs straight down.
func _lie(corners: Array) -> Array:
	var way := [corners[0]]
	var last: Vector3 = corners[0]
	for i in range(1, corners.size()):
		var to: Vector3 = corners[i]
		var from: Vector3 = corners[i - 1]
		var steps := maxi(1, ceili(Vector2(to.x - from.x, to.z - from.z).length() / 0.25))
		for k in range(1, steps + 1):
			var at := from.lerp(to, float(k) / steps)
			var down := _ground(Vector3(at.x, last.y + 0.9, at.z))
			at.y = down.y + 0.05
			if at.y < last.y - 1.2:
				way.append(Vector3(at.x, last.y - 0.25, at.z))
				way.append(Vector3(at.x, minf(to.y, last.y - 0.5), at.z))
				return way
			way.append(at)
			last = at
	return way

## Vance's landing in the second lock, below the way in: from the water or the bed one gets back by it. Not across.
func _stage() -> void:
	var m := Mold.new()
	m.grime = 0.35
	const WIDE := 2.4
	for k in 7:
		m.block("wood" if k % 3 == 1 else "wood_dark", Vector3(WIDE - 0.04 * (k % 2), 0.05, 0.225), STAGE + Vector3(0, -0.025, -0.72 + 0.24 * k), 0.006)
	for x: float in [-0.95, 0.95]:
		m.block("wood_dark", Vector3(0.12, 0.14, 1.7), STAGE + Vector3(x, -0.12, 0), 0.01)
		m.block("wood_dark", Vector3(0.13, 2.4, 0.13), STAGE + Vector3(x, -1.15, -0.68), 0.01)
	m.block("wood_dark", Vector3(2.1, 0.12, 0.08), STAGE + Vector3(0, -0.6, -0.68), 0.01)
	m.solid_box(Vector3(WIDE, 0.12, 1.72), STAGE + Vector3(0, -0.06, 0), &"wood")
	m.build(self, "Stage")
