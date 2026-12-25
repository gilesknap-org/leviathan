class_name PuzzleRoom extends Node3D
# The place kept for a puzzle. Loads res://puzzles/<id>/<id>.tscn when it exists; until then an empty, lamplit room with one
# switch that sets the same flag. Origin at the middle of the door, on the floor; -Z leads in.

@export var id := ""
## Clear space inside: width, height, depth.
@export var size := Vector3(6, 4, 6)

const LAMP := Color("ffc04a")
const FLOOR := Color("6f6d68")
const WALL := Color("a59c84")

func _ready() -> void:
	var path := "res://puzzles/%s/%s.tscn" % [id, id]
	if ResourceLoader.exists(path):
		add_child((load(path) as PackedScene).instantiate())
	else:
		_stand_in()
	add_child(keep(id, size, Vector3(0, size.y * 0.5, -size.z * 0.5), Vector3(0, 0.05, -1.2)))

## The answer is kept the moment it is found: the next checkpoint may be a long walk away. `at` is the middle of the place, and
## `stand` where a save puts the player back, facing out.
static func keep(puzzle: String, box: Vector3, at: Vector3, stand: Vector3) -> Checkpoint:
	var save := Checkpoint.new()
	save.name = "Solved"
	save.needs_flag = StringName("puzzle_" + puzzle)
	save.size = box
	save.position = at
	var mark := Marker3D.new()
	mark.position = stand - at
	mark.rotation.y = PI
	save.add_child(mark)
	return save

## Whether the real puzzle is here.
func built() -> bool:
	return get_node_or_null("Switch") == null

func _stand_in() -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var t := 0.3
	_slab(FLOOR, Vector3(w, t, d + t), Vector3(0, -t / 2, (t - d) / 2))
	_slab(FLOOR, Vector3(w + t * 2, t, d + t * 2), Vector3(0, h + t / 2, -d / 2))
	_slab(WALL, Vector3(w, h, t), Vector3(0, h / 2, -d - t / 2))
	for side: float in [-1.0, 1.0]:
		_slab(WALL, Vector3(t, h, d + t * 2), Vector3(side * (w + t) / 2, h / 2, -d / 2))
		_slab(WALL, Vector3(w / 2 - 1.0, h, t), Vector3(side * (w / 2 + 1.0) / 2, h / 2, t / 2))
	_slab(WALL, Vector3(2.0, h - 2.6, t), Vector3(0, (h + 2.6) / 2, t / 2))
	var lamp := LightFixture.new()
	lamp.kind = "caged"
	lamp.color = LAMP
	lamp.energy = 4.0
	lamp.reach = maxf(w, d) * 1.2
	lamp.position = Vector3(0, h - 0.1, -d / 2)
	add_child(lamp)
	var switch := Switch.new()
	switch.name = "Switch"
	switch.flag = StringName("puzzle_" + id)
	switch.position = Vector3(0, 1.3, -d + 0.08)
	add_child(switch)

func _slab(color: Color, box: Vector3, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	mesh.material = paint
	m.mesh = mesh
	m.position = at
	add_child(m)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta(&"surface", &"stone")
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box
	shape.shape = solid
	body.add_child(shape)
	m.add_child(body)
