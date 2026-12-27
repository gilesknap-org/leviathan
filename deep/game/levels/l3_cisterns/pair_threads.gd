class_name PairThreads extends CoopPiece
# The Threads for two (group coop_only): the threads of the bell knit in the dark and carry a person, and in light they draw up.
# On the shore stands Vance's big lamp. Whoever holds it points it with their eyes; whoever climbs goes over knitted steps, and
# three curtains hang across the way. A curtain opens only while light is on it, and so does every step the light falls on.
# So one shines past the other: at the curtain, never at the climber.
#   Lamp     on the shore. Let go, it turns back to rest, and there it shines on the mirror
#   Mirror   at the lip of the terrace: who has come up sends that light down again for the one who comes after
#   Sample   a step that hangs in the lamp's light while it rests: turn the lamp away and it knits, before anybody hangs on one
# The spitters in the wall shut themselves in while the light is on their hole. It cannot be there and on a curtain as well.
# Whoever is left alone gets the hooks of one player's game, and nothing across the way: `one`. So do both, once they have stood on
# the terrace together: the way down and up again, and what lies on the columns, is then nobody's business but one's own.

const LAMP := Vector3(14, 3.1, 14)
const MIRROR := Vector3(8.3, 19.1, -18.9)
## Where the mirror looks while nobody has it: up the throat of the bell, for all to see.
const IDLE := Vector3(1.0, 44.0, -2.0)
const HALF := 2.2
const STEPS: Array[Vector3] = [
	Vector3(-1.4, 1.7, -10.6), Vector3(-3.1, 2.7, -12.2), Vector3(-5.0, 3.8, -14.2),
	Vector3(-7.3, 5.85, -9.7), Vector3(-5.1, 6.5, -9.3), Vector3(-2.9, 7.15, -9.9), Vector3(-0.7, 7.8, -10.5), Vector3(1.6, 8.45, -11.1), Vector3(3.8, 9.1, -10.7), Vector3(6.0, 9.75, -11.3),
	Vector3(7.2, 11.3, -12.6), Vector3(5.0, 12.1, -12.4), Vector3(2.8, 12.9, -12.6), Vector3(1.2, 13.7, -14.4), Vector3(2.0, 14.6, -16.6), Vector3(4.2, 15.6, -17.0), Vector3(6.3, 16.7, -17.0)]
const WIDE := 0.95
## Middle of the lower edge, which way it faces, how wide and how high.
const CURTAINS := [
	[Vector3(-6.0, 1.6, -14.2), 90.0, 6.0, 8.4],
	[Vector3(0.45, 4.2, -10.8), 90.0, 7.0, 9.0],
	[Vector3(2.4, 10.2, -15.5), 0.0, 8.4, 8.8],
]
const HOLES: Array[Vector3] = [Vector3(19.4, 9.7, -7.0), Vector3(-17.6, 14.2, -9.0)]
## Every hook but the one down at the hollow: from the shore the higher ones lead past all three ways as well.
const HOOKS: Array[StringName] = [&"HookFirst", &"HookSecond", &"HookLip", &"HookPerch", &"HookPerchBack", &"HookWindow", &"HookLight", &"HookLedge"]
const TERRACE := AABB(Vector3(-21, 16.3, -52), Vector3(42, 9, 35))
## Degrees a second in somebody's hand, and by its own weight.
const TURN := 55.0
const BACK := 22.0
## A step trembles for so long before it goes, and needs so long a dark to knit again.
const FEAR := 0.75
const DARK := 3.0

## Where the lamp and the mirror point: degrees about Y, degrees up.
var aim := Vector2.ZERO
var glance := Vector2.ZERO
var one := false
var been := false
## What light is on, bit by bit: the steps (the sample is the last), the curtains, the holes.
var hot := 0
var gone := 0
var open := 0
var shut := 0
var caught := false

var _rest := Vector2.ZERO
var _idle := Vector2.ZERO
var _alone := 0.0
var _puzzled := 0.0
var _fear := PackedFloat32Array()
var _dark := PackedFloat32Array()
var _hung := PackedFloat32Array()
var _steps: Array[KnitStep] = []
var _curtains: Array[KnitCurtain] = []
var _own: Array[RID] = []
var _seen := {}
var _shown_aim := Vector2.ZERO
var _shown_glance := Vector2.ZERO
var _head := Node3D.new()
var _glass := Node3D.new()
var _rays: Array[LampRay] = []
var _lamp_handle: Handle
var _mirror_handle: Handle
var _hooks: Array[GrapplePoint] = []
var _dazzled := {}

# ---- the truth ---------------------------------------------------------

func state() -> Variant:
	return [aim.snappedf(0.05), glance.snappedf(0.05), one, hot, gone, open, shut, caught, been]

func take(value: Variant, now: bool) -> void:
	aim = value[0]
	glance = value[1]
	one = value[2]
	hot = value[3]
	gone = value[4]
	open = value[5]
	shut = value[6]
	caught = value[7]
	been = value[8]
	if now:
		_shown_aim = aim
		_shown_glance = glance

## Light and dark are of the moment. Only that they have been up is kept.
func save_state() -> Variant:
	return been

func load_state(value: Variant) -> void:
	been = value is bool and value

func run(delta: float) -> void:
	_alone = 0.0 if Coop.together() or Game.is_busy() else _alone + delta
	been = been or Coop.together() and Coop.players().all(func(p: Player) -> bool: return Pair.is_up(p) and TERRACE.has_point(p.global_position))
	one = been or not Coop.together() and (one or _alone >= CoopTale.ALONE)
	aim = _turned(aim, _wanted("Lamp", LAMP, _rest), hands("Lamp") > 0, delta)
	glance = _turned(glance, _wanted("Mirror", MIRROR, _idle), hands("Mirror") > 0, delta)
	caught = not one and dir(aim).angle_to((MIRROR - LAMP).normalized()) < deg_to_rad(HALF + 0.4)
	var beams := []
	if not one:
		beams.append([LAMP, dir(aim)])
		if caught:
			beams.append([MIRROR, dir(glance)])
	_shine(beams, delta)
	_hush()
	_hint(delta)

static func dir(at: Vector2) -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(at.y), deg_to_rad(at.x), 0)) * Vector3.FORWARD

static func angles(way: Vector3) -> Vector2:
	var w := way.normalized()
	return Vector2(rad_to_deg(atan2(-w.x, -w.z)), rad_to_deg(asin(clampf(w.y, -1.0, 1.0))))

## What the eyes of whoever holds it rest on is what it is turned to.
func _wanted(handle: String, from: Vector3, rest: Vector2) -> Vector2:
	var player := Pair.by_slot(held_by(handle)) if hands(handle) > 0 else null
	if not player:
		return rest
	var eye := player.view.aim_origin()
	var way := player.view.forward()
	var end := _ray(eye, eye + way * 70.0)
	# What stands close before the eyes, the lamp itself above all, is looked past
	if end.distance_to(from) < 5.0:
		end = eye + way * 40.0
	return angles(end - from)

func _turned(was: Vector2, want: Vector2, held: bool, delta: float) -> Vector2:
	var off := Vector2(wrapf(want.x - was.x, -180.0, 180.0), want.y - was.y)
	var out := was + off.limit_length((TURN if held else BACK) * delta)
	return Vector2(wrapf(out.x, -180.0, 180.0), clampf(out.y, -70.0, 85.0))

func _shine(beams: Array, delta: float) -> void:
	hot = 0
	for i in _steps.size():
		var lit := beams.any(func(b: Array) -> bool: return _falls_on(b[0], b[1], _steps[i].home, WIDE * 0.7))
		hot |= int(lit) << i
		_fear[i] = minf(_fear[i] + delta, FEAR) if lit else maxf(_fear[i] - delta * 0.5, 0.0)
		_dark[i] = 0.0 if lit else _dark[i] + delta
		if _fear[i] >= FEAR:
			gone |= 1 << i
		elif gone >> i & 1 and _dark[i] >= DARK:
			gone &= ~(1 << i)
	for i in _curtains.size():
		var lit := beams.any(func(b: Array) -> bool: return _curtains[i].catches(b[0], b[1]) and _clear(b[0], _curtains[i].struck(b[0], b[1])))
		_hung[i] = 0.0 if lit else _hung[i] + delta
		if lit or one:
			open |= 1 << i
		elif _hung[i] >= DARK:
			open &= ~(1 << i)
	shut = 0
	for i in HOLES.size():
		if beams.any(func(b: Array) -> bool: return _falls_on(b[0], b[1], HOLES[i], 1.2)):
			shut |= 1 << i

func _falls_on(from: Vector3, way: Vector3, at: Vector3, radius: float) -> bool:
	var to := at - from
	return way.angle_to(to) < deg_to_rad(HALF) + atan(radius / to.length()) and _clear(from, at)

## No rock between the two. The rock does not move, and neither do the lamp, the mirror and what they are asked about.
func _clear(from: Vector3, at: Vector3) -> bool:
	var key := [from, at.snappedf(0.25)]
	if not _seen.has(key):
		if _seen.size() > 4000:
			_seen.clear()
		_seen[key] = _ray(from, at).distance_to(at) < 0.6
	return _seen[key]

## Where the rock ends this line. What hangs here does not count.
func _ray(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD, _own)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else to

## They cannot stand the lamp.
func _hush() -> void:
	for enemy: Enemy in get_tree().get_nodes_in_group(&"enemy"):
		if not enemy is Spitter:
			continue
		var dazzled := false
		for i in HOLES.size():
			dazzled = dazzled or shut >> i & 1 and enemy.global_position.distance_to(HOLES[i]) < 4.5
		if dazzled:
			if not _dazzled.has(enemy):
				_dazzled[enemy] = Vector2(enemy.senses.sight, enemy.senses.hearing)
			# Every tick, for CisternGround sets them too
			enemy.senses.sight = 0.0
			enemy.senses.hearing = 0.0
		elif _dazzled.has(enemy):
			enemy.senses.sight = _dazzled[enemy].x
			enemy.senses.hearing = _dazzled[enemy].y
			_dazzled.erase(enemy)

## Both down there, the way tried, and nobody has come up it. Whoever hangs on it does not start the count anew.
func _hint(delta: float) -> void:
	var below := Coop.together() and Coop.players().all(func(p: Player) -> bool: return p.global_position.y < 5.0 and Vector2(p.global_position.x, p.global_position.z).length() < 23.0)
	_puzzled = _puzzled + delta if below and _tried() else (0.0 if one or not Coop.together() or Coop.players().any(func(p: Player) -> bool: return TERRACE.has_point(p.global_position)) else _puzzled)
	Pair.hear(&"d3_threads_two", not one and _puzzled > 60.0)

func _tried() -> bool:
	return hands("Lamp") > 0 or Coop.players().any(func(p: Player) -> bool: return p.global_position.distance_to(STEPS[0]) < 7.0)

# ---- what is seen and heard --------------------------------------------

func follow(delta: float) -> void:
	var ease_ := 1.0 - exp(-18.0 * delta)
	_shown_aim = _eased(_shown_aim, aim, ease_)
	_shown_glance = _eased(_shown_glance, glance, ease_)
	_head.basis = Basis.looking_at(dir(_shown_aim))
	# A mirror stands half way between the light and where it sends it
	_glass.basis = Basis.looking_at(((LAMP - MIRROR).normalized() + dir(_shown_glance)).normalized())
	_rays[0].show_from(LAMP, dir(_shown_aim), _ray(LAMP, LAMP + dir(_shown_aim) * 60.0), not one, delta)
	_rays[1].show_from(MIRROR, dir(_shown_glance), _ray(MIRROR, MIRROR + dir(_shown_glance) * 60.0), caught, delta)
	for i in _steps.size():
		_steps[i].follow(gone >> i & 1, hot >> i & 1, delta)
	for i in _curtains.size():
		_curtains[i].follow(open >> i & 1, delta)
	_lamp_handle.enabled = not one
	_mirror_handle.enabled = not one
	for hook in _hooks:
		hook.enabled = one
		hook.visible = one

static func _eased(was: Vector2, to: Vector2, part: float) -> Vector2:
	return Vector2(was.x + wrapf(to.x - was.x, -180.0, 180.0) * part, lerpf(was.y, to.y, part))

# ---- building ----------------------------------------------------------

func _ready() -> void:
	super()
	_rest = angles(MIRROR - LAMP)
	_idle = angles(IDLE - MIRROR)
	aim = _rest
	glance = _idle
	_shown_aim = aim
	_shown_glance = glance
	for id in HOOKS:
		_hooks.append(get_parent().get_node(NodePath(id)))
	for i in STEPS.size():
		_add_step("Step%d" % i, STEPS[i], i)
	_add_step("Sample", LAMP + dir(_rest) * 5.0, STEPS.size())
	for i in CURTAINS.size():
		var c := KnitCurtain.new()
		c.name = "Curtain%d" % i
		c.position = CURTAINS[i][0]
		c.rotation_degrees.y = CURTAINS[i][1]
		c.size = Vector2(CURTAINS[i][2], CURTAINS[i][3])
		add_child(c)
		_curtains.append(c)
		_own.append(c.body.get_rid())
		_hung.append(DARK)
	for i in 2:
		_rays.append(LampRay.new())
		add_child(_rays[i])
	_float()
	_set_lamp()
	_set_mirror()
	# The rock can be felt for only when the world has turned once
	await get_tree().physics_frame
	await get_tree().physics_frame
	_set_legs()
	for s in _steps:
		var roof := _ray(s.home + Vector3.UP, s.home + Vector3.UP * 45.0)
		s.hang(clampf(roof.y - s.home.y, 6.0, 44.0))

func _add_step(title: String, at: Vector3, i: int) -> void:
	var s := KnitStep.new()
	s.name = title
	s.home = at
	s.radius = WIDE
	s.number = i
	add_child(s)
	_steps.append(s)
	_own.append(s.body.get_rid())
	_fear.append(0.0)
	_dark.append(DARK)

## Out of the water by one of the caps that float here, at any tide.
func _float() -> void:
	var raft := CisternRaft.new()
	raft.name = "RaftThreads"
	raft.position = Vector3(0.7, 0.0, -9.0)
	raft.radius = 1.5
	raft.tint = 0.3
	add_child(raft)
	_own.append(raft.get_rid())

## Three legs each, from under the thing to the rock.
func _set_legs() -> void:
	var m := Mold.new()
	m.grime = 0.25
	for stand: Array in [[LAMP, -0.3, 0.62], [MIRROR, -0.44, 0.45]]:
		var top: Vector3 = stand[0] + Vector3(0, float(stand[1]), 0)
		for i in 3:
			var a := TAU * i / 3.0 + 0.5
			var out := Vector3(cos(a), 0, sin(a))
			var from: Vector3 = top + out * float(stand[2])
			var foot := _ray(from, from + Vector3.DOWN * 3.0)
			m.tube("wood", [top + out * 0.05, foot], 0.027, 8)
			m.ball("brass", 0.035, foot, 8)
		var ground := _ray(top, top + Vector3.DOWN * 3.0)
		m.solid_box(Vector3(0.45, top.y - ground.y + 0.1, 0.45), (top + ground) * 0.5, &"metal")
	m.build(self, "Legs")

## Her big lamp: a brass drum with a lens before it, on three legs, a grip at either side.
func _set_lamp() -> void:
	var m := Mold.new()
	m.grime = 0.25
	m.drum("brass", 0.09, 0.07, LAMP + Vector3(0, -0.3, 0), 18)
	m.tube("brass", [LAMP + Vector3(-0.27, 0, 0), LAMP + Vector3(-0.24, -0.2, 0), LAMP + Vector3(0, -0.27, 0), LAMP + Vector3(0.24, -0.2, 0), LAMP + Vector3(0.27, 0, 0)], 0.016, 8, true, 3)
	m.build(self, "Yoke")
	_head.name = "Head"
	_head.position = LAMP
	add_child(_head)
	var h := Mold.new()
	h.grime = 0.15
	var forward := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
	h.lathe("brass", [Vector2(0.0, -0.26), Vector2(0.1, -0.25), Vector2(0.17, -0.17), Vector2(0.2, -0.05), Vector2(0.2, 0.16), Vector2(0.225, 0.17), Vector2(0.225, 0.2), Vector2(0.185, 0.2), Vector2(0.185, 0.12)], forward, 28)
	h.lathe("brass", [Vector2(0.05, -0.1), Vector2(0.075, -0.1), Vector2(0.075, 0.13), Vector2(0.05, 0.13)], Transform3D(Basis(), Vector3(0, 0.2, 0.05)), 16)
	for s: float in [-1.0, 1.0]:
		h.tube("brass", [Vector3(s * 0.2, 0, 0), Vector3(s * 0.27, 0, 0)], 0.018, 8)
		h.tube("wood_dark", [Vector3(s * 0.15, 0, 0.2), Vector3(s * 0.17, -0.02, 0.36)], 0.018, 8)
	h.build(_head, "Drum")
	_lens(_head, 0.183, Vector3(0, 0, -0.15), Color(1.0, 0.72, 0.42), 9.0)
	_lamp_handle = _handle("Lamp", "to turn the lamp", LAMP + Vector3(0.3, -0.15, 0.35), 0.6)

## A round shaving mirror as large as a tray, in a fork on a post.
func _set_mirror() -> void:
	var m := Mold.new()
	m.grime = 0.25
	m.tube("brass", [MIRROR + Vector3(-0.34, 0, 0), MIRROR + Vector3(-0.28, -0.25, 0), MIRROR + Vector3(0, -0.42, 0), MIRROR + Vector3(0.28, -0.25, 0), MIRROR + Vector3(0.34, 0, 0)], 0.015, 8, true, 3)
	m.build(self, "Fork")
	_glass.name = "Glass"
	_glass.position = MIRROR
	add_child(_glass)
	var g := Mold.new()
	g.hoop("brass", 0.3, 0.018, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 36)
	g.lathe("wood_dark", [Vector2(0.0, 0.02), Vector2(0.29, 0.02), Vector2(0.29, 0.0), Vector2(0.0, 0.0)], Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.004)), 36)
	g.build(_glass, "Back")
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color(0.85, 0.9, 0.95)
	silver.metallic = 1.0
	silver.roughness = 0.06
	silver.emission_enabled = true
	silver.emission = Color(1.0, 0.72, 0.42)
	silver.emission_energy_multiplier = 0.25
	Build.part(_glass, Build.tube(0.285, 0.285, 0.008, 36), silver, Vector3(0, 0, -0.006), Vector3(90, 0, 0))
	_mirror_handle = _handle("Mirror", "to turn the mirror", MIRROR + Vector3(0, -0.2, -0.4), 0.6)

func _lens(parent: Node3D, radius: float, at: Vector3, colour: Color, energy: float) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = colour
	glass.emission_enabled = true
	glass.emission = colour
	glass.emission_energy_multiplier = energy
	Build.part(parent, Build.tube(radius, radius, 0.02, 28), glass, at, Vector3(90, 0, 0))

func _handle(id: String, verb: String, at: Vector3, extra: float) -> Handle:
	var h := Handle.new()
	h.name = id
	h.verb = verb
	h.extra_reach = extra
	h.position = at
	add_child(h)
	return h

# ---- its parts ---------------------------------------------------------

## The light itself: the ribbon in the air, and the lamp that lights the rock where it lands.
class LampRay extends Node3D:
	var _air := MeshInstance3D.new()
	var _spot := SpotLight3D.new()
	var _mat := ShaderMaterial.new()
	var _on := 0.0

	func _ready() -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N := 24
		for j in N + 1:
			for i in 9:
				st.set_uv(Vector2(i / 4.0 - 1.0, pow(float(j) / N, 1.6)))
				st.add_vertex(Vector3(0, 0, -float(j) / N))
		for j in N:
			for i in 8:
				var a := j * 9 + i
				for k: int in [a, a + 1, a + 9, a + 1, a + 10, a + 9]:
					st.add_index(k)
		_mat.shader = load("res://levels/l3_cisterns/lamp_beam.gdshader")
		_mat.set_shader_parameter(&"spread", tan(deg_to_rad(HALF)))
		_air.mesh = st.commit()
		_air.material_override = _mat
		_air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_air.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_air.custom_aabb = AABB(Vector3(-3, -3, -1), Vector3(6, 6, 1))
		add_child(_air)
		_spot.light_color = Color(1.0, 0.78, 0.5)
		_spot.spot_range = 62.0
		_spot.spot_angle = HALF * 1.25
		_spot.spot_angle_attenuation = 0.6
		_spot.spot_attenuation = 0.35
		_spot.light_energy = 0.0
		add_child(_spot)

	func show_from(from: Vector3, way: Vector3, end: Vector3, lit: bool, delta: float) -> void:
		_on = move_toward(_on, float(lit), delta * 4.0)
		visible = _on > 0.01
		if not visible:
			return
		global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT), from + way * 0.2)
		_air.scale = Vector3(1, 1, maxf(from.distance_to(end) - 0.2, 0.5))
		_mat.set_shader_parameter(&"energy", _on)
		_spot.light_energy = 26.0 * _on

## One step: a dish of knitted threads that hangs from the roof by a few long ones.
class KnitStep extends Node3D:
	const UP := 3.4
	var home := Vector3.ZERO
	var radius := 0.95
	var number := 0
	var body := StaticBody3D.new()
	var _dish := MeshInstance3D.new()
	var _threads := MeshInstance3D.new()
	var _shape := CollisionShape3D.new()
	var _mat := ShaderMaterial.new()
	## 0 drawn up, 1 there to stand on.
	var _knit := 1.0
	var _was_gone := false
	var _fear := 0.0

	func _ready() -> void:
		position = home
		_mat.shader = load("res://levels/l3_cisterns/knit.gdshader")
		_mat.set_shader_parameter(&"mix_in", CisternThreads.region(home) * 0.8)
		_dish.mesh = _woven()
		_dish.material_override = _mat
		_dish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dish.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(_dish)
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + number
		var strands := []
		for i in 11:
			var a := TAU * (i + rng.randf() * 0.6) / 11.0
			strands.append([Vector3(cos(a) * radius, 0, sin(a) * radius), rng.randf_range(0.96, 1.03), 14])
		_threads.mesh = CisternThreads.mesh(strands, 40 + number)
		_threads.material_override = CisternThreads.material(1.0, {width = 0.008, sway = 0.0, beads = 6.0})
		_threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_threads.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(_threads)
		var disc := CylinderShape3D.new()
		disc.radius = radius
		disc.height = 0.24
		_shape.shape = disc
		_shape.position.y = -0.12
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.add_to_group(&"nav_ignore")
		body.set_meta(&"surface", &"flesh")
		body.add_child(_shape)
		add_child(body)
		hang(24.0)

	func _woven() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const ROUND := 40
		const OUT := 7
		for j in OUT + 1:
			for i in ROUND + 1:
				var r := float(j) / OUT
				var a := TAU * i / ROUND
				st.set_uv(Vector2(float(i) / ROUND, r))
				# A shallow dish: the middle is where the feet stand, the rim comes up where it hangs
				st.add_vertex(Vector3(cos(a) * r * radius, 0.09 * pow(r, 5.0) + 0.012 * sin(a * 5.0 + number) * r, sin(a) * r * radius))
		for j in OUT:
			for i in ROUND:
				var k := j * (ROUND + 1) + i
				for v: int in [k, k + 1, k + ROUND + 1, k + 1, k + ROUND + 2, k + ROUND + 1]:
					st.add_index(v)
		st.generate_normals()
		return st.commit()

	## So high is the roof over it.
	func hang(high: float) -> void:
		_threads.scale.y = high
		_threads.position.y = high + 0.06
		set_meta(&"high", high)

	func follow(is_gone: bool, is_hot: bool, delta: float) -> void:
		if is_gone != _was_gone:
			_was_gone = is_gone
			CisternSound.once("part", self, -12.0, 5.0)
		_knit = move_toward(_knit, float(not is_gone), delta * (2.6 if is_gone else 0.9))
		_fear = move_toward(_fear, float(is_hot), delta * 5.0)
		var t := Time.get_ticks_msec() * 0.001
		var up := UP * (1.0 - smoothstep(0.0, 1.0, _knit))
		var high: float = get_meta(&"high")
		var small := lerpf(0.16, 1.0, smoothstep(0.0, 1.0, _knit))
		_dish.position = Vector3(sin(t * 43.0) * 0.02, sin(t * 37.0) * 0.015, 0) * _fear + Vector3.UP * up
		_dish.scale = Vector3(small, lerpf(3.0, 1.0, _knit), small)
		_threads.scale = Vector3(small, high - up, small)
		_mat.set_shader_parameter(&"knit", smoothstep(0.0, 0.8, _knit))
		_mat.set_shader_parameter(&"afraid", _fear)
		# Knitted again, it does not come up through somebody who is swimming there
		var solid := _knit > 0.92 if _shape.disabled else _knit > 0.7
		if _shape.disabled == solid:
			_shape.disabled = not solid

## Threads hung close across the way. They open while light is on them.
class KnitCurtain extends Node3D:
	const LEFT := 0.14
	var size := Vector2(6, 8)
	## The shortest of them, as a share of the height.
	var least := 0.84
	var body := StaticBody3D.new()
	var _threads := MeshInstance3D.new()
	var _long := MeshInstance3D.new()
	var _shape := CollisionShape3D.new()
	var _light := OmniLight3D.new()
	var _drawn := 0.0
	var _was_open := false

	func _ready() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(position.x * 10.0) + 77
		var strands := []
		for i in int(size.x * 34.0):
			strands.append([Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0, rng.randfn(0.0, 0.1)), size.y * rng.randf_range(least, 1.0), 12])
		_threads.mesh = CisternThreads.mesh(strands, 12)
		_threads.material_override = CisternThreads.material(1.25, {root_fade = 1.0, width = 0.008})
		var few := []
		for i in 26:
			few.append([Vector3(rng.randf_range(-0.5, 0.5) * size.x, 26.0, rng.randfn(0.0, 0.1)), 27.0, 10])
		_long.mesh = CisternThreads.mesh(few, 13)
		_long.material_override = CisternThreads.material(0.7)
		for m: MeshInstance3D in [_threads, _long]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.extra_cull_margin = 2.0
			m.position.y = size.y
			add_child(m)
		_light.light_color = Color("5fd8ff")
		_light.light_energy = 1.2
		_light.omni_range = 5.0
		_light.position = Vector3(0, size.y * 0.5, 0.5)
		add_child(_light)
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		body.add_to_group(&"nav_ignore")
		body.set_meta(&"surface", &"flesh")
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, size.y, 0.36)
		_shape.shape = box
		_shape.position.y = size.y * 0.5
		body.add_child(_shape)
		add_child(body)

	## Where a line from here goes through it, or INF.
	func struck(from: Vector3, way: Vector3) -> Vector3:
		var normal := global_basis.z
		var by := way.dot(normal)
		if absf(by) < 0.02:
			return Vector3.INF
		var far := (global_position - from).dot(normal) / by
		return from + way * far if far > 0.0 else Vector3.INF

	func catches(from: Vector3, way: Vector3) -> bool:
		var at := struck(from, way)
		if at == Vector3.INF:
			return false
		var here := to_local(at)
		return absf(here.x) < size.x * 0.5 and here.y > 0.0 and here.y < size.y

	func follow(is_open: bool, delta: float) -> void:
		if is_open != _was_open:
			_was_open = is_open
			CisternSound.once("part", self, -5.0, 8.0)
		_drawn = move_toward(_drawn, float(is_open), delta * (1.1 if is_open else 0.8))
		_threads.scale.y = lerpf(1.0, LEFT, smoothstep(0.0, 1.0, _drawn))
		_light.light_energy = lerpf(1.2, 0.5, _drawn)
		var solid := _drawn < 0.45
		if solid and _shape.disabled and _somebody_in_it():
			return
		if _shape.disabled == solid:
			_shape.disabled = not solid

	func _somebody_in_it() -> bool:
		for p: Player in get_tree().get_nodes_in_group(&"player"):
			var here := to_local(p.global_position)
			if absf(here.x) < size.x * 0.5 + 0.4 and absf(here.z) < 0.62 and here.y > -1.9 and here.y < size.y:
				return true
		return false
