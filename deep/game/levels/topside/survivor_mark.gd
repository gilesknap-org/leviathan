class_name SurvivorMark extends Node3D
# A place on the beach for one of Kettle's people. Loads res://people/<id>.tscn when it exists; until then somebody of about
# the right size stands in, and says the same lines.

## olwen, kit, lamb, dobbs or anselm
@export var who := &"olwen"
## stand, sit or lean: for the stand-in only.
@export var pose := "stand"
@export var coat := Color("8a4a3a")
@export var hair := Color("3a2a22")

signal talked

var _talk: Interactable
var _body: Node3D
var _said: Array[int] = []
var _busy := false
var _time := randf() * 9.0

func _ready() -> void:
	for path: String in ["res://people/%s.tscn" % who, "res://people/%s/%s.tscn" % [who, who]]:
		if ResourceLoader.exists(path):
			var person: Node3D = (load(path) as PackedScene).instantiate()
			for key: String in ["place", "chatter", "where"]:
				if key in person:
					person.set(key, &"camp")
			add_child(person)
			Lips.give(person, who)
			for n in person.find_children("*", "Interactable", true, false):
				(n as Interactable).used.connect(func(_p: Player) -> void: talked.emit())
			return
	_stand_in()
	_talk = Interactable.new()
	_talk.name = "Talk"
	_talk.verb = "Talk to %s" % String(who).capitalize()
	_talk.position.y = 1.35 if pose != "sit" else 0.95
	_talk.used.connect(_on_talk)
	add_child(_talk)

func _on_talk(_p: Player) -> void:
	if _busy:
		return
	var entries := _what_to_say()
	if entries.is_empty():
		_nod()
		talked.emit()
		return
	_busy = true
	_talk.enabled = false
	for entry: Dictionary in entries:
		await Story.say_line(entry)
	if entries[-1].get("id", "") == "msr_23" and Game.has_method(&"measure"):
		Game.call(&"measure", &"island")
		Game.call(&"measure", &"biscuit")
	_busy = false
	_talk.enabled = true
	talked.emit()

## The next thing not yet said. What is about Biscuit waits until there is one.
func _what_to_say() -> Array:
	var chatter: Dictionary = Story.script_data.get("chatter", {})
	var sets: Array = chatter.get(String(who), {}).get("camp", [])
	# Mr Lamb measures everybody. Biscuit's turn comes when the rest is said, or at once if Biscuit is standing there
	if who == &"lamb" and Game.flag(&"topside_biscuit"):
		var last := sets.size()
		sets = sets + chatter.get("measure", {}).get("camp", [])
		if sets.size() > last and last not in _said and _biscuit_is_here():
			_said.append(last)
			return sets[last]
	for i in sets.size():
		var about := " ".join((sets[i] as Array).map(func(e: Dictionary) -> String: return e.text))
		if i in _said or ((about.contains("Biscuit") or about.contains("little one")) and not Game.flag(&"topside_biscuit")):
			continue
		_said.append(i)
		return sets[i]
	return []

func _biscuit_is_here() -> bool:
	return get_tree().get_nodes_in_group(&"biscuit").any(func(b: Node3D) -> bool: return b.global_position.distance_to(global_position) < 4.0)

func _nod() -> void:
	var t := create_tween()
	t.tween_property(_body, "rotation:x", -0.12, 0.25)
	t.tween_property(_body, "rotation:x", 0.0, 0.35)

func _process(delta: float) -> void:
	_time += delta
	if not _body:
		return
	_body.scale.y = 1.0 + sin(_time * 1.5) * 0.008
	var cam := get_viewport().get_camera_3d()
	var head: Node3D = _body.get_node("Head")
	if cam and cam.global_position.distance_to(global_position) < 6.0:
		var to := to_local(cam.global_position)
		head.rotation.y = lerp_angle(head.rotation.y, clampf(atan2(-to.x, -to.z), -1.1, 1.1), 4.0 * delta)
	else:
		head.rotation.y = lerp_angle(head.rotation.y, sin(_time * 0.3) * 0.4, 1.5 * delta)

## A coat, a hat and a scarf with somebody in them.
func _stand_in() -> void:
	_body = Node3D.new()
	add_child(_body)
	var low := 0.48 if pose == "sit" else 0.0
	var paint := func(c: Color) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		return m
	var skin := Color("c99a7c")
	var put := func(mesh: Mesh, at: Vector3, turn: Vector3, c: Color, to: Node3D) -> void:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.position = at
		m.rotation = turn
		m.material_override = paint.call(c)
		to.add_child(m)
	var limb := func(r0: float, r1: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = r1
		c.bottom_radius = r0
		c.height = h
		c.radial_segments = 14
		return c
	var ball := func(r: float, h: float) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = h
		s.radial_segments = 18
		s.rings = 9
		return s
	put.call(limb.call(0.25, 0.17, 0.82), Vector3(0, 1.02 - low, 0), Vector3.ZERO, coat, _body)
	put.call(ball.call(0.2, 0.26), Vector3(0, 1.42 - low, 0), Vector3.ZERO, coat, _body)
	for s: float in [-1.0, 1.0]:
		if pose == "sit":
			put.call(limb.call(0.08, 0.085, 0.46), Vector3(0.1 * s, 0.50, -0.24), Vector3(PI / 2.0, 0, 0), Color("2f3338"), _body)
			put.call(limb.call(0.075, 0.075, 0.46), Vector3(0.1 * s, 0.24, -0.46), Vector3.ZERO, Color("2f3338"), _body)
			put.call(limb.call(0.05, 0.065, 0.5), Vector3(0.2 * s, 0.76, -0.18), Vector3(0.9, 0, 0.25 * s), coat, _body)
			put.call(ball.call(0.05, 0.1), Vector3(0.1 * s, 0.64, -0.4), Vector3.ZERO, skin, _body)
		else:
			put.call(limb.call(0.07, 0.09, 0.66), Vector3(0.1 * s, 0.33, 0), Vector3.ZERO, Color("2f3338"), _body)
			put.call(limb.call(0.05, 0.07, 0.62), Vector3(0.26 * s, 1.12, -0.03), Vector3(0.12, 0, 0.12 * s), coat, _body)
			put.call(ball.call(0.05, 0.1), Vector3(0.3 * s, 0.8, -0.06), Vector3.ZERO, skin, _body)
		put.call(ball.call(0.09, 0.12), Vector3(0.1 * s, 0.05, -0.04 - low * 0.95), Vector3.ZERO, Color("20201f"), _body)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.63 - low, 0)
	_body.add_child(head)
	put.call(ball.call(0.115, 0.27), Vector3.ZERO, Vector3.ZERO, skin, head)
	put.call(ball.call(0.13, 0.24), Vector3(0, 0.05, 0.025), Vector3.ZERO, hair, head)
	put.call(ball.call(0.018, 0.04), Vector3(0, -0.01, -0.12), Vector3.ZERO, skin, head)
	put.call(ball.call(0.14, 0.13), Vector3(0, -0.19, 0), Vector3.ZERO, coat.lerp(Color("e8d8b0"), 0.6), head)
	for s: float in [-1.0, 1.0]:
		put.call(ball.call(0.014, 0.028), Vector3(0.042 * s, 0.02, -0.108), Vector3.ZERO, Color("15120f"), head)
	if pose == "lean":
		_body.rotation.z = 0.16
