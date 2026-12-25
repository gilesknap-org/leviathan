extends SceneTree
# What a level asks of the graphics card, seen from where a player can stand:
#   run.sh render --script res://levels/garden/test/cost.gd -- <level> [step=16] [top=3] [parts=1] [near=x,z,r] [at=x,y,z,yaw;...]
# Looks four ways from points spread over the walkable ground and prints the dearest: draw calls, triangles, and the lights in view
# (all, and with shadows). parts=1 also hides one thing after another at each of them. Draw calls are the same on any machine.

var level: Node
var cam := Camera3D.new()

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var opt := {step = "16", top = "3", parts = "0"}
	for a in args.slice(1):
		opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	root.get_node("Settings").volatile = true
	level = (load("res://levels/%s/%s.tscn" % [args[0], args[0]]) as PackedScene).instantiate()
	if "viewing" in level:
		level.set("viewing", true)
	level.set("intro_cutscene", &"")
	root.add_child(level)
	current_scene = level
	Quality.set_tier(int(opt.get("tier", "2")), self)
	for layer: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	cam.far = 900.0
	cam.fov = 75.0
	root.add_child(cam)
	cam.make_current()
	for i in 40:
		await process_frame
	if opt.has("at"):                      # only these, to see what a change has brought
		for text: String in String(opt.at).split(";"):
			var n := text.split_floats(",")
			await _tell(Vector3(n[0], n[1], n[2]), n[3], opt.parts == "1")
		quit()
		return
	var points := _points(float(opt.step), opt.get("near", ""))
	print("COST %s: %d places" % [args[0], points.size()])
	var seen: Array[Dictionary] = []
	# The sweep goes without what costs no draw calls of its own; the dearest places are counted with everything on.
	var env: Environment = WorldFx.current.environment.environment if WorldFx.current else root.world_3d.environment
	var full := {}
	for k: StringName in [&"volumetric_fog_enabled", &"sdfgi_enabled", &"ssao_enabled", &"ssil_enabled", &"glow_enabled", &"ssr_enabled"]:
		full[k] = env.get(k)
		env.set(k, false)
	for at in points:
		for k in 4:
			await _look(at, k * 90.0, 2)
			seen.append(_count(at, k * 90.0))
	seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.draws > b.draws)
	print("COST median %d draws, a tenth above %d" % [seen[seen.size() / 2].draws, seen[seen.size() / 10].draws])
	for k: StringName in full:
		env.set(k, full[k])
	var told: Array[Vector3] = []
	for s in seen:
		if told.any(func(t: Vector3) -> bool: return t.distance_to(s.at) < 20.0):
			continue
		told.append(s.at)
		await _tell(s.at, s.yaw, opt.parts == "1")
		if told.size() >= int(opt.top):
			break
	quit()

func _tell(at: Vector3, yaw: float, parts: bool) -> void:
	await _look(at, yaw, 24)
	var s := _count(at, yaw)
	print("COST at %s looking %3.0f: %4d draws, %7d tris, %3d lights in view, %d with shadows" % [at.snapped(Vector3.ONE * 0.1), yaw, s.draws, s.tris, s.lights, s.shadows])
	if parts:
		await _parts(s)

func _points(gap: float, near: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var around := near.split_floats(",") if near else PackedFloat64Array()
	for region: NavigationRegion3D in level.find_children("*", "NavigationRegion3D", true, false):
		var mesh := region.navigation_mesh
		if not mesh:
			continue
		var verts := mesh.get_vertices()
		for i in mesh.get_polygon_count():
			var middle := Vector3.ZERO
			var poly := mesh.get_polygon(i)
			for v in poly:
				middle += verts[v] / poly.size()
			middle = region.global_transform * middle + Vector3.UP * 1.65
			if around and Vector2(middle.x - around[0], middle.z - around[1]).length() > around[2]:
				continue
			if not out.any(func(o: Vector3) -> bool: return o.distance_to(middle) < gap):
				out.append(middle)
	return out

func _look(at: Vector3, yaw: float, frames: int) -> void:
	cam.position = at
	cam.rotation = Vector3(0, deg_to_rad(yaw), 0)
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw

func _draws() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

func _count(at: Vector3, yaw: float) -> Dictionary:
	var lights := 0
	var shadows := 0
	var planes := cam.get_frustum()
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if not l.is_visible_in_tree() or l.light_energy < 0.01 or l is DirectionalLight3D:
			continue
		var reach: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		if l.distance_fade_enabled and l.global_position.distance_to(at) > l.distance_fade_begin + l.distance_fade_length:
			continue
		if planes.any(func(p: Plane) -> bool: return p.distance_to(l.global_position) > reach):
			continue
		lights += 1
		shadows += int(l.shadow_enabled)
	return {at = at, yaw = yaw, draws = _draws(), tris = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), lights = lights, shadows = shadows}

## Draw calls each sort of thing is answerable for.
func _parts(s: Dictionary) -> void:
	var all := _draws()
	var parts := {}
	for l: Light3D in root.find_children("*", "Light3D", true, false):
		if l.shadow_enabled:
			parts.get_or_add("shadows", []).append(l)
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var top: Node = g
		while top.get_parent() != level and top.get_parent() != root:
			top = top.get_parent()
		var id := String(top.name) if top != g else String(g.name).rstrip("0123456789_")
		if top.get_child_count() > 0 and top != g:
			var below: Node = g
			while below.get_parent() != top:
				below = below.get_parent()
			var stem := String(below.name).get_slice("_", 0).rstrip("0123456789").trim_prefix("@")
			id += "/" + (stem if not below.get_script() else String(below.get_script().get_global_name()))
		parts.get_or_add(id, []).append(g)
	var told: Array = []
	for id: String in parts:
		var was := {}
		for n: Node3D in parts[id]:
			if n is Light3D:
				was[n] = true
				n.shadow_enabled = false
			else:
				was[n] = n.layers
				n.layers = 0
		await _look(s.at, s.yaw, 3)
		var less := all - _draws()
		for n: Node3D in was:
			if n is Light3D:
				n.shadow_enabled = true
			else:
				n.layers = was[n]
		if less > 4:
			told.append([less, id, parts[id].size()])
	told.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for t: Array in told.slice(0, 16):
		print("       %4d  %s (%d of them)" % [t[0], t[1], t[2]])
