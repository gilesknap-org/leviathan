extends SceneTree
# Draw the outlines for the height register from the models: run.sh render --script res://tests/silhouettes.gd
# Run again when a model changes, then import.

const TALL := 360
const SOURCES := {
	tully = ["res://models/gear/tully.glb", 25.0], skitter = ["res://models/creatures/skitter.glb", 60.0], stalker = ["res://models/creatures/stalker.glb", 80.0],
	spitter = ["res://models/creatures/spitter.glb", 70.0], host = ["res://models/creatures/host.glb", 20.0], warden = ["res://models/creatures/warden.glb", 65.0],
	foreman = ["res://models/creatures/foreman.glb", 15.0], brood = ["res://models/creatures/brood.glb", 25.0],
	biscuit = ["res://models/people/biscuit.glb", 65.0], olwen = ["res://models/people/olwen.glb", 15.0], kit = ["res://models/people/kit.glb", 15.0],
	lamb = ["res://models/people/lamb.glb", 15.0], dobbs = ["res://models/people/dobbs.glb", 15.0], anselm = ["res://models/people/anselm.glb", 15.0],
	iri = ["res://models/people/vance.glb", 15.0],
}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i(2048, 2048)
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.far = 200.0
	stage.add_child(eye)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	for id: String in SOURCES:
		if not ResourceLoader.exists(SOURCES[id][0]):
			continue
		var model: Node3D = (load(SOURCES[id][0]) as PackedScene).instantiate()
		stage.add_child(model)
		var tall := 0.0
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = white
			tall = maxf(tall, mesh.get_aabb().get_longest_axis_size())
		for p: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			if p.has_animation(&"idle"):
				p.play(&"idle")
				p.seek(0.0, true)
				p.pause()
		eye.size = tall * 2.4
		eye.position = Basis(Vector3.UP, deg_to_rad(180.0 - float(SOURCES[id][1]))) * Vector3(0, 0, 60) + Vector3.UP * tall * 0.6
		eye.rotation.y = deg_to_rad(180.0 - float(SOURCES[id][1]))
		for i in 6:
			await process_frame
		var shot := stage.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot = shot.get_region(shot.get_used_rect())
		shot.resize(maxi(1, roundi(shot.get_width() * TALL / float(shot.get_height()))), TALL, Image.INTERPOLATE_LANCZOS)
		shot.save_png("res://ui/heights/%s.png" % id)
		print("%s %dx%d" % [id, shot.get_width(), TALL])
		model.free()
	quit()
