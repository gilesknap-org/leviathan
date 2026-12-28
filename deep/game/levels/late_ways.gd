class_name LateWays
# The ways between Topside, the Fever, the Garden and the Engine. Each of these levels calls join() before it is ready, which puts in
# its doors back and the places to stand at, and says where its end leads when it is come back to.

## In each level, for the level at the other end: where one stands who comes from there, and which way (degrees), clear of whatever
## leads out again.
const STOPS := {
	&"topside": {&"l4_fever": [Vector3(0.9, 45.1, 17.6), -90.0]},
	&"l4_fever": {&"topside": [Vector3(-13, 25.1, 126.6), -11.0], &"garden": [Vector3(11, -6.45, -231.3), 112.0]},
	&"garden": {&"l4_fever": [Vector3(0.9, 0.4, 9.5), 0.0], &"l5_engine": [Vector3(2, -4.9, -304), 180.0]},
	&"l5_engine": {&"garden": [Vector3(-2.5, 24.15, 79.5), -4.0]},
}
const ONWARD := {&"topside": &"l4_fever", &"l4_fever": &"garden", &"garden": &"l5_engine"}
## What to look at to go back.
const DOORS := {
	&"l4_fever": Vector3(-13, 26.9, 124.3),
	&"garden": Vector3(1.3, 1.7, 12.7),
	&"l5_engine": Vector3(-2.4, 25.8, 85.0),
}
const EXITS := {&"topside": "Blowhole", &"l4_fever": "TheEnd", &"garden": "Leave"}

static func join(level: Level) -> void:
	var here := level.level_id
	for there: StringName in STOPS[here]:
		var stop := Checkpoint.new()
		stop.name = _stop(there)
		# Only the doors make use of it: nothing is saved by standing there, which is where the story arrives too
		stop.size = Vector3.ONE * 0.1
		stop.ready.connect(stop.set_physics_process.bind(false))
		stop.position = STOPS[here][there][0]
		stop.rotation_degrees.y = STOPS[here][there][1]
		level.add_child(stop)
	if ONWARD.has(here):
		level.onward = [ONWARD[here], _stop(here), _stop(ONWARD[here])]
		if Game.looking:
			var mark := ObjectiveMarker.new()
			mark.leads_to = ONWARD[here]
			level.find_child(EXITS[here], true, false).add_child(mark)
	if DOORS.has(here):
		var door := WayBack.new()
		door.name = "Back"
		door.to = ONWARD.find_key(here)
		door.arrive = _stop(here)
		door.stop = _stop(door.to)
		door.bare = true
		door.sound = &"membrane"
		door.extra_reach = 0.8
		door.position = DOORS[here]
		if here == &"l4_fever":
			door.sound = &""
			door.add_child(_rope())
		elif here == &"l5_engine":
			door.until_flag = &"l5_answered"
			_ring(level)
		level.add_child(door)

static func _stop(there: StringName) -> String:
	return "At_" + String(there)

## The rope that goes on up, out of sight.
static func _rope() -> Node3D:
	var line := MeshInstance3D.new()
	line.name = "WayUp"
	var m := CylinderMesh.new()
	m.top_radius = 0.035
	m.bottom_radius = 0.035
	m.height = 22.0
	line.mesh = m
	line.material_override = WorldMaterials.find("rope")
	line.position.y = 9.6
	return line

## What has closed behind whoever came in from the Garden.
static func _ring(level: Level) -> void:
	var ring := FeverValve.new()
	ring.name = "Behind"
	ring.radius = 2.6
	ring.position = Vector3(-2.4, 26.0, 85.6)
	level.add_child(ring)
