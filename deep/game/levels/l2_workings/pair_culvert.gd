class_name PairCulvert extends Node3D
# The culvert's gate for two (group coop_only), in place of the bolted grating: two leaves, a handle at each side, too far apart
# for one. So both are there before the way leads out over the Bore again. +Z is the Sump's side.

const OPEN := &"l2_culvert"
const HIGH := 2.5
## Both handles are seen between the legs of the arch in front.
const WIDE := 1.6
const PLATE := 2.6
## The posts at the ledge's side, just clear of a leaf that has gone all the way.
const POST := 1.92

var gate: TwoHander

func _ready() -> void:
	gate = TwoHander.new()
	gate.name = "Gate"
	gate.width = WIDE
	gate.height = HIGH
	gate.position = Vector3(0, 0.05, 0)
	add_child(gate)
	for h in gate.handles:
		h.needs_flag = "l2_fuse_sump"
		h.locked_text = "Take the Sump fuse first"
		h.position.z = 0.36
	gate.opened.connect(func() -> void:
		if Coop.host:
			Game.set_flag(OPEN))
	if (Game.flag(OPEN) or Coop.cleared()) and not gate.is_open:
		gate.take([true, 1.0], true)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"metal")
	add_child(body)
	for s: float in [-1.0, 1.0]:
		# A plate at each side, on into the rock, before which the leaf goes when it opens
		_wall(body, Vector3(PLATE, 4.7, 0.12), Vector3(s * (WIDE * 0.5 + 0.02 + PLATE * 0.5), 2.3, 0.25))
	_wall(body, Vector3(WIDE + 0.1, 2.2, 0.12), Vector3(0, HIGH + 1.15, 0.25))
	_plates()
	_shoring()
	for leaf in gate.get_children():
		if leaf is AnimatableBody3D:
			_leaf(leaf)
	_lamp(Vector3(0, HIGH + 0.75, 0.62), Vector3(0, HIGH + 0.45, 0.9), 6.0, 1.6)
	_lamp(Vector3(0, HIGH + 0.75, -0.3), Vector3(0, HIGH + 0.4, -0.8), 6.5, 1.5)

func _wall(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)

# ---- what is seen of it ------------------------------------------------
# Poured with Mold: the shaders read wear, grime and damp from vertex colour, and a plain box has none and comes out black.

## Towards the Sump: grey plates riveted to rusty straps, and the frame.
func _plates() -> void:
	var m := Mold.new()
	m.grime = 0.45
	var edge := WIDE * 0.5 + 0.02
	var far := edge + PLATE
	for s: float in [-1.0, 1.0]:
		m.block("steel_dark", Vector3(PLATE, 4.7, 0.09), Vector3(s * (edge + PLATE * 0.5), 2.3, 0.25), 0.0)
		for k in 3:
			var x := s * (edge + PLATE * (k + 0.5) / 3.0)
			for row in 3:
				m.block("paint_grey", Vector3(PLATE / 3.0 - 0.012, 1.54, 0.03), Vector3(x, 0.74 + 1.555 * row, 0.3), 0.006)
	m.block("steel_dark", Vector3(WIDE + 0.1, 2.05, 0.09), Vector3(0, HIGH + 1.12, 0.25), 0.0)
	m.block("paint_grey", Vector3(WIDE + 0.02, 2.0, 0.03), Vector3(0, HIGH + 1.15, 0.3), 0.006)
	# Straps over the joints, a rivet every hand and a half
	for s: float in [-1.0, 1.0]:
		for x: float in [edge + PLATE / 3.0, edge + PLATE * 2.0 / 3.0]:
			m.block("rust", Vector3(0.11, 4.6, 0.022), Vector3(s * x, 2.3, 0.322), 0.004)
			for n in 20:
				_rivet(m, Vector3(s * x, 0.12 + 0.23 * n, 0.333))
	for y: float in [1.52, 3.07]:
		for s: float in [-1.0, 1.0]:
			if y > HIGH:
				continue
			m.block("rust", Vector3(PLATE, 0.11, 0.02), Vector3(s * (edge + PLATE * 0.5), y, 0.32), 0.004)
			for n in 10:
				_rivet(m, Vector3(s * (edge + 0.2 + 0.25 * n), y, 0.331))
	m.block("rust", Vector3(far * 2.0, 0.11, 0.02), Vector3(0, 3.07, 0.32), 0.004)
	for n in 27:
		_rivet(m, Vector3(-far + 0.2 + 0.25 * n, 3.07, 0.331))
	for s: float in [-1.0, 1.0]:
		m.block("steel_dark", Vector3(0.16, HIGH + 0.2, 0.2), Vector3(s * (WIDE * 0.5 + 0.06), HIGH * 0.5, 0.26), 0.02)
	m.block("steel_dark", Vector3(WIDE + 0.3, 0.18, 0.2), Vector3(0, HIGH + 0.1, 0.26), 0.02)
	m.build(self, "Plates")

func _rivet(m: Mold, at: Vector3) -> void:
	m.lathe("steel", [Vector2(0.021, 0), Vector2(0.015, 0.012), Vector2(0, 0.016)], Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at), 8, 80.0)

## Towards the ledge: boards on end, held by a lintel on two posts. The leaves go between the posts and the boards.
func _shoring() -> void:
	var m := Mold.new()
	m.grime = 0.3
	var far := WIDE * 0.5 + 0.02 + PLATE
	var wide := 0.23
	for n in int(far * 2.0 / wide):
		var x := -far + wide * (n + 0.5)
		var over := absf(x) < WIDE * 0.5 + 0.1
		var foot := HIGH + 0.04 if over else -0.05
		var top := 4.62 - 0.05 * absf(sin(n * 2.3))
		m.block("wood" if n % 5 == 1 or n % 7 == 3 else "wood_dark", Vector3(wide - 0.012, top - foot, 0.03), Vector3(x, (top + foot) * 0.5, 0.186 - 0.006 * (n % 3)), 0.005)
	for s: float in [-1.0, 1.0]:
		m.block("wood_dark", Vector3(0.2, HIGH + 0.2, 0.2), Vector3(s * POST, HIGH * 0.5, 0.03), 0.015)
		m.block("steel_dark", Vector3(0.23, 0.07, 0.23), Vector3(s * POST, HIGH - 0.02, 0.03), 0.004)
		# From the lintel to the roof
		var foot := Vector3(s * POST, HIGH + 0.36, 0.05)
		var head := Vector3(s * 0.75, 4.55, 0.05)
		var up := (head - foot).normalized()
		m.block("wood_dark", Vector3(0.15, foot.distance_to(head), 0.15), Transform3D(Basis(up.cross(Vector3.BACK), up, Vector3.BACK), (foot + head) * 0.5), 0.012)
	m.block("wood_dark", Vector3(POST * 2.0 + 0.5, 0.25, 0.24), Vector3(0, HIGH + 0.235, 0.03), 0.018)
	m.build(self, "Shoring")

## As the door of the Switchyard: dark steel, ribs across, an orange bar.
func _leaf(leaf: Node3D) -> void:
	for part in leaf.get_children():
		if part is MeshInstance3D:
			part.queue_free()
	var m := Mold.new()
	m.grime = 0.3
	var wide := WIDE * 0.5
	m.block("steel_dark", Vector3(wide - 0.004, HIGH, 0.27), Vector3.ZERO, 0.02)
	for y: float in [0.13, 0.36, 0.62, 0.86]:
		m.block("steel_dark", Vector3(wide * 0.88, 0.1, 0.3), Vector3(0, (y - 0.5) * HIGH, 0), 0.015)
	m.block("paint_orange", Vector3(wide * 0.9, 0.06, 0.306), Vector3(0, -0.02 * HIGH, 0), 0.008)
	m.block("paint_stripe", Vector3(wide * 0.94, 0.16, 0.28), Vector3(0, -0.5 * HIGH + 0.12, 0), 0.006)
	for y: float in [0.2, 0.29, 0.44, 0.55, 0.7, 0.78, 0.94]:
		for x: float in [-0.44, 0.44]:
			for z: float in [-1.0, 1.0]:
				m.lathe("steel", [Vector2(0.018, 0), Vector2(0.013, 0.01), Vector2(0, 0.014)], Transform3D(Basis(Vector3.RIGHT, z * PI * 0.5), Vector3(x * wide, (y - 0.5) * HIGH, z * 0.135)), 8, 80.0)
	m.build(leaf, "Look")

func _lamp(at: Vector3, light: Vector3, reach: float, energy: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = load("res://world/kit/lamp_caged.res")
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_instance_shader_parameter(&"lamp", Vector3(1.0, 0.86, 0.66))
	m.set_instance_shader_parameter(&"lit", 1.0)
	add_child(m)
	# The arm it hangs from
	var arm := Mold.new()
	arm.block("steel_dark", Vector3(0.05, 0.05, absf(at.z - 0.2)), Vector3(at.x, at.y + 0.02, (at.z + 0.2) * 0.5), 0.006)
	arm.build(self, "Arm")
	CoopKit.lamp(self, light, "ffc070", reach, energy)
