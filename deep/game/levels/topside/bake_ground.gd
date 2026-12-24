extends SceneTree
# After a rock build: measures the real ground, bumps and all, into ground.res, which the grass, the sea and the breathing
# shaders read. Then joins it with what land.py painted (masks.png).
#   deep/tools/run.sh headless --script res://levels/topside/bake_ground.gd

const HERE := "res://levels/topside/"
const WIDE := 521
const LONG := 681

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child((load(HERE + "rock.scn") as PackedScene).instantiate())
	for i in 3:
		await physics_frame
	var space := root.get_world_3d().direct_space_state
	var high := Image.create_empty(WIDE, LONG, false, Image.FORMAT_RF)
	var paint := Image.load_from_file(ProjectSettings.globalize_path(HERE + "masks.png"))
	paint.convert(Image.FORMAT_RGBA8)
	for j in LONG:
		for i in WIDE:
			var at := Vector3(-130.0 + i * 0.5, 90.0, -170.0 + j * 0.5)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, Vector3(at.x, -30.0, at.z), 1))
			high.set_pixel(i, j, Color(hit.position.y if hit else -25.0, 0, 0))
			# No blades out of rock too steep to hold them
			var c := paint.get_pixel(i, j)
			c.r *= smoothstep(0.58, 0.76, hit.normal.y) if hit else 0.0
			paint.set_pixel(i, j, c)
	for pair: Array in [[high, "ground_h.res"], [paint, "ground_m.res"]]:
		ResourceSaver.save(ImageTexture.create_from_image(pair[0]), HERE + pair[1], ResourceSaver.FLAG_COMPRESS)
	print("ground measured")
	quit()
