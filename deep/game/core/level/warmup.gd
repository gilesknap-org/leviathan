class_name Warmup
# Draws everything a level can throw at you once, tiny, while the screen is still black, so the
# first shot and the first monster do not stall on loading and shader work.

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
		if model:
			var body: Node3D = model.instantiate()
			body.scale = Vector3.ONE * 0.01
			camera.add_child(body)
			body.position = Vector3(0, 0, -2)
			shown.append(body)
		await tree.process_frame
	if level.player:
		await level.player.arsenal.hands.warm()
	Fx.warm(camera.global_transform * Vector3(0, 0, -2))
	for i in 3:
		await tree.process_frame
	Fx.warmed()
	for node in shown:
		if is_instance_valid(node):
			node.queue_free()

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
			for wave in zone.waves + zone.nightmare_waves:
				for id in EncounterZone.parse(wave):
					if id not in ids:
						ids.append(id)
	# Hosts and bosses let these out.
	if ids and &"skitter" not in ids:
		ids.append(&"skitter")
	return ids
