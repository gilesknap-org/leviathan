class_name EngineLeaf extends AnimatableBody3D
# A valve of three leaves. It opens on the beat and closes again behind it: go through on the thump.

## Metres from the middle to the rim.
@export var radius := 2.5
@export var open_for := 2.6
## Stays open once this is set.
@export var rest_flag := &""

var open := 0.0
var _leaves: Array[Node3D] = []
var _shape: CollisionShape3D
var _left := 0.0

func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	add_to_group(&"nav_ignore")
	# It folds and goes nowhere: for two each machine opens its own, on the same beat
	add_to_group(&"coop_local")
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * 2.0, radius * 2.0, 0.5)
	_shape.shape = box
	add_child(_shape)
	var skin: Material = load("res://levels/l5_engine/materials/leaf.tres")
	for i in 3:
		var hinge := Node3D.new()
		hinge.rotation.z = i * TAU / 3.0
		add_child(hinge)
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf_mesh()
		leaf.material_override = skin
		leaf.position.y = radius
		hinge.add_child(leaf)
		_leaves.append(leaf)
	(func() -> void: WorldFx.current.beat.connect(_on_beat)).call_deferred()

func _on_beat(_s: float) -> void:
	_left = open_for
	EngineSound.play("leaf", self, global_position, -2.0, 8.0)

func _physics_process(delta: float) -> void:
	_left -= delta
	var resting := rest_flag != &"" and bool(Game.flag(rest_flag))
	var goal := 1.0 if _left > 0.0 or resting else 0.0
	# Never shut on whoever is standing in it.
	if goal == 0.0 and open > 0.5 and Coop.players().any(func(p: Player) -> bool: return p.global_position.distance_to(global_position) < 2.0):
		goal = 1.0
	open = move_toward(open, goal, delta * (3.2 if goal > open else 1.1))
	_shape.disabled = open > 0.45
	var swing := ease(open, 0.5)
	for leaf in _leaves:
		leaf.rotation.x = -swing * 1.35 + 0.03 * sin(Time.get_ticks_msec() * 0.001 + leaf.get_instance_id())

## A sail hung from its upper edge, bellied, meeting the others in the middle.
func _leaf_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var point := func(u: float, v: float) -> Vector3:
		var half := radius * sin(PI / 3.0) * 1.06
		var x := lerpf(-half, half, u)
		var rim := sqrt(maxf(radius * radius * 1.06 - x * x, 0.0))
		var tip := absf(x) * 0.577 - 0.06
		var y := lerpf(rim, tip, v)
		return Vector3(x, y - radius, -0.55 * sin(v * PI) * (1.0 - pow(absf(u * 2.0 - 1.0), 2.0)))
	for i in n:
		for j in n:
			var q := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			for c: Vector2 in q:
				st.set_uv(c / n)
				st.add_vertex(point.call(c.x / n, c.y / n))
	st.generate_normals()
	return st.commit()
