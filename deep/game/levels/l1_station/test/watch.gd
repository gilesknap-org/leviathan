extends Node
# Watches a walk through the player's own eyes: a picture and a GPU time every `every` seconds, by default only in fights.
#   SIZE=2560x1440 run.sh render --fixed-fps 60 --script .../playthrough.gd -- calm=1 from=17 to=20 film=/tmp/fight [every=0.7] [tier=2] [most=40] [always=1]
# A slow frame is timed again while it stands still: if it was only somebody else using the card, the second time is short. The better one counts.
# The time is the median of 15 frames drawn while the game stands still, so the card keeps its clock (see bench.gd).

var folder := ""
var every := 0.7
var always := false
var most := 9999
var _wait := 0.0
var _count := 0
var _times: Array[float] = []

func begin(opt: Dictionary) -> void:
	folder = opt.film
	every = float(opt.get("every", "0.7"))
	always = opt.has("always")
	most = int(opt.get("most", "9999"))
	DirAccess.make_dir_recursive_absolute(folder)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Quality.set_tier(int(opt.get("tier", "2")), get_tree())
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not (always or Game.in_combat()) or Story.in_cutscene:
		return
	_wait = every
	await RenderingServer.frame_post_draw
	var gpu := _time()
	var first := gpu
	for again in 4:
		if gpu > 9.0:
			OS.delay_msec(120)
			gpu = minf(gpu, _time())
	_times.append(gpu)
	var picture := get_viewport().get_texture().get_image()
	picture.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	picture.save_jpg("%s/%03d.jpg" % [folder, _count], 0.88)
	var foes := get_tree().get_nodes_in_group(&"enemy").filter(func(e: Enemy) -> bool: return e.alive)
	var player := Game.level.player as Player
	print("WATCH %03d  gpu %5.2f ms (first %5.2f)  at %s  %d enemies, nearest %.1f m, %d projectiles" % [_count, gpu, first, player.global_position.snapped(Vector3.ONE * 0.1), foes.size(),
		foes.map(func(e: Enemy) -> float: return e.global_position.distance_to(player.global_position)).reduce(func(a: float, b: float) -> float: return minf(a, b), 99.0), get_tree().get_nodes_in_group(&"projectile").size()])
	_count += 1
	if _count >= most:
		get_tree().quit()

func _time() -> float:
	var view := get_viewport().get_viewport_rid()
	var all: Array[float] = []
	for i in 25:
		RenderingServer.force_draw(false, 0.0)
		if i >= 10:
			all.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
	all.sort()
	return all[7]

func _exit_tree() -> void:
	if _times:
		var sorted := _times.duplicate()
		sorted.sort()
		print("WATCH %d frames, median %.2f ms, 95th %.2f ms, worst %.2f ms" % [sorted.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], sorted[-1]])
