extends Node
# Looks over a cutscene frame by frame for what a film shows and a still hides (cut.gd, probe=1): people who jump, slide, float or
# sink; limbs through walls or through somebody else; a camera in the rock or with something in its face. It draws nothing itself.
# One line for each fault, with the time it was at its worst: "PROBE jump tully hand_r 0.42 m at 6.30 s (shot 3)".

const NEAR := 30.0
## Bones that must not be inside anything, and what they hang on.
const LIMBS := ["hand", "foot", "forearm", "shin", "head", "prop"]

var scene: Cutscene
var clock := 0.0
var _was := {}
var _shot := ""
var _found := {}

func look(at: float, delta: float) -> void:
	clock = at
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(scene) or not scene.playing():
		return
	var cut := scene.shot_name() != _shot
	_shot = scene.shot_name()
	var space := camera.get_world_3d().direct_space_state
	_eye(camera, space)
	var people := _people(camera)
	var now := {}
	for who: Dictionary in people:
		var s: Skeleton3D = who.skeleton
		var points := {}
		var lowest := INF
		var sole := Vector3.ZERO
		for i in s.get_bone_count():
			var bone := s.get_bone_name(i)
			var at_: Vector3 = s.global_transform * s.get_bone_global_pose(i).origin
			points[bone] = at_
			if "foot" in bone or "toe" in bone or "sole" in bone:
				if at_.y < lowest:
					lowest = at_.y
					sole = at_
		now[who.id] = points
		_move(who, points, delta, cut)
		if lowest < INF:
			_stand(who, s, sole, space)
		_through(who, s, points, space)
	for i in people.size():
		for j in range(i + 1, people.size()):
			_touch(people[i], people[j], now)
	_was = now

func tell() -> void:
	var lines: Array = _found.values()
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.first < b.first)
	for l: Dictionary in lines:
		print("PROBE %s: worst %.2f at %.2f s, %d frames from %.2f to %.2f s (%s)" % [l.what, l.worst, l.at, l.frames, l.first, l.last, l.shot])
	print("PROBE %d kinds of fault" % lines.size())

func _note(what: String, how_much: float) -> void:
	var key := what + _shot
	if not _found.has(key):
		_found[key] = {what = what, worst = 0.0, at = clock, frames = 0, first = clock, last = clock, shot = _shot}
	var f: Dictionary = _found[key]
	f.frames += 1
	f.last = clock
	if absf(how_much) > absf(f.worst):
		f.worst = how_much
		f.at = clock

func _people(camera: Camera3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Skeleton3D in get_tree().root.find_children("*", "Skeleton3D", true, false):
		if not s.is_visible_in_tree() or s.get_bone_count() < 8 or s.global_position.distance_to(camera.global_position) > NEAR:
			continue
		var middle := s.global_transform * s.get_bone_global_pose(mini(2, s.get_bone_count() - 1)).origin
		if not camera.is_position_in_frustum(middle):
			continue
		var top: Node = s
		while top.get_parent() and not top is Actor and not top is CoopExtra and top.scene_file_path == "":
			top = top.get_parent()
		# Several of a kind bear one name; whom they hang on tells them apart
		out.append({skeleton = s, id = "%s:%s" % [top.get_parent().name, top.scene_file_path.get_file().get_basename() if top.scene_file_path else s.get_parent().name], node = top})
	return out

func _eye(camera: Camera3D, space: PhysicsDirectSpaceState3D) -> void:
	var ball := SphereShape3D.new()
	ball.radius = 0.15
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = camera.global_position
	query.collision_mask = Layers.WORLD
	if space.intersect_shape(query, 1):
		_note("camera touches something solid", 0.15)
	var ahead := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * 0.6, Layers.WORLD)
	var hit := space.intersect_ray(ahead)
	if hit:
		_note("something solid right before the camera", camera.global_position.distance_to(hit.position))

## A jump is a step far longer than the one before it.
func _move(who: Dictionary, points: Dictionary, delta: float, cut: bool) -> void:
	if cut or not _was.has(who.id):
		return
	var before: Dictionary = _was[who.id]
	var most := 0.0
	var which := ""
	for bone: String in points:
		if before.has(bone):
			var step: float = points[bone].distance_to(before[bone])
			if step > most:
				most = step
				which = bone
	var speeds: Dictionary = get_meta(&"speeds", {})
	var usual: float = speeds.get(who.id, 0.0)
	if most > 0.12 and most > usual * 3.0 + 0.05:
		_note("%s jumps (%s), metres in a frame" % [who.id, which], most)
	speeds[who.id] = lerpf(usual, most, 0.4)
	set_meta(&"speeds", speeds)
	# A foot that stands must not travel.
	for bone: String in points:
		if ("foot" in bone or "toe" in bone) and before.has(bone):
			var step: Vector3 = points[bone] - before[bone]
			var low := true
			for other: String in points:
				if ("foot" in other or "toe" in other) and points[other].y < points[bone].y - 0.03:
					low = false
			var speed := Vector2(step.x, step.z).length() / maxf(delta, 0.001)
			if low and absf(step.y) < 0.01 and speed > 0.35:
				_note("%s slides on its foot (%s), m/s" % [who.id, bone], speed)

func _stand(who: Dictionary, s: Skeleton3D, sole: Vector3, space: PhysicsDirectSpaceState3D) -> void:
	var rest := INF
	for i in s.get_bone_count():
		var bone := s.get_bone_name(i)
		if "foot" in bone or "toe" in bone or "sole" in bone:
			rest = minf(rest, s.get_bone_global_rest(i).origin.y)
	rest *= s.global_basis.y.length()
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sole + Vector3.UP * 0.8, sole + Vector3.DOWN * 2.5, Layers.WORLD))
	if not hit:
		_note("%s has nothing under its feet" % who.id, 1.0)
		return
	var gap: float = sole.y - rest - hit.position.y
	if gap > 0.05 or gap < -0.05:
		_note("%s %s, metres" % [who.id, "floats" if gap > 0 else "sinks in"], gap)

func _through(who: Dictionary, s: Skeleton3D, points: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	for i in s.get_bone_count():
		var bone := s.get_bone_name(i)
		if not LIMBS.any(func(l: String) -> bool: return l in bone) or s.get_bone_parent(i) < 0:
			continue
		var from: Vector3 = points[s.get_bone_name(s.get_bone_parent(i))]
		var to: Vector3 = points[bone]
		if from.distance_to(to) < 0.02:
			continue
		var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
		if space.intersect_ray(query):
			_note("%s goes through something solid (%s)" % [who.id, bone], from.distance_to(to))

func _touch(a: Dictionary, b: Dictionary, now: Dictionary) -> void:
	var least := INF
	var which := ""
	for one: String in now[a.id]:
		for two: String in now[b.id]:
			var gap: float = now[a.id][one].distance_to(now[b.id][two])
			if gap < least:
				least = gap
				which = "%s and %s" % [one, two]
	if least < 0.10:
		_note("%s and %s in each other (%s)" % [a.id, b.id, which], 0.10 - least)
