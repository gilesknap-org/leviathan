class_name Warmup
# Draws everything a level can throw at you once, tiny, while the screen is still black, so the
# first shot and the first monster do not stall on loading and shader work.

const Looks := preload("res://enemies/creature_looks.gd")
const TornPart := preload("res://enemies/torn_part.gd")
const LivingMaterial := preload("res://enemies/living_material.gd")

## What comes in later and is asked for by a level's own script.
const LATER := {
	&"topside": ["res://people/biscuit/biscuit.tscn", BiscuitModel.REAL], &"garden": ["res://people/biscuit/biscuit.tscn", BiscuitModel.REAL],
	&"l4_fever": ["res://people/biscuit/biscuit.tscn", BiscuitModel.REAL],
}

## Kept so that a model is not dropped and read again between waves.
static var _held: Array[Resource] = []

static func run(level: Level) -> void:
	_held.clear()
	if DisplayServer.get_name() == "headless" or not is_instance_valid(level):
		return
	var tree := level.get_tree()
	var camera := level.get_viewport().get_camera_3d()
	if not camera:
		return
	var shown: Array[Node] = []
	for id in _cast(level):
		_hold("res://enemies/%s.tscn" % id)
		var model := _hold("res://models/creatures/%s.glb" % id) as PackedScene
		for costume in Looks.costumes(id, level.level_id):
			_measure((_hold(costume) as PackedScene).instantiate())
		if model:
			var body: Node3D = Looks.actor(id, Looks.usual(id, level.level_id))
			LivingMaterial.paint(body)
			_measure(body, false)
			body.scale = Vector3.ONE * 0.01
			camera.add_child(body)
			body.position = Vector3(0, 0, -2)
			shown.append(body)
		await tree.process_frame
	for kind: StringName in [&"collar", &"shell"]:
		var case := MeshInstance3D.new()
		case.mesh = Fx.case(kind)
		camera.add_child(case)
		case.position = Vector3(0, 0, -2)
		shown.append(case)
	if level.player:
		await level.player.arsenal.hands.warm()
	Fx.warm(camera.global_transform * Vector3(0, 0, -2))
	var acid := AcidPool.new()
	acid.radius = 0.01
	acid.monitoring = false
	camera.add_child(acid)
	# Only now: coming into the tree switches it on
	acid.set_physics_process(false)
	acid.position = Vector3(0, 0, -2)
	shown.append(acid)
	# The first mirror drawn in a run of the game has the engine make the shaders of all there is once more: a tenth of a second.
	if level.find_children("*", "ReflectionProbe", true, false):
		var mirror := ReflectionProbe.new()
		mirror.size = Vector3.ONE * 0.1
		mirror.cull_mask = 0
		camera.add_child(mirror)
		mirror.position = Vector3(0, 0, -2)
		shown.append(mirror)
	for i in 3:
		await tree.process_frame
	Fx.warmed()
	for node in shown:
		if is_instance_valid(node):
			node.queue_free()
	_fetch(level)

static func _measure(figure: Node, over := true) -> void:
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.mesh:
			TornPart.measure(mesh.mesh)
	if over:
		figure.free()

## Read the people and things of the cutscenes, and what else comes later, one after another while the game goes on.
static func _fetch(level: Level) -> void:
	var paths: Array = LATER.get(level.level_id, []).duplicate()
	for script: GDScript in Story.cutscene_scripts():
		while script:
			for value: Variant in script.get_script_constant_map().values():
				if value is String and String(value).get_extension() in ["glb", "tscn", "res"] and value not in paths and ResourceLoader.exists(value):
					paths.append(value)
			script = script.get_base_script()
	var tree := level.get_tree()
	for path: String in paths:
		if ResourceLoader.load_threaded_request(path) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		var res := ResourceLoader.load_threaded_get(path)
		if not is_instance_valid(level) or Game.level != level:
			return
		_held.append(res)

static func _hold(path: String) -> Resource:
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	_held.append(res)
	return res

## Every kind of enemy the level's encounters name.
static func _cast(level: Level) -> Array[StringName]:
	var ids: Array[StringName] = []
	for node: Node in level.get_tree().get_nodes_in_group(&"encounter"):
		var zone := node as EncounterZone
		if zone and not zone.done:
			for wave in zone.waves:
				for id in EncounterZone.parse(wave):
					if id not in ids:
						ids.append(id)
	# Hosts and bosses let these out.
	if ids and &"skitter" not in ids:
		ids.append(&"skitter")
	return ids
