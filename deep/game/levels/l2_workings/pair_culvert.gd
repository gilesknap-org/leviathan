class_name PairCulvert extends Node3D
# The culvert's gate for two (group coop_only), in place of the bolted grating: two leaves, a handle at each side, too far apart
# for one. So both are there before the way leads out over the Bore again. +Z is the Sump's side.

const OPEN := &"l2_culvert"
const HIGH := 2.5
## Both handles are seen between the legs of the arch in front.
const WIDE := 1.6
const PLATE := 2.6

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
	if Game.flag(OPEN) and not gate.is_open:
		gate.take([true, 1.0], true)
	var steel := Build.paint("4a5055", 0.7, 0.5)
	var rust: Material = load("res://world/materials/mat_rust.tres")
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"metal")
	add_child(body)
	for s: float in [-1.0, 1.0]:
		# A plate at each side, on into the rock, before which the leaf goes when it opens
		_wall(body, Vector3(PLATE, 4.7, 0.12), Vector3(s * (WIDE * 0.5 + 0.02 + PLATE * 0.5), 2.3, 0.25), rust)
		Build.part(self, Build.block(Vector3(0.16, HIGH + 0.2, 0.2), 0.02), steel, Vector3(s * (WIDE * 0.5 + 0.06), HIGH * 0.5, 0.26))
	_wall(body, Vector3(WIDE + 0.1, 2.2, 0.12), Vector3(0, HIGH + 1.15, 0.25), rust)
	Build.part(self, Build.block(Vector3(WIDE + 0.3, 0.18, 0.2), 0.02), steel, Vector3(0, HIGH + 0.1, 0.26))
	CoopKit.lamp(self, Vector3(0, HIGH + 0.45, 0.9), "ffc070", 6.0, 1.6)

func _wall(body: StaticBody3D, size: Vector3, at: Vector3, paint: Material) -> void:
	Build.part(self, Build.block(size, 0.01), paint, at)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
