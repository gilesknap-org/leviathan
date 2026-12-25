extends Node
# See steps.gd.

const BEFORE := 4
const AFTER := 90
## Pictures looked at: all near the change, where the fault is, and a few later ones. Fetching one of 4K from the card is slow.
const LOOKED: Array[int] = [-4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 8, 10, 15, 20, 30, 45, 60, 89]

var opt := {levels = "l1_station,l5_engine", out = "", settle = "90"}

func play(args: PackedStringArray) -> int:
	for a in args:
		var kv := a.split("=", true, 1)
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.volatile = true
	SaveFile.path = "user://steps_%d.json" % OS.get_process_id()
	Settings.put(&"quality", 3)
	Settings.put(&"resolution", 0.0)
	# Only this test decides when
	Settings.auto_resolution.set_process(false)
	var bad := 0
	for id: String in opt.levels.split(","):
		await Game.enter_level(StringName(id))
		await _frames(30)
		Story.stop()
		await _frames(30)
		var player: Player = Game.level.player
		player.set_control(false)
		player.view.set_facing(player.view.yaw, deg_to_rad(6.0))
		if opt.has("prove"):
			RenderingServer.environment_set_volumetric_fog_volume_size(128, 96)
			await _steps(id + "_raw", [1, 3, 0])
			await _open(id + "_raw_open", 1.0)
			RenderingServer.environment_set_volumetric_fog_volume_size(Quality.TIERS[3].fog.x, Quality.TIERS[3].fog.y)
		bad += await _steps(id, [1, 3, 5, 2, 0])
		bad += await _open(id + "_open", 0.0)
		for quality: int in [2, 3]:
			await _frames(int(opt.settle))
			bad += await _watch("%s_quality%d" % [id, quality], func() -> void: Settings.put(&"quality", quality), false)
			Settings.auto_resolution.set_process(false)
	SaveFile.erase()
	return bad

func _steps(title: String, steps: Array[int]) -> int:
	var bad := 0
	for to in steps:
		await _frames(int(opt.settle))
		bad += await _watch("%s_to%d" % [title, roundi(AutoResolution.STEPS[to] * 100)], _change.bind(to))
	return bad

## From the mist to air without any, as on the way out of the Engine.
func _open(title: String, sky_affect: float) -> int:
	var camera := get_viewport().get_camera_3d()
	var air: Environment = camera.get_world_3d().environment.duplicate()
	air.volumetric_fog_enabled = false
	Settings.apply_environment(air)
	air.volumetric_fog_sky_affect = maxf(air.volumetric_fog_sky_affect, sky_affect)
	await _frames(int(opt.settle))
	var bad := await _watch(title, func() -> void: camera.environment = air, false)
	camera.environment = null
	return bad

func _change(to: int) -> void:
	Settings.auto_resolution._go(to)
	Settings.auto_resolution.set_process(false)

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _watch(title: String, change: Callable, same := true) -> int:
	var looks: Array[Array] = []
	for i in range(-BEFORE, AFTER):
		if i == 0:
			change.call()
		await RenderingServer.frame_post_draw
		if i not in LOOKED:
			continue
		var image := get_viewport().get_texture().get_image()
		if opt.out:
			image.save_jpg("%s/%s_%02d.jpg" % [opt.out, title, i + BEFORE], 0.93)
		image.convert(Image.FORMAT_RGB8)
		image.resize(48, 27, Image.INTERPOLATE_BILINEAR if image.get_width() < 200 else Image.INTERPOLATE_TRILINEAR)
		looks.append(_look(image))
	var was: Array = looks[BEFORE - 1]
	var brightest := 0.0
	var at := 0
	var line := PackedStringArray()
	for i in range(BEFORE - 1, looks.size()):
		if looks[i][0] > brightest:
			brightest = looks[i][0]
			at = LOOKED[i]
		line.append("%d:%.3f/%.3f" % [LOOKED[i], looks[i][0], _apart(looks[i][1], was[1])])
	print("  %s  picture:brightness/how far from the one before  %s" % [title, "  ".join(line)])
	var bad := 0
	if brightest > maxf(was[0], looks[-1][0]) * 1.25 + 0.01:
		print("FAIL %s: picture %d after the change is %.1f times as bright as before it" % [title, at, brightest / was[0]])
		bad += 1
	var next := _apart(looks[BEFORE][1], was[1])
	if same and next > 0.02:
		print("FAIL %s: the first picture after the change is %.3f away from the last before it" % [title, next])
		bad += 1
	return bad

func _look(image: Image) -> Array:
	var spots := PackedFloat32Array()
	var sum := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var l := image.get_pixel(x, y).get_luminance()
			spots.append(l)
			sum += l
	return [sum / spots.size(), spots]

func _apart(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in a.size():
		sum += absf(a[i] - b[i])
	return sum / a.size()
