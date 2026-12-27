class_name LocksPuzzle extends QuietPuzzle
# Three tide locks, cut in stone, with fronts of old glass. A little boat with a lamp in it is down on the sea at the left and
# belongs in the high pool at the right. A wheel at each pier lets one measure of water down from the higher side; a gate
# moves only when the water stands level on both sides of it, and then the boat goes through.
# Water only ever goes down. So a lock is not filled from below, where the boat is, but from above, and the measure that
# lifted the boat here is the one that lifts it again below. The high pool never runs dry: nothing can be spoiled.

const LOCKS := 3
const ROOM := 2
const BEGIN := [2, 0, 1]
const UNIT := 0.92
const FRONT := -9.35
const DEEP := 2.3
## Left edge of each water, sea to pool, and the last right edge.
const EDGE := [-7.75, -4.75, -1.6, 1.55, 4.7, 7.8]
const LAMP := Color("ffc870")

var boat := 0
var water: Array = BEGIN.duplicate()
var busy := false

var _bodies: Array[Node3D] = []
var _sheets: Array[MeshInstance3D] = []
var _seen: Array[float] = []
var _gates: Array[Node3D] = []
var _jets: Array[GPUParticles3D] = []
var _boat := Node3D.new()
var _boat_x := 0.0
var _pour: AudioStreamPlayer3D
var _shrine: LightFixture
var _lamp_glow: LightFixture

# ---- the water ---------------------------------------------------------

static func surface(k: int, w: Array) -> int:
	return 1 if k == 0 else (LOCKS + 1 if k > LOCKS else k - 1 + int(w[k - 1]))

## Turn the wheel at pier k: one measure from k + 1 down to k. Empty when nothing can run.
static func let_down(k: int, w: Array) -> Array:
	if surface(k + 1, w) <= surface(k, w):
		return []
	var out := w.duplicate()
	if k + 1 <= LOCKS:
		if out[k] == 0:
			return []
		out[k] -= 1
	if k >= 1:
		if out[k - 1] >= ROOM:
			return []
		out[k - 1] += 1
	return out

## Open the gate at pier k with the boat at b: where it is then, or -1 when the gate will not move.
static func through(k: int, b: int, w: Array) -> int:
	if surface(k, w) != surface(k + 1, w):
		return -1
	if (k >= 1 and w[k - 1] == 0) or (k + 1 <= LOCKS and w[k] == 0):
		return -1
	return k + 1 if b == k else (k if b == k + 1 else -1)

static func choices(b: int, w: Array) -> Array:
	var out := []
	for k in LOCKS + 1:
		var lower := let_down(k, w)
		if lower:
			out.append(["Wheel_%d" % k, b, lower])
		var to := through(k, b, w)
		if to >= 0:
			out.append(["Gate_%d" % k, to, w])
	return out

## First step of a shortest way home, or "".
static func way_home(b: int, w: Array) -> String:
	if b == LOCKS + 1:
		return ""
	var todo := [[b, w, ""]]
	var seen := {str([b, w]): true}
	while todo:
		var now: Array = todo.pop_front()
		for c: Array in choices(now[0], now[1]):
			var first: String = now[2] if now[2] else c[0]
			if c[1] == LOCKS + 1:
				return first
			var key := str([c[1], c[2]])
			if not seen.has(key):
				seen[key] = true
				todo.append([c[1], c[2], first])
	return ""

func next_move() -> Array:
	if busy or is_solved:
		return []
	var what := way_home(boat, water)
	return [piece(what), 0] if what else []

func _is_right() -> bool:
	return boat == LOCKS + 1 and not busy

func _until_still() -> void:
	while busy and is_inside_tree():
		await get_tree().process_frame

func _hint_branch() -> String:
	return "_b" if boat > 0 else ""

func _more() -> Dictionary:
	return {boat = boat, water = water.duplicate()}

func _more_back(data: Dictionary) -> void:
	busy = false
	boat = int(data.get("boat", 0))
	water = data.get("water", BEGIN).map(func(v: Variant) -> int: return int(v))
	for k in LOCKS + 2:
		_seen[k] = surface(k, water) * UNIT
	_boat_x = _middle(boat)
	_show()

# ---- doing it ----------------------------------------------------------

func _wheel(k: int) -> void:
	if busy or is_solved:
		return
	var next := let_down(k, water)
	if next.is_empty():
		PuzzleSound.play(&"stuck", piece("Wheel_%d" % k).global_position, -4.0)
		return
	busy = true
	water = next
	changed.emit()
	PuzzleSound.play(&"sluice", piece("Wheel_%d" % k).global_position, -2.0, 1.0, 7.0)
	_jets[k].emitting = true
	var from := _seen.duplicate()
	var time := 0.0
	while time < 1.0 and is_inside_tree() and busy:
		time = minf(time + get_process_delta_time() / 1.8, 1.0)
		for j in LOCKS + 2:
			_seen[j] = lerpf(from[j], surface(j, water) * UNIT, smoothstep(0.0, 1.0, time))
		_pour.volume_db = lerpf(-30.0, -5.0, sin(PI * time))
		_pour.position = _pier(k)
		_show()
		await get_tree().process_frame
	_jets[k].emitting = false
	_pour.volume_db = -60.0
	if busy:
		busy = false
		changed.emit()

func _gate(k: int) -> void:
	if busy or is_solved:
		return
	var to := through(k, boat, water)
	var level := surface(k, water) == surface(k + 1, water)
	if to < 0 and not level:
		PuzzleSound.play(&"stuck", _gates[k].global_position, -2.0, 0.7, 7.0)
		var shake := create_tween()
		shake.tween_property(_gates[k], "position:x", _gates[k].position.x + 0.02, 0.05)
		shake.tween_property(_gates[k], "position:x", _gates[k].position.x, 0.25).set_trans(Tween.TRANS_ELASTIC)
		return
	busy = true
	var shut := _gates[k].position.y
	PuzzleSound.play(&"gate_lift", _gates[k].global_position, -8.0, 1.5, 5.0)
	var up := create_tween()
	up.tween_property(_gates[k], "position:y", shut + 2.0, 0.9).set_trans(Tween.TRANS_SINE)
	await up.finished
	if to >= 0 and busy:
		boat = to
		changed.emit()
		var from := _boat_x
		var time := 0.0
		while time < 1.0 and is_inside_tree() and busy:
			time = minf(time + get_process_delta_time() / 1.9, 1.0)
			_boat_x = lerpf(from, _middle(boat), smoothstep(0.0, 1.0, time))
			_show()
			await get_tree().process_frame
		PuzzleSound.play(&"boat_knock", _boat.global_position, -3.0, 1.0, 6.0)
	if not is_inside_tree():
		return
	var down := create_tween()
	down.tween_property(_gates[k], "position:y", shut, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if busy:
		busy = false
		changed.emit()
		check()

func _celebrate(now: bool) -> void:
	if now:
		_shrine.base_energy = 5.0
		return
	create_tween().tween_property(_shrine, "base_energy", 5.0, 3.0)
	await get_tree().create_timer(0.8, false).timeout
	PuzzleSound.play(&"far_horn", _boat.global_position, -8.0, 1.0, 12.0)

# ---- seeing it ---------------------------------------------------------

static func _middle(k: int) -> float:
	return (EDGE[k] + EDGE[k + 1]) * 0.5

static func _pier(k: int) -> Vector3:
	return Vector3(EDGE[k + 1], 0, FRONT)

func _show() -> void:
	for k in LOCKS + 2:
		var low := _bed(k)
		var y := maxf(_seen[k], low + 0.02)
		_bodies[k].position.y = low
		_bodies[k].scale.y = y - low
		_sheets[k].position.y = y
	var k := 0
	while k < LOCKS + 1 and _boat_x > EDGE[k + 1]:
		k += 1
	_boat.position.x = _boat_x
	_boat.position.y = _seen[k]

static func _bed(k: int) -> float:
	return 0.0 if k <= 1 else (minf(k - 1, LOCKS) * UNIT)

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if _boat.get_child_count():
		var hull := _boat.get_child(0) as Node3D
		hull.position.y = 0.015 * sin(t * 1.3)
		hull.rotation = Vector3(0.03 * sin(t * 0.9), 0.05 * sin(t * 0.37), 0.025 * sin(t * 1.1 + 1.0))
	for i in _sheets.size():
		(_sheets[i].material_override as StandardMaterial3D).uv1_offset += Vector3(0.012, 0.0, 0.017) * delta * (1.0 + 0.2 * i)

# ---- building ----------------------------------------------------------

func _build() -> void:
	for k in LOCKS + 2:
		_seen.append(surface(k, water) * UNIT)
	_boat_x = _middle(0)
	var m := Mold.new()
	m.grime = 0.0
	var w := size.x
	var h := size.y
	Shell.rock_face(m, "~old_stone", Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, -12.0)), Vector2(w + 0.75, h + 0.7), 0.32, 3, 0.24)
	for s: float in [-1.0, 1.0]:
		Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * 8.0, h * 0.5, -6.0)), Vector2(12.75, h + 0.7), 0.32, 5 + int(s), 0.24)
		Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, PI), Vector3(s * 4.7, h * 0.5, 0.0)), Vector2(7.4, h + 0.7), 0.3, 9 + int(s), 0.24)
	Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.UP, PI), Vector3(0, 5.8, 0.0)), Vector2(2.2, 6.4), 0.28, 12, 0.24)
	Shell.rock_face(m, "~old_stone", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h, -6.0)), Vector2(w + 0.75, 12.75), 0.32, 14, 0.3)
	m.close("~old_stone", -2.0)
	Shell.floor_of(m, size, {floor = "~old_stone"})
	Shell.door_frame(m, "~old_stone")
	_flight(m)
	m.build(self, "Shell")
	_waters()
	_works()
	_vessel()
	_dress()
	_show()

func _flight(m: Mold) -> void:
	m.grime = 0.0
	var z := FRONT - DEEP * 0.5
	for k in LOCKS + 2:
		var a: float = EDGE[k]
		var b: float = EDGE[k + 1]
		var low := _bed(k)
		var top := (surface(k, [2, 2, 2]) if k > 0 else 1) * UNIT + 0.42
		var mid := (a + b) * 0.5
		if low > 0.0:
			# The masonry under a higher lock, with a blind arch in it.
			m.block("~old_stone", Vector3(b - a, low, DEEP), Vector3(mid, low * 0.5, z), 0.02, true, &"stone")
			var arch := []
			for i in 17:
				var t := PI * i / 16.0
				arch.append(Vector3(mid - cos(t) * 1.0, maxf(low - 1.05, 0.05) + sin(t) * 0.62, FRONT + 0.02))
			m.tube("~old_stone", arch, 0.07, 6)
		# Glass front in a stone frame, with a brass bar at every measure.
		if k > 0:
			m.block("~old_stone", Vector3(b - a, 0.24, 0.3), Vector3(mid, top + 0.05, FRONT - 0.02), 0.04)
		else:
			# Low, so the boat on the sea can be seen from anywhere.
			m.tube("brass", [Vector3(a, UNIT + 0.1, FRONT), Vector3(b, UNIT + 0.1, FRONT)], 0.02, 8)
		m.block("~old_stone", Vector3(b - a, 0.16, 0.26), Vector3(mid, low + 0.03, FRONT - 0.02), 0.03)
		m.solid_box(Vector3(b - a, top + 0.2, 0.2), Vector3(mid, (top + 0.2) * 0.5, FRONT), &"stone")
		for i in range(0, 5):
			var y := i * UNIT
			if y > low + 0.1 and y < top:
				m.block("brass", Vector3(b - a - 0.3, 0.02, 0.02), Vector3(mid, y, FRONT + 0.03), 0.004)
	for k in LOCKS + 1:
		var x: float = EDGE[k + 1]
		var high := (k + 2) * UNIT + 1.0 if k < LOCKS else (LOCKS + 1) * UNIT + 1.1
		for dz: float in [0.06, -DEEP - 0.1]:
			m.block("~old_stone", Vector3(0.44, high, 0.42), Vector3(x, high * 0.5, FRONT + dz), 0.05, true, &"stone")
			m.lathe("~old_stone", [Vector2(0.3, 0), Vector2(0.3, 0.1), Vector2(0.18, 0.2), Vector2(0, 0.24)], Vector3(x, high, FRONT + dz), 10)
		m.block("~old_stone", Vector3(0.3, 0.26, DEEP), Vector3(x, high - 0.13, z), 0.04)

func _waters() -> void:
	var z := FRONT - DEEP * 0.5
	for k in LOCKS + 2:
		var wide: float = EDGE[k + 1] - EDGE[k] - 0.12
		var deep_ := ShaderMaterial.new()
		deep_.shader = load("res://puzzles/core/tank.gdshader")
		deep_.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
		deep_.set_shader_parameter(&"caustics", load("res://world/textures/noise/caustics.webp"))
		var body := Node3D.new()
		body.position = Vector3((EDGE[k] + EDGE[k + 1]) * 0.5, 0, z)
		add_child(body)
		var box := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(wide, 1.0, DEEP - 0.12)
		cube.material = deep_
		box.mesh = cube
		box.position.y = 0.5
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(box)
		_bodies.append(body)
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(wide, DEEP - 0.1)
		sheet.mesh = plane
		var top := StandardMaterial3D.new()
		top.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		top.albedo_color = Color(0.30, 0.72, 0.70, 0.55)
		top.roughness = 0.04
		top.metallic_specular = 0.9
		top.emission_enabled = true
		top.emission = Color("4fc0b4")
		top.emission_energy_multiplier = 0.25
		var ripple := FastNoiseLite.new()
		ripple.frequency = 0.03
		ripple.seed = k
		var tex := NoiseTexture2D.new()
		tex.noise = ripple
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 5.0
		tex.width = 128
		tex.height = 128
		top.normal_enabled = true
		top.normal_texture = tex
		top.normal_scale = 0.4
		top.uv1_triplanar = true
		top.uv1_world_triplanar = true
		top.uv1_scale = Vector3.ONE * 0.7
		sheet.material_override = top
		sheet.position = body.position
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sheet)
		_sheets.append(sheet)
	var g := Mold.new()
	for k in LOCKS + 2:
		var top := (surface(k, [2, 2, 2]) if k > 0 else 1) * UNIT + 0.34
		var low := _bed(k)
		g.card("", Vector2(EDGE[k + 1] - EDGE[k] - 0.4, top - low), Vector3((EDGE[k] + EDGE[k + 1]) * 0.5, (top + low) * 0.5, FRONT + 0.01))
	for n: MeshInstance3D in g.build(self, "Glass", {"": PuzzleLook.glass(Color(0.75, 0.95, 0.92, 0.09))}).find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## At each pier a wheel for the water, and above it a pull for the gate.
func _works() -> void:
	for k in LOCKS + 1:
		var p := _pier(k)
		var wheel := KeyPiece.new()
		wheel.verb = "Let water down"
		wheel.tick_sound = &""
		wheel.give = Vector3.ZERO
		wheel.tilt = Vector3(0, 0, 0.5)
		wheel.extra_reach = 0.4
		wheel.box = AABB(Vector3(-0.24, -0.24, -0.05), Vector3(0.48, 0.48, 0.2))
		add_piece(wheel, "Wheel_%d" % k, p + Vector3(0, 0.95, 0.36))
		var m := Mold.new()
		var face := Mold.turned(Vector3(0, 0, 0.06), 0, 90)
		m.hoop("brass", 0.2, 0.018, face, 32, 8)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			m.tube("brass", [Vector3(0, 0, 0.05), Vector3(cos(a) * 0.2, sin(a) * 0.2, 0.06)], 0.011, 6)
		m.drum("brass", 0.045, 0.05, Mold.turned(Vector3(0, 0, 0.03), 0, 90), 14)
		# Its shaft, out of the pier.
		m.tube("steel_dark", [Vector3(0, 0, -0.12), Vector3(0, 0, 0.05)], 0.02, 10)
		# A drop of water, falling.
		m.plate("ceramic", PackedVector2Array([Vector2(0, 0.055), Vector2(0.03, 0.0), Vector2(0.022, -0.03), Vector2(0, -0.042), Vector2(-0.022, -0.03), Vector2(-0.03, 0.0)]), 0.006, Vector3(0, 0, 0.08), 0.001)
		m.build(wheel.body, "Wheel")
		wheel.pressed.connect(func(_w: KeyPiece) -> void: _wheel(k))
		var pull := KeyPiece.new()
		pull.verb = "Open the gate"
		pull.tick_sound = &""
		pull.give = Vector3(0, -0.12, 0)
		pull.extra_reach = 0.4
		pull.box = AABB(Vector3(-0.13, -0.16, -0.05), Vector3(0.26, 0.42, 0.2))
		add_piece(pull, "Gate_%d" % k, p + Vector3(0, 1.62, 0.36))
		var q := Mold.new()
		q.tube("steel_dark", [Vector3(0, 0.5, 0.04), Vector3(0, 0.06, 0.04)], 0.008, 6)
		q.hoop("brass", 0.075, 0.014, Mold.turned(Vector3(0, -0.03, 0.05), 0, 90), 24, 8)
		q.build(pull.body, "Ring")
		# The eye it runs through, on the pier.
		var eye := Mold.new()
		eye.tube("steel_dark", [p + Vector3(0, 1.98, 0.24), p + Vector3(0, 1.98, 0.40)], 0.014, 8)
		eye.block("steel_dark", Vector3(0.05, 0.05, 0.05), p + Vector3(0, 1.98, 0.40), 0.006)
		eye.build(self, "Eyes")
		pull.pressed.connect(func(_w: KeyPiece) -> void: _gate(k))
		# The gate itself: bronze bars across the way, from bed to beam.
		var gate := Node3D.new()
		gate.position = Vector3(p.x, _bed(k + 1) - 0.1, FRONT - DEEP * 0.5)
		add_child(gate)
		_gates.append(gate)
		var g := Mold.new()
		g.grime = 0.4
		g.block("copper", Vector3(0.09, 1.95, DEEP - 0.3), Vector3(0, 1.0, 0), 0.02)
		for i in 5:
			g.block("brass", Vector3(0.13, 1.954, 0.05), Vector3(0, 1.0, -0.8 + i * 0.4), 0.01)
		g.build(gate, "Gate")
		var jet := WorldEffect._emitter(70, 0.7, Vector3(0.03, 0.03, 0.3), Vector2(0.12, 0.12), WorldEffect._dot(Color(0.8, 0.96, 0.95, 0.5), false))
		var pm: ParticleProcessMaterial = jet.process_material
		pm.direction = Vector3(-1, 0.1, 0)
		pm.spread = 9.0
		pm.initial_velocity_min = 0.9
		pm.initial_velocity_max = 1.6
		pm.gravity = Vector3(0, -5.0, 0)
		jet.position = Vector3(p.x - 0.25, _bed(k + 1) + 0.35, FRONT - DEEP * 0.4)
		jet.emitting = false
		add_child(jet)
		_jets.append(jet)
	var hold := Node3D.new()
	add_child(hold)
	_pour = PuzzleSound.loop(&"water_loop", hold, -60.0, 5.0)

func _vessel() -> void:
	_boat.name = "Boat"
	_boat.position = Vector3(_boat_x, 0, FRONT - DEEP * 0.42)
	add_child(_boat)
	var hull := Node3D.new()
	_boat.add_child(hull)
	var m := Mold.new()
	m.grime = 0.05
	# Clinker planks: ribs of a small hull, blunt at both ends.
	for s: float in [-1.0, 1.0]:
		for r in 4:
			var y := -0.06 + r * 0.055
			var wide := 0.12 + r * 0.045
			var line := []
			for i in 13:
				var t := i / 12.0 * 2.0 - 1.0
				line.append(Vector3(t * (0.42 + r * 0.02), y + 0.07 * t * t, s * wide * (1.0 - pow(absf(t), 2.6))))
			m.tube("wood", line, 0.031, 6)
	m.block("wood", Vector3(0.66, 0.02, 0.16), Vector3(0, -0.07, 0), 0.006)
	m.block("wood_dark", Vector3(0.05, 0.02, 0.4), Vector3(0.12, 0.09, 0), 0.004)
	m.tube("wood_dark", [Vector3(-0.05, -0.05, 0), Vector3(-0.05, 0.52, 0), Vector3(0.06, 0.56, 0)], 0.012, 8)
	m.lathe("brass", [Vector2(0.03, 0.12), Vector2(0.052, 0.1), Vector2(0.05, 0.09), Vector2(0.045, -0.0), Vector2(0.055, -0.01), Vector2(0, -0.012)], Vector3(0.06, 0.4, 0), 14)
	m.build(hull, "Hull")
	var g := Mold.new()
	g.ball("", 0.042, Vector3(0.06, 0.445, 0), 14, 1.15)
	for n: MeshInstance3D in g.build(hull, "Flame", {"": PuzzleLook.glow(LAMP, 5.0)}).find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_glow = Shell.light(hull, Vector3(0.06, 0.5, 0.1), LAMP, 3.4, 5.5, true)

func _dress() -> void:
	# The high pool ends in a niche where a lamp should be.
	_shrine = Shell.light(self, Vector3(6.3, (LOCKS + 1) * UNIT + 1.3, FRONT - 0.6), Color("ffd48a"), 0.01, 8.0)
	_shrine.base_energy = 0.0
	var m := Mold.new()
	m.grime = 0.0
	for x: float in [-6.4, -2.4, 2.4, 6.4]:
		if absf(x) > 3.0:
			m.lathe("~old_stone", [Vector2(0.55, 0), Vector2(0.5, 0.3), Vector2(0.36, 0.55), Vector2(0.32, 5.6), Vector2(0.46, 7.4), Vector2(0.95, 9.0)], Vector3(x, 0, -4.4), 11, 25.0)
			m.solid_drum(0.45, 9.0, Vector3(x, 0, -4.4), &"stone")
	# A kerb to sit on and look, open in the middle.
	for s: float in [-1.0, 1.0]:
		m.block("~old_stone", Vector3(3.6, 0.48, 0.4), Vector3(s * 3.2, 0.24, -7.0), 0.05, true, &"stone")
	m.card("@locks_note", Vector2(0.44, 0.317), Mold.turned(Vector3(2.9, 0.486, -7.0), 8, -84))
	m.build(self, "Dressing")
	Shell.prop(self, "shell_cluster_large", Vector3(-7.0, 0, -8.3), 30.0)
	Shell.prop(self, "shell_cluster", Vector3(7.0, 0, -7.6), 190.0)
	Shell.prop(self, "pebbles", Vector3(3.6, 0, -2.0), 0.0)
	Shell.prop(self, "vance_boat", Vector3(-5.2, 0.0, -2.0), 65.0)
	Shell.prop(self, "sketchbook", Vector3(-1.9, 0.485, -7.0), 20.0)
	Shell.prop(self, "mug", Vector3(-2.35, 0.485, -6.97), 80.0)
	var lamp := PuzzleLamp.new()
	lamp.name = "YellowLamp"
	lamp.position = Vector3(1.8, 0.485, -7.0)
	lamp.reach = 8.0
	add_child(lamp)
	for k in LOCKS + 2:
		Shell.light(self, Vector3(_middle(k), _bed(k) + 0.35, FRONT - DEEP + 0.35), Color("3fd0c4"), 2.2, 5.5)
	Shell.light(self, Vector3(0, 6.2, -4.2), Color("a8c4bc"), 5.0, 14.0)
	Shell.light(self, Vector3(-4.6, 2.8, -2.8), Color("ffcb8c"), 3.0, 7.0)
	Shell.light(self, Vector3(4.6, 2.8, -2.8), Color("ffcb8c"), 2.2, 7.0)

func stand_for(p: PuzzlePiece) -> Vector3:
	return Vector3(p.position.x, 0, -8.15)

## Every state there is.
func fuzz(rng: RandomNumberGenerator, moves: int) -> Array[String]:
	var bad: Array[String] = []
	var todo := [[0, BEGIN]]
	var seen := {str(todo[0]): true}
	while todo:
		var s: Array = todo.pop_back()
		if s[0] != LOCKS + 1 and way_home(s[0], s[1]) == "":
			bad.append("no way home from %s" % [s])
		for c: Array in choices(s[0], s[1]):
			var n := [c[1], c[2]]
			if not seen.has(str(n)):
				seen[str(n)] = true
				todo.append(n)
	print("     locks: all %d states lead home" % seen.size())
	for i in mini(moves, 160):
		(pieces[rng.randi() % pieces.size()] as KeyPiece).press()
		await get_tree().create_timer(rng.randf_range(0.05, 3.0)).timeout
		if is_solved:
			break
	for i in 60:
		await _until_still()
		if is_solved:
			break
		var move := next_move()
		if move:
			await make_move(move)
	if not is_solved:
		bad.append("lost after random moves: %s" % [save_state()])
	return bad

func views() -> Array:
	return [
		["flight", Vector3(0, 0, -3.4), 0.0, 6.0, ""],
		["sea", Vector3(-5.2, 0, -7.2), 10.0, -4.0, ""],
		["pier", Vector3(-0.6, 0, -7.6), 30.0, -4.0, "half", 2.0],
		["back", Vector3(4.5, 0, -8.0), 145.0, 0.0, ""],
		["done", Vector3(2.0, 0, -5.2), -35.0, 16.0, "solve", 4.0],
	]
