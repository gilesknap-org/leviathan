class_name PlaceholderRig extends Node3D
# A creature made of joints and simple meshes, posed in code. One subclass per creature.

var joints := {}
## Hitboxes: {joint, at, size, part, mult}.
var boxes: Array[Dictionary] = []
## clip: [length, contact]
var clips := {
	&"idle": [2.0, 0.0], &"walk": [1.0, 0.0], &"run": [0.6, 0.0], &"attack_a": [0.95, 0.42], &"attack_b": [1.1, 0.5],
	&"hit": [0.3, 0.0], &"stagger": [0.9, 0.0], &"spawn": [1.0, 0.0], &"alert": [0.7, 0.0], &"death_a": [1.0, 0.0],
}
var glowing: Array[StandardMaterial3D] = []
## Metres covered by one full gait cycle.
var gait := 1.5

var _clip := &""
var _time := 0.0
var _rate := 1.0
var _phase := randf() * TAU
var _clock := randf() * 10.0
var _rest := {}
var _now := {}
var _parts := {}
var _dead := -1.0
var _fall_axis := Vector3.RIGHT
var _root: Node3D
var _base_glow: Array[float] = []

static func make(id: StringName) -> PlaceholderRig:
	var path := "res://enemies/placeholder/%s_rig.gd" % id
	var rig: PlaceholderRig = (load(path) as GDScript).new() if ResourceLoader.exists(path) else PlaceholderRig.new()
	rig._root = Build.joint(rig, "root")
	rig.joints[&"root"] = rig._root
	rig._build()
	for key: StringName in rig.joints:
		rig._rest[key] = (rig.joints[key] as Node3D).transform
		rig._now[key] = Vector3.ZERO
	for m in rig.glowing:
		rig._base_glow.append(m.emission_energy_multiplier)
	return rig

func _build() -> void:
	Build.part(_root, Build.block(Vector3(0.6, 1.6, 0.4)), Build.paint("803030"), Vector3(0, 0.8, 0))
	boxes.append({joint = &"root", at = Vector3(0, 0.8, 0), size = Vector3(0.35, 1.6, 0), part = &"body", mult = 1.0})

## Fill `p` with rest-relative joint rotations in degrees. `run` is 0..1, `s` the gait phase.
## Clips add to it with `t` in 0..1 and `c` the contact point in 0..1. "root_at" moves the root.
func _pose(_p: Dictionary, _s: float, _run: float, _clip_: StringName, _t: float, _c: float) -> void:
	pass

func add_joint(id: StringName, parent: StringName, at: Vector3, turn := Vector3.ZERO) -> Node3D:
	var node := Build.joint(joints[parent], id, at, turn)
	joints[id] = node
	return node

## An own copy of a glowing material, so one creature can flare without the rest.
func own_glow(color: String, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = Build.paint(color, 0.0, 0.4, energy).duplicate()
	glowing.append(m)
	return m

func box(joint: StringName, at: Vector3, size: Vector3, part: StringName, mult: float) -> void:
	boxes.append({joint = joint, at = at, size = size, part = part, mult = mult})

func has_clip(clip: StringName) -> bool:
	return clips.has(clip)

func length(clip: StringName) -> float:
	return clips[clip][0] if clips.has(clip) else 0.5

func contact(clip: StringName) -> float:
	return clips[clip][1] if clips.has(clip) else 0.2

func play(clip: StringName, rate: float) -> void:
	_clip = clip
	_time = 0.0
	_rate = rate

func glow(amount: float) -> void:
	for i in glowing.size():
		glowing[i].emission_energy_multiplier = _base_glow[i] * (1.0 + amount * 5.0)

func advance(delta: float, speed: float, body: Enemy) -> void:
	_clock += delta
	if _dead >= 0.0:
		return
	_phase = fmod(_phase + speed * delta / gait * TAU, TAU)
	var t := 0.0
	var c := 0.45
	if _clip:
		var span: float = clips[_clip][0]
		# Up to contact at the stretched rate, after it at the authored one.
		_time += delta * (_rate if _time < contact(_clip) else 1.0)
		t = _time / span
		c = contact(_clip) / span
		if t >= 1.0:
			_clip = &""
			t = 0.0
	var p := {}
	_pose(p, _phase, clampf(speed / maxf(body.run_speed, 0.1), 0.0, 1.2), _clip, t, c)
	_apply(p, delta, 22.0)

func _apply(p: Dictionary, delta: float, rate: float) -> void:
	var blend := 1.0 - exp(-rate * delta)
	for key: StringName in joints:
		var node: Node3D = joints[key]
		if not is_instance_valid(node):
			continue
		_now[key] = (_now[key] as Vector3).lerp(p.get(key, Vector3.ZERO), blend)
		var rest: Transform3D = _rest[key]
		node.basis = rest.basis * Basis.from_euler(_now[key] * (PI / 180.0))
	var at: Vector3 = p.get(&"root_at", Vector3.ZERO)
	_root.position = _root.position.lerp((_rest[&"root"] as Transform3D).origin + at, blend)

static func bell(t: float, a: float, b: float, soft := 0.1) -> float:
	return smoothstep(a, a + soft, t) * (1.0 - smoothstep(b - soft, b, t))

## Wind up to `c`, then snap through and settle: -1 at full draw, +1 just after contact.
static func blow(t: float, c: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < c * 0.8:
		return -smoothstep(0.0, c * 0.55, t)
	if t < c + 0.08:
		return lerpf(-1.0, 1.0, smoothstep(c * 0.8, c + 0.08, t))
	return 1.0 - smoothstep(c + 0.2, 1.0, t)

func detach(part: StringName, velocity: Vector3) -> void:
	for spec in boxes:
		if spec.part != part:
			continue
		var node: Node3D = joints[spec.joint]
		for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if not m.visible:
				continue
			Fx.scrap(m.mesh, m.material_override, m.global_transform, velocity + Vector3(randf_range(-1, 1), randf(), randf_range(-1, 1)), 0.09, 9.0, &"gib", true)
			m.hide()
		return

func restore(part: StringName) -> void:
	for spec in boxes:
		if spec.part == part:
			for m: MeshInstance3D in (joints[spec.joint] as Node3D).find_children("*", "MeshInstance3D", true, false):
				m.show()

## Collapse away from the blow: limbs go limp while the root topples.
func fall(direction: Vector3, force: float) -> void:
	_dead = 0.0
	var flat := Vector3(direction.x, 0, direction.z).normalized()
	if flat.length() < 0.5:
		flat = Vector3.BACK
	_fall_axis = Vector3.UP.cross(flat).normalized()
	var limp := {}
	for key: StringName in joints:
		if key != &"root":
			limp[key] = Vector3(randf_range(-38, 38), randf_range(-20, 20), randf_range(-30, 30))
	var tween := create_tween().set_parallel()
	var time := clampf(0.75 - force * 0.02, 0.4, 0.75)
	tween.tween_method(_topple.bind(limp), 0.0, 1.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func _topple(t: float, limp: Dictionary) -> void:
	_root.basis = Basis(_fall_axis, t * deg_to_rad(_fall_degrees()))
	_root.position.y = (_rest[&"root"] as Transform3D).origin.y * (1.0 - t) + _lying_height() * t
	for key: StringName in limp:
		var node: Node3D = joints[key]
		if is_instance_valid(node):
			var rest: Transform3D = _rest[key]
			node.basis = rest.basis * Basis.from_euler((_now[key] as Vector3).lerp(limp[key], t) * (PI / 180.0))

func _fall_degrees() -> float:
	return 86.0

func _lying_height() -> float:
	return 0.18
