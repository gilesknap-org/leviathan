extends Node
# What moves takes its paint along (world/rest_paint.gd). The shaders that lay a pattern over things by where these are in the world are
# told where a moving thing stood at first: every body that travels and every vehicle of the Switchyard has been told, and moving them
# changes nothing about it.

const LAID := ["station.gdshader", "kit.gdshader", "rock.gdshader"]
var bad: Array[String] = []

func run() -> Array[String]:
	for name_: String in LAID:
		var shader: Shader = load("res://world/shaders/" + name_)
		if not "rest_place(VERTEX" in shader.code:
			bad.append("%s lays its pattern by where a thing is now" % name_)
	for two: bool in [false, true]:
		SwitchyardPuzzle.for_two = two
		var yard: SwitchyardPuzzle = load("res://puzzles/switchyard/switchyard.tscn").instantiate()
		add_child(yard)
		await get_tree().process_frame
		for v: Node3D in yard._vehicles + [yard._gate]:
			_told(v, "the yard for %s" % ("two" if two else "one"))
		yard.queue_free()
		await get_tree().process_frame
	SwitchyardPuzzle.for_two = false
	var level: Node = load("res://levels/l2_workings/l2_workings.tscn").instantiate()
	add_child(level)
	for i in 3:
		await get_tree().process_frame
	var bodies := level.find_children("*", "AnimatableBody3D", true, false)
	for body: Node3D in bodies:
		_told(body, "the Workings")
	if bodies.size() < 5:
		bad.append("only %d bodies travel in the Workings" % bodies.size())
	var biscuit: Biscuit = load("res://people/biscuit/biscuit.tscn").instantiate()
	level.add_child(biscuit)
	_told(biscuit._prize, "Biscuit's mouth")
	level.queue_free()
	return bad

func _told(top: Node3D, where: String) -> void:
	var all: Array = top.find_children("*", "MeshInstance3D", true, false)
	all.append(top)
	for m: Node in all:
		if not m is MeshInstance3D or not m.mesh:
			continue
		for i in m.mesh.get_surface_count():
			var paint: Material = m.get_active_material(i)
			if not paint is ShaderMaterial or not paint.shader or not paint.shader.resource_path.get_file() in LAID or paint.get_shader_parameter(&"local_space"):
				continue
			if m.get_instance_shader_parameter(&"rest_turn") == null:
				bad.append("%s: %s slides through its %s" % [where, top.get_path_to(m) if m != top else m.name, paint.resource_path.get_file()])
				break
