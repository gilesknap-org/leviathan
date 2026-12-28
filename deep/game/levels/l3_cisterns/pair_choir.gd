class_name PairChoir extends CoopPiece
# The Choir for two (group coop_only): the Listener. Vance's listening post in the nave is a board with the galleries on it in
# brass, as they run up there, and a pipe to each of five places. Knock on a pipe and it rings at its far end: what hunts by ear
# goes to look, and the threads that hang across a gallery draw up for as long as the pipe beside them rings.
#   So   the one at the board sees where it is, and sends it away; the other goes, and stands at the threads when they part.
#        Knock for the partner too early, and it comes to them.
#   Up   in the loft hangs a second board. Whoever has gone through does the same for the other.
#   Wind while it blows the board tells nothing, and nothing up there hears a knock. The threads feel one all the same.
# What the listener hears can be seen: the bristles in a pipe's mouth stand on end for the thing that walks there, and its throat
# glows for the partner.
# Whoever is left alone has the way of one player, and so do both once they have stood in the loft together: `one`, `been`.

## Its name, where the far end hangs, on which ground (0 the galleries', 1 the loft's), and which threads it opens.
const PIPES := [
	["Low", Vector3(45.2, 5.0, -11.6), 0, -1],
	["LowThreads", Vector3(42.3, 7.3, -20.0), 0, 0],
	["High", Vector3(27.7, 5.9, -10.2), 0, -1],
	["HighThreads", Vector3(28.4, 8.4, -17.6), 0, 1],
	["Loft", Vector3(40.6, 11.0, -28.2), 1, -1],
]
## Middle of the lower edge, which way it faces, how wide and how high.
const CURTAINS := [
	[Vector3(41.2, 7.1, -21.8), 33.5, 7.0, 6.9],
	[Vector3(28.9, 8.0, -19.4), -20.4, 6.8, 6.6],
]
## Middle of the board, 1.4 m over the floor. Both are read looking north, as the galleries run.
const POSTS: Array[Vector3] = [Vector3(43.0, 4.85, 1.9), Vector3(31.2, 12.45, -37.1)]
const GALLERIES: Array = [
	[Vector3(39.4, 3.4, -3.2), Vector3(40, 3.4, -4), Vector3(45.5, 5.0, -12), Vector3(42, 7.6, -21), Vector3(36, 10.2, -27)],
	[Vector3(32.6, 3.4, -2.2), Vector3(32, 3.5, -3), Vector3(27.6, 5.8, -10), Vector3(28.4, 8.4, -18), Vector3(31, 10.8, -25)],
	[Vector3(43, 6.7, -17.5), Vector3(36, 7.4, -15), Vector3(28.3, 7.8, -16)],
]
const WALKS := {
	Nave = [Vector3(40.5, 3.4, -2.8), Vector3(45.3, 5.0, -11.8), Vector3(42.9, 6.8, -17.6), Vector3(36, 7.4, -15), Vector3(28.4, 8.0, -16), Vector3(27.7, 5.9, -10), Vector3(32.6, 3.4, -2.4)],
	LoftFight = [Vector3(40.4, 11, -29.2), Vector3(39.4, 11, -26.8), Vector3(37.4, 11, -29.6)],
}
## Below: the nave and both galleries, up to the threads. Beyond: the loft, the way out of it and the terrace.
const BELOW := AABB(Vector3(24, 1, -23), Vector3(42, 11, 39))
const BEYOND: Array[AABB] = [AABB(Vector3(24, 10.2, -47), Vector3(22, 12, 23.4)), AABB(Vector3(-21, 16.3, -52), Vector3(42, 9, 35))]
## Seconds between two knocks, and so long the threads stay up after the last.
const BEAT := 0.9
const LINGER := 0.8
const EAR := 8.5
const DEAF := 0.35

var one := false
var been := false
## Pipes that ring, threads that are up: bit by bit. What is at each far end: two bits for the thing, two for a player.
var ringing := 0
var open := 0
var near := 0
var windy := false

var _alone := 0.0
var _puzzled := 0.0
var _beat := PackedFloat32Array([0, 0, 0, 0, 0])
var _rung := PackedFloat32Array([9, 9, 9, 9, 9])
var _step := 0.0
var _curtains: Array[PairThreads.KnitCurtain] = []
var _handles: Array[Handle] = []
## Each far end, and the same pipe on both boards.
var _mouths: Array = [[], [], [], [], []]
var _winds: Array[CisternWind] = []
var _walks := {}
var _was_up := false

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [one, ringing, open, near, windy, been]

func take(value: Variant, _now: bool) -> void:
	one = value[0]
	ringing = value[1]
	open = value[2]
	near = value[3]
	windy = value[4]
	been = value[5]

func save_state() -> Variant:
	return been

func load_state(value: Variant) -> void:
	been = value is bool and value

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	var up := Coop.players().all(func(p: Player) -> bool: return Pair.is_up(p) and BEYOND.any(func(b: AABB) -> bool: return b.has_point(p.global_position)))
	been = been or Coop.together() and up
	one = been or not Coop.together() and (one or _alone >= CoopTale.ALONE)
	windy = _winds.any(func(w: CisternWind) -> bool: return w.strength > DEAF)
	_walk()
	ringing = 0
	for i in PIPES.size():
		_rung[i] += delta
		_beat[i] -= delta
		if not one and (hands(PIPES[i][0] + "0") > 0 or hands(PIPES[i][0] + "1") > 0) and _beat[i] <= 0.0:
			_beat[i] = BEAT
			_rung[i] = 0.0
			_knock_on(i)
		ringing |= int(_rung[i] < 0.6) << i
	# Nobody who lies up there is out of the other's reach
	var down := Coop.players().any(func(p: Player) -> bool: return not Pair.is_up(p) and (BELOW.has_point(p.global_position) or BEYOND[0].has_point(p.global_position)))
	for i in PIPES.size():
		var c: int = PIPES[i][3]
		if c >= 0:
			if one or down or _rung[i] < BEAT + LINGER:
				open |= 1 << c
			else:
				open &= ~(1 << c)
	_listen(delta)
	var below := Coop.together() and Coop.players().all(func(p: Player) -> bool: return BELOW.has_point(p.global_position))
	_puzzled = _puzzled + delta if below else 0.0
	Pair.hear(&"d3_choir_two", not one and _puzzled > 75.0)

## A knock rings out at the far end, not at the board. Threads or none, that is told by the sound of it.
func _knock_on(i: int) -> void:
	var at: Vector3 = PIPES[i][1]
	if PIPES[i][3] >= 0:
		Sfx.play(&"striker_bell", at + Vector3.UP * 1.6, -3.0, 0.62)
	else:
		Sfx.play(&"distant_knock", at + Vector3.UP * 1.6, 2.0)
	for post in 2:
		if hands(PIPES[i][0] + str(post)) > 0:
			Sfx.play(&"spanner_hit_metal", _on_board(post, at), -16.0, 0.7)
	if windy:
		return
	for e in _things(PIPES[i][2]):
		if e.dormant or e.is_hunting() and e.senses.visible:
			continue
		if e.is_hunting():
			if e.state != Enemy.State.SPECIAL and e.senses.stale > 0.5:
				e.senses.place(at)
			continue
		# It goes to look. However long somebody knocks, nobody is found out by it
		e.senses.awareness = minf(e.senses.awareness, 0.5)
		e.heard(at, null, 0.0)

func _things(ground: int) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var zone := get_parent().get_node_or_null(^"Nave" if ground == 0 else ^"LoftFight")
	if zone:
		for child in zone.get_children():
			if child is Stalker and child.alive:
				out.append(child)
	return out

## Two find it walking the galleries, and the other keeps to the far side of the loft. One player's round for whoever has that way.
func _walk() -> void:
	for ground in 2:
		for e in _things(ground):
			if not _walks.has(e):
				_walks[e] = e.patrol
			var want: Node3D = _walks[e] if one else get_node(NodePath("Nave" if ground == 0 else "LoftFight"))
			if e.patrol != want:
				e.patrol = want
				e._patrol_index = 0

func _listen(delta: float) -> void:
	var was := near
	near = 0
	if windy or one:
		return
	var things := _things(0) + _things(1)
	for i in PIPES.size():
		var at: Vector3 = PIPES[i][1]
		var thing := 0
		for e in things:
			thing = maxi(thing, _nearness(e.global_position, at))
		var player := 0
		for p in Coop.players():
			player = maxi(player, _nearness(p.global_position, at))
		near |= (thing | player << 2) << i * 4
	_step -= delta
	if _step > 0.0:
		return
	_step = randf_range(0.5, 0.9)
	for i in PIPES.size():
		for post in 2:
			var at := _on_board(post, PIPES[i][1])
			if not Coop.players().any(func(p: Player) -> bool: return p.global_position.distance_to(at) < 5.0):
				continue
			var thing := near >> i * 4 & 3
			if thing:
				Sfx.play(&"stalker_click" if randf() < 0.35 else &"stalker_footstep", at, -20.0 + 4.0 * thing)
			if near >> i * 4 + 2 & 3 and was >> i * 4 + 2 & 3:
				Sfx.play(&"step_rock", at, -24.0)

static func _nearness(from: Vector3, at: Vector3) -> int:
	var far := Vector2(from.x - at.x, from.z - at.z).length() + absf(from.y - at.y) * 1.5
	return clampi(ceili(3.0 * (1.0 - far / EAR)), 0, 3)

# ---- what is seen ------------------------------------------------------

func follow(delta: float) -> void:
	var blow := 0.0
	for wind in _winds:
		blow = maxf(blow, wind.strength)
	for i in PIPES.size():
		var here := near >> i * 4 & 15
		for mouth: PipeMouth in _mouths[i]:
			mouth.follow(here & 3 if mouth.tells else 0, here >> 2 if mouth.tells else 0, ringing >> i & 1, blow, delta)
	for i in _curtains.size():
		_curtains[i].follow(open >> i & 1, delta)
	for h in _handles:
		h.enabled = not one
	if one and not _was_up and Coop.together() and not Coop.guest:
		Sfx.play(&"striker_bell", POSTS[1], 0.0, 0.62)
		Sfx.play(&"striker_bell", POSTS[1], -2.0, 0.93)
	_was_up = one

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	for title: String in WALKS:
		var walk := Node3D.new()
		walk.name = title
		add_child(walk)
		for at: Vector3 in WALKS[title]:
			var m := Marker3D.new()
			m.position = at
			walk.add_child(m)
	for title: String in ["WindNave", "WindLow", "WindHigh"]:
		var wind := get_parent().get_node_or_null(NodePath(title)) as CisternWind
		if wind:
			_winds.append(wind)
	for i in CURTAINS.size():
		var c := PairThreads.KnitCurtain.new()
		c.name = "Curtain%d" % i
		c.position = CURTAINS[i][0]
		c.rotation_degrees.y = CURTAINS[i][1]
		c.size = Vector2(CURTAINS[i][2], CURTAINS[i][3])
		# A gallery's floor is near: nobody shall think of crawling under them
		c.least = 0.93
		add_child(c)
		_curtains.append(c)
	for post in POSTS.size():
		_board(post)
	# The rock can be felt for only when the world has turned once
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in PIPES.size():
		_far_end(i)

## A place on the plan of the galleries: east is right, further in and up is up.
static func _plan(at: Vector3) -> Vector3:
	return Vector3((at.x - 36.4) / 18.0 * 1.5, (-at.z - 16.0) / 25.0 * 1.35, 0.0)

static func _on_board(post: int, at: Vector3) -> Vector3:
	return POSTS[post] + _plan(at) + Vector3(0, 0, 0.14)

func _board(post: int) -> void:
	var m := Mold.new()
	m.grime = 0.3
	var mid := POSTS[post]
	for k in 5:
		m.block("wood" if k % 2 else "wood_dark", Vector3(1.86, 0.33, 0.035), mid + Vector3(0, -0.68 + 0.34 * k, 0), 0.006)
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.09, 2.95, 0.09), mid + Vector3(s * 0.86, -0.55, -0.06), 0.01)
	for way: Array in GALLERIES:
		var line := []
		for at: Vector3 in way:
			line.append(mid + _plan(at) + Vector3(0, 0, 0.045))
		m.tube("brass", line, 0.021, 8, true, 4)
	m.solid_box(Vector3(1.9, 3.0, 0.16), mid + Vector3(0, -0.5, -0.03), &"wood")
	m.build(self, "Board%d" % post)
	for i in PIPES.size():
		var mouth := PipeMouth.new()
		mouth.name = "%sEar%d" % [PIPES[i][0], post]
		mouth.position = mid + _plan(PIPES[i][1]) + Vector3(0, 0, 0.05)
		mouth.wide = 0.085
		mouth.tells = true
		add_child(mouth)
		_mouths[i].append(mouth)
		var h := Handle.new()
		h.name = PIPES[i][0] + str(post)
		h.verb = "to knock on this pipe"
		h.extra_reach = 0.4
		h.position = _on_board(post, PIPES[i][1])
		add_child(h)
		_handles.append(h)
	var light := CisternLantern.new()
	light.name = "Lantern%d" % post
	light.reach = 5.0
	light.energy = 1.5
	light.position = mid + Vector3(1.16, -1.3, 0.25)
	add_child(light)

## Out in the galleries it is a brass pipe up the wall, with a horn on it that looks into the way.
func _far_end(i: int) -> void:
	var at: Vector3 = PIPES[i][1] + Vector3.UP * 1.6
	var space := get_world_3d().direct_space_state
	var wall := {}
	var gap := INF
	for k in 16:
		var a := TAU * k / 16.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3(cos(a), 0, sin(a)) * 5.0, Layers.WORLD))
		# Not on the threads
		if hit and hit.collider.get_parent() is not PairThreads.KnitCurtain and at.distance_to(hit.position) < gap:
			gap = at.distance_to(hit.position)
			wall = hit
	if not wall:
		return
	var out := (at - (wall.position as Vector3)).normalized()
	var root: Vector3 = wall.position
	var mouth := PipeMouth.new()
	mouth.name = PIPES[i][0] + "End"
	mouth.wide = 0.17
	mouth.position = root + out * 0.3
	add_child(mouth)
	mouth.global_basis = Basis.looking_at(-out)
	_mouths[i].append(mouth)
	var m := Mold.new()
	m.grime = 0.35
	m.tube("brass", [root - out * 0.5 + Vector3.UP * 0.9, root + out * 0.1 + Vector3.UP * 0.6, root + out * 0.12 + Vector3.UP * 0.1, root + out * 0.32], 0.045, 10, true, 4)
	m.build(self, PIPES[i][0] + "Pipe")

# ---- its parts ---------------------------------------------------------

## A brass horn with a ring of bristles in its mouth. It looks along its +Z.
class PipeMouth extends Node3D:
	const COLD := Color(0.72, 0.92, 1.0)
	const WARM := Color(1.0, 0.55, 0.16)
	const N := 14
	## Farther off nobody can tell whether the bristles stir, and all that moves has the lamps draw their shadows again.
	const SEEN := 9.0
	var wide := 0.1
	var tells := false
	var _hairs: Array[MeshInstance3D] = []
	var _hair := StandardMaterial3D.new()
	var _throat := StandardMaterial3D.new()
	var _bristle := 0.0
	var _warm := 0.0
	var _shake := 0.0
	var _laid := false

	func _ready() -> void:
		var m := Mold.new()
		m.grime = 0.2
		m.lathe("brass", [Vector2(0.3, -0.7), Vector2(0.32, -0.1), Vector2(0.45, 0.25), Vector2(0.72, 0.52), Vector2(1.0, 0.66), Vector2(1.03, 0.68), Vector2(0.98, 0.68), Vector2(0.68, 0.5), Vector2(0.4, 0.2)].map(func(p: Vector2) -> Vector2: return p * wide),
			Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 24)
		m.build(self, "Horn")
		_throat.albedo_color = Color(0.05, 0.03, 0.02)
		_throat.emission_enabled = true
		_throat.emission = WARM
		_throat.emission_energy_multiplier = 0.0
		Build.part(self, Build.tube(wide * 0.6, wide * 0.6, 0.004, 20), _throat, Vector3(0, 0, wide * 0.4), Vector3(90, 0, 0))
		_hair.albedo_color = Color(0.2, 0.3, 0.32)
		_hair.emission_enabled = true
		_hair.emission = COLD
		var strand := Build.tube(wide * 0.012, wide * 0.05, wide * 1.5, 5)
		for i in N:
			var hair := Build.part(self, strand, _hair)
			hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hairs.append(hair)

	func follow(thing: int, player: int, rings: bool, blow: float, delta: float) -> void:
		_bristle = move_toward(_bristle, thing / 3.0, delta * 2.5)
		_warm = move_toward(_warm, player / 3.0, delta * 2.0)
		_shake = move_toward(_shake, float(rings), delta * (12.0 if rings else 1.6))
		_hair.emission_energy_multiplier = 0.12 + 3.2 * _bristle + 1.5 * _shake
		_throat.emission_energy_multiplier = 0.05 + 5.0 * _warm
		var eyes := get_viewport().get_camera_3d()
		if _laid and eyes and eyes.global_position.distance_squared_to(global_position) > SEEN * SEEN:
			return
		_laid = true
		var t := Time.get_ticks_msec() * 0.001
		var idle := 0.10 + 0.03 * sin(t * 0.9 + position.x * 5.0)
		for i in N:
			var a := TAU * i / N
			var ring := Vector3(cos(a), sin(a), 0)
			# At rest they lie folded in the mouth. For the thing they stand out like a burr, and tremble; in the wind all lie over one way
			var out := lerpf(idle, 1.15, _bristle) + sin(t * 47.0 + i * 2.4) * 0.16 * _bristle + sin(t * 70.0 + i) * 0.3 * _shake
			var way := (Vector3.BACK * cos(out) + ring * sin(out)).normalized()
			way = way.slerp((Vector3(0.9, 0.18 * sin(t * 9.0 + i), 0.5)).normalized(), 0.75 * clampf(blow, 0.0, 1.0)) if blow > 0.02 else way
			var root := ring * wide * 0.42 + Vector3.BACK * wide * 0.42
			var long := lerpf(0.55, 1.25, maxf(_bristle, 0.4 * blow))
			_hairs[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, way)).scaled_local(Vector3(1, long, 1)), root + way * wide * 0.75 * long)
