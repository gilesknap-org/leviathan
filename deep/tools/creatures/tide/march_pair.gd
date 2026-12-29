extends Node
# The canteen walk from the shared film stage. At 30 fps the mark is
# 141 video frames after the start cue. Both groups share the same pose.
var level: Level
var player: Player
var crowd: Array[Enemy] = []
const START := Vector3(1.9, 0.08, -27.2)
const TARGET := Vector3(1.9, 1.15, -32.2)
const MARKS := [
	["1", Vector3(1.75, 0.04, -32.2), 1.3],
	["6", Vector3(2.6, 0.04, -33.3), 1.85],
	["9", Vector3(1.0, 0.04, -34.3), 2.3],
]

func run() -> void:
	var args := OS.get_cmdline_user_args()
	Settings.volatile = true
	SaveFile.path = "user://tide_walk_test.json"
	Settings.put(&"quality", 2)
	Settings.put(&"resolution", 1.0)
	Settings.put(&"subtitles", false)
	seed(127)
	level = load("res://levels/l1_station/l1_station.tscn").instantiate()
	level.intro_cutscene = &""
	Game.level_id = &"l1_station"
	Game.loadout = Loadout.from_dict(level.test_loadout)
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	await level.began
	for zone: Node in level.find_children("*", "EncounterZone", true, false):
		zone.trigger = EncounterZone.Trigger.MANUAL
	Quality.set_tier(Quality.HIGH, get_tree())
	player = level.player
	player.invulnerable = true
	player.view.lamp_on = true
	level.hud.hide()
	Game.loadout.weapons.assign([&"spanner", &"rivet_gun", &"breacher"])
	Game.loadout.loaded = {rivet_gun = 16, breacher = 6}
	Game.loadout.reserve.rivets = 200
	Game.loadout.reserve.shells = 60
	player.arsenal.select(&"rivet_gun")
	player.place(Transform3D(Basis.IDENTITY, START))
	var facing := _to(TARGET)
	player.view.set_facing(facing.x, facing.y)
	player.reset_physics_interpolation()
	for i in 90:
		await get_tree().physics_frame
	seed(5)
	player.arsenal.gun._rng.seed = 5
	player.view.hands.hide()
	for mark in MARKS:
		var e: Enemy = load("res://enemies/host.tscn").instantiate()
		e.model.look = e.model.Looks.named(&"host", mark[0])
		e.position = mark[1]
		var way: Vector3 = player.global_position - e.position
		e.rotation.y = atan2(-way.x, -way.z)
		level.add_child(e)
		e.alert(player.global_position, false)
		crowd.append(e)
	for e in crowd:
		e.set_physics_process(false)
		e.agent.avoidance_enabled = false
	var began := Engine.get_physics_frames()
	var mark_time := float(args[2]) if args.size() > 2 else 4.7
	assert(mark_time > 0.0 and mark_time <= 7.7)
	print("SHOT ", Engine.get_process_frames())
	while true:
		await get_tree().physics_frame
		var t := (Engine.get_physics_frames() - began) / 60.0
		_march(t, facing)
		if t >= mark_time:
			break
	await get_tree().process_frame
	await record_pair(args[1])
	level.queue_free()
	await get_tree().process_frame

func _to(point: Vector3) -> Vector2:
	var way := point - (player.global_position + Vector3.UP * 1.62)
	return Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))

func _march(t: float, facing: Vector2) -> void:
	for i in crowd.size():
		var e: Enemy = crowd[i]
		var way := (player.global_position - e.global_position) * Vector3(1, 0, 1)
		var left: float = absf(way.z) - MARKS[i][2]
		var pace: float = clampf(left / 0.5, 0.0, 1.0)
		e.global_position.z += pace / 60.0
		e.rotation.y = atan2(-way.x * clampf(1.5 - left, 0.0, 1.0), -way.z)
		e.model.move(pace, 1.0 / 60.0)
	var k := smoothstep(4.0, 6.0, t)
	player.view.set_facing(facing.x + 0.02 * k, facing.y + 0.03 * k)

func record_pair(dest:String) -> void:
	DirAccess.make_dir_recursive_absolute(dest)
	# Keep the rendered pose for both plates. The donor has its own skin
	# binds. Wait for the skeleton update before asking for the old plate.
	level.process_mode=Node.PROCESS_MODE_DISABLED
	for kind in ["fitted","original"]:
		if kind=="original":
			for actor:Enemy in crowd:
				var original:Node3D=load("res://tide_donors/host.glb").instantiate()
				actor.model.add_child(original)
				var sk:Skeleton3D=original.find_children("*","Skeleton3D",true,false)[0]
				var source:=actor.model.skeleton
				sk.global_transform=source.global_transform
				for bone in sk.get_bone_count():
					var other:=source.find_bone(sk.get_bone_name(bone))
					assert(other>=0)
					sk.set_bone_pose(bone,source.get_bone_pose(other))
				source.hide()
				sk.force_update_all_bone_transforms()
			await get_tree().process_frame
			await get_tree().process_frame
		for i in 15:
			RenderingServer.force_draw(false,1./60.)
		var im:=get_tree().root.get_texture().get_image()
		assert(im.get_size()==Vector2i(1920,1080))
		assert(im.save_jpg(dest.path_join(kind+".jpg"),.99)==OK)
		print("MARCH ",kind," ",player.view.camera.global_position," ",crowd[0].global_position)
