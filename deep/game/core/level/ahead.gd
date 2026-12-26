class_name Ahead
# Gets ready what a level is made of before it comes into the tree, a little in each picture. Otherwise the engine does it all in the one
# picture in which the level comes in, and the loading screen stands still for it.

## Milliseconds of a picture to spend.
const SHARE := 40.0
const EFFECTS: Array[StringName] = [&"sdfgi_enabled", &"volumetric_fog_enabled", &"ssr_enabled", &"ssao_enabled", &"ssil_enabled", &"glow_enabled"]

static var _woken := false

## Once in a run: has bounced light and the rest of an environment drawn in a small view that nobody sees. When one first comes on, the
## engine makes all the shaders it has anew, and before the first level that is only a few.
static func wake(under: Node) -> void:
	if _woken or DisplayServer.get_name() == "headless":
		return
	_woken = true
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.environment = Environment.new()
	for effect: StringName in EFFECTS:
		camera.environment.set(effect, true)
	Settings.apply_environment(camera.environment)
	view.add_child(camera)
	var thing := MeshInstance3D.new()
	thing.mesh = BoxMesh.new()
	thing.position.z = -3.0
	view.add_child(thing)
	under.add_child(view)
	for i in 3:
		await under.get_tree().process_frame
	view.queue_free()

static func prepare(level: Node, needs: Array[Resource], under: Node) -> void:
	var tree := under.get_tree()
	var from := Time.get_ticks_msec()
	# Large collision shapes are worked out when a body with them is first put in a space. Any space will do.
	var space := PhysicsServer3D.space_create()
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, space)
	var had := {}
	for node: CollisionShape3D in level.find_children("*", "CollisionShape3D", true, false):
		if node.shape is ConcavePolygonShape3D and not had.has(node.shape):
			had[node.shape] = true
			PhysicsServer3D.body_add_shape(body, node.shape.get_rid())
			PhysicsServer3D.body_clear_shapes(body)
			if Time.get_ticks_msec() - from > SHARE:
				await tree.process_frame
				from = Time.get_ticks_msec()
	PhysicsServer3D.free_rid(body)
	PhysicsServer3D.free_rid(space)
	# A shader is made when it is first asked after
	var things: Array[Resource] = []
	for need in needs:
		if need is Shader or need is Material:
			things.append(need)
		things.append_array(need.get_meta(&"paints", []))
	for thing in things:
		thing.get_rid()
		if Time.get_ticks_msec() - from > SHARE:
			await tree.process_frame
			from = Time.get_ticks_msec()
