extends Level
# The Cisterns. The tide, the swim and everything that answers them live in their own scripts here;
# this one joins them up.

const HERE := "res://levels/l3_cisterns/"

## Command line only, for looking at the level: tide=low|mid|high holds the water still.
var _hold := NAN
var _look := -1.0
var _rock: ShaderMaterial
var _rising := true
var _in_wall: AudioStreamPlayer3D
# The pools the rock knows of, how high each lies by its place in the level, and what PairLocks adds
var _shores: Array[StringName] = []
var _shore_y := PackedFloat32Array()
var _lifted := {}
@onready var _finale: CisternFinale = get_node("Play/Finale")

func _enter_tree() -> void:
	super()
	for a in OS.get_cmdline_user_args():
		for word in a.split(" "):
			if word.begins_with("eye="):
				_look = float(word.get_slice("=", 1))
			if word.begins_with("tide="):
				_hold = {low = 27.0, mid = 0.0, high = 9.0}.get(word.get_slice("=", 1), 0.0)

func _ready() -> void:
	_dress_rock()
	_dress_water()
	_dress_things()
	_dress_bulbs()
	_dress_fork()
	_dress_rim()
	CisternThreads.dress(self)
	super()
	# The brightest of the caves: here the dark is only ever the Eye's
	for world: WorldEnvironment in find_children("*", "WorldEnvironment", true, false):
		var e := world.environment
		e.ambient_light_color = Color("3a6c80")
		e.ambient_light_energy = 2.9
		e.tonemap_exposure = 1.85

func _start() -> void:
	# Lamps are sorted by depth in 32 steps of this length: the shorter, the fewer each point has to ask. The furthest sight here is 88 m
	player.view.camera.far = 140.0
	var swim := CisternSwim.new()
	add_child(swim)
	swim.setup(player)
	# Saved when somebody was there and what follows had not come yet: it begins when they come again
	for step: Array in [[&"l3_at_her", &"l3_found"], [&"l3_lake", &"revealed"]]:
		if Game.flag(step[0]) and not Game.flag(step[1]):
			Game.set_flag(step[0], false)
	Game.flag_changed.connect(_on_flag)
	if Game.looking:
		_way_back()
	Story.line_started.connect(_on_line)
	Story.cutscene_started.connect(_on_scene)
	Story.cutscene_finished.connect(func(id: StringName) -> void:
		Story._voice.volume_db = 0.0
		if is_instance_valid(_in_wall):
			_in_wall.queue_free()
		if id == &"cs_eye":
			_finale.settle())
	CisternSound.loop("fall", get_node("Play/Fall"), -8.0, 12.0).position.y = -20.0
	for pool: CisternPool in find_children("*", "CisternPool", true, false):
		if pool.is_in_group(&"tidal"):
			CisternSound.loop("lap", pool, -6.0, 5.0)

func _exit_tree() -> void:
	Story._voice.volume_db = 0.0
	super()

## Looking round, nothing ends it at the lake any more. The shore leads back.
func _way_back() -> void:
	var back := Interactable.new()
	back.name = "WayBack"
	back.verb = "to go back to your story"
	back.hold_time = 0.5
	back.extra_reach = 2.0
	back.used.connect(func(_p: Player) -> void: finish())
	add_child(back)
	back.global_position = Vector3(2, 24.4, 92)

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	if id == &"l3_at_her" and not Game.flag(&"l3_found"):
		if Coop.guest:
			return                           # the host's scene is shown here, when it comes
		# Whoever was there may have run off again in the meantime
		var her: CisternFlag = get_node("Play/AtHer")
		var asked := false
		while Game.in_combat() or not Coop.gathered(her.global_position, her.together):
			if not asked and not Game.in_combat() and Coop.all_up():
				asked = true
				Coop.tale.ask_to_wait(Coop.nearest(her.global_position))
			await get_tree().create_timer(0.5, false).timeout
		await Story.cutscene(&"cs_lab")
		Game.set_objective("Take Vance's tuning fork")
	elif id == &"l3_in_lab" and not Game.flag(&"puzzle_cards"):
		Game.set_objective("Read Vance's word cards")
	elif id == &"puzzle_cards" and not Game.flag(&"l3_found"):
		Game.set_objective("Go through the threads")
	elif id == &"l3_lake":
		_finale.begin(player)

func _on_scene(id: StringName) -> void:
	if id == &"cs_eye":
		_finale.open_eye()

## The seventh line of cs_lab is not on the radio. It comes out of the wall she is leaning on.
func _on_line(id: StringName) -> void:
	Story._voice.volume_db = -80.0 if id == &"lab_07" else 0.0
	if id != &"lab_07":
		return
	var wall: CisternMembrane = get_node("Play/Wall")
	wall.ring()
	var voice := AudioStreamPlayer3D.new()
	voice.stream = load("res://audio/voice/lab_07.ogg") if ResourceLoader.exists("res://audio/voice/lab_07.ogg") else null
	voice.bus = &"Voice"
	voice.unit_size = 9.0
	voice.volume_db = 3.0
	wall.add_child(voice)
	_in_wall = voice
	voice.play()
	voice.finished.connect(voice.queue_free)

## The water turns, and you can hear it turn.
func _tide_sounds() -> void:
	var turn := cos(WorldFx.current.time * TAU / WorldFx.current.tide_period) > 0.0
	if turn == _rising:
		return
	_rising = turn
	if not is_instance_valid(player):
		return
	for pool: CisternPool in find_children("*", "CisternPool", true, false):
		if pool.is_in_group(&"tidal") and pool.global_position.distance_to(player.global_position) < 34.0:
			CisternSound.once("tide_rise" if turn else "tide_fall", pool, -3.0, 9.0, &"Ambience")

func _process(_delta: float) -> void:
	if not WorldFx.current:
		return
	if _look >= 0.0:
		var eye: CisternEye = get_node("Play/Eye")
		eye.open = _look
		eye.wake = _look
		eye.pupil = 0.35
	_tide_sounds()
	if not is_nan(_hold):
		WorldFx.current.time = _hold
	_rock.set_shader_parameter("ebb", smoothstep(-0.3, 0.6, -cos(WorldFx.current.time * TAU / WorldFx.current.tide_period)))

## The shared rock material's textures with this level's shader, told where the pools are.
func _dress_rock() -> void:
	var from: ShaderMaterial = WorldMaterials.find("rock")
	_rock = ShaderMaterial.new()
	_rock.shader = load(HERE + "cistern_rock.gdshader")
	for p: Dictionary in from.shader.get_shader_uniform_list():
		var value: Variant = from.get_shader_parameter(p.name)
		if value != null:
			_rock.set_shader_parameter(p.name, value)
	_rock.set_shader_parameter("brightness", 1.2)
	_rock.set_shader_parameter("relief", 1.5)
	_rock.set_shader_parameter("wall_tint", Color("6f8794"))
	_rock.set_shader_parameter("band_tint", Color("8fa09a"))
	_rock.set_shader_parameter("ground_tint", Color("7c8c92"))
	_rock.set_shader_parameter("seam_color", Color("1a9fd8"))
	_rock.set_shader_parameter("seam_glow", 0.35)
	_rock.set_shader_parameter("vein_glow", Color("2a7fc8"))
	_rock.set_shader_parameter("flesh_tint", Color("93a6b4"))
	var ellipse := []
	var height := PackedFloat32Array()
	for pool: CisternPool in find_children("*", "CisternPool", true, false):
		if pool.is_in_group(&"tidal"):
			ellipse.append(Vector4(pool.shore.x, pool.shore.y, pool.shore_radii.x, pool.shore_radii.y))
			height.append(pool.position.y)
			_shores.append(pool.name)
	while ellipse.size() < 8:
		ellipse.append(Vector4(0, 0, 0.01, 0.01))
		height.append(-1000.0)
	_rock.set_shader_parameter("pool", ellipse)
	_rock.set_shader_parameter("pool_y", height)
	_shore_y = height
	for chunk: MeshInstance3D in get_node("Rock").find_children("Chunk*", "MeshInstance3D", true, false):
		chunk.material_override = _rock

## The bright line on the rock goes with a pool that stands otherwise than the tide has it.
func lift_shore(pool: StringName, by: float) -> void:
	var i := _shores.find(pool)
	if i < 0 or absf(_lifted.get(pool, 0.0) - by) < 0.002:
		return
	_lifted[pool] = by
	var height := _shore_y.duplicate()
	for name_: StringName in _lifted:
		height[_shores.find(name_)] += _lifted[name_]
	_rock.set_shader_parameter("pool_y", height)

func _dress_water() -> void:
	var from: ShaderMaterial = WorldMaterials.find("tidal")
	var made := ShaderMaterial.new()
	made.shader = load(HERE + "cistern_water.gdshader")
	for p: Dictionary in from.shader.get_shader_uniform_list():
		var value: Variant = from.get_shader_parameter(p.name)
		if value != null:
			made.set_shader_parameter(p.name, value)
	made.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	made.set_shader_parameter("ripple", 0.16)
	made.set_shader_parameter("clarity", 0.55)
	made.set_shader_parameter("foam", 0.25)
	made.set_shader_parameter("deep", Color("01060a"))
	made.set_shader_parameter("shallow", Color("0c3a48"))
	made.set_shader_parameter("fall_energy", 0.9)
	for water: MeshInstance3D in get_node("Water").get_children():
		water.material_override = made
		if water.is_in_group(&"tidal"):
			continue
		var lake := ShaderMaterial.new()
		lake.shader = load(HERE + "lake.gdshader")
		lake.set_shader_parameter("ripples", from.get_shader_parameter("ripples"))
		water.material_override = lake
		var eye: CisternEye = get_node("Play/Eye")
		eye.lake = lake
		eye.open = eye.open

## Shared materials that would be wrong down here, and what is used in their place.
func _own_materials() -> Dictionary:
	var own := {}
	# The shared bone is made for lamplight and would glow. Ours is older, wetter and stained
	var bone := ShaderMaterial.new()
	bone.shader = load(HERE + "bone.gdshader")
	bone.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	own[WorldMaterials.find("bone")] = bone
	# Loose stones are of the same rock as the walls
	for id: String in ["scan_boulder_b", "scan_boulder_d", "scan_boulder_e"]:
		var stone: ShaderMaterial = WorldMaterials.find(id).duplicate()
		stone.set_shader_parameter("tint", Color("8ea6b2"))
		stone.set_shader_parameter("colour", 0.12)
		stone.set_shader_parameter("brightness", 1.3)
		own[WorldMaterials.find(id)] = stone
	# Boards that Vance scrubs: warm, dark and damp. The jetty's have rain standing on them
	var board: ShaderMaterial = WorldMaterials.find("scan_pier_planks").duplicate()
	board.set_shader_parameter("tint", Color("b08050"))
	board.set_shader_parameter("brightness", 0.7)
	board.set_shader_parameter("rain", 0.0)
	board.set_shader_parameter("grime", 0.15)
	board.set_shader_parameter("shine", 0.55)
	# Dry and trodden, not soaked like the jetty's
	board.set_shader_parameter("soaked", 0.0)
	board.set_shader_parameter("grain", 0.0)
	board.set_shader_parameter("depth", 1.0)
	own[WorldMaterials.find("scan_pier_planks")] = board
	return own

func _dress_things() -> void:
	var own := _own_materials()
	var changed := {}
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var many := (node as MultiMeshInstance3D).multimesh if node is MultiMeshInstance3D else null
		var shape: Mesh = many.mesh if many else ((node as MeshInstance3D).mesh if node is MeshInstance3D else null)
		if not shape:
			continue
		for i in shape.get_surface_count():
			var made: Material = own.get(shape.surface_get_material(i))
			if not made:
				continue
			if node is MeshInstance3D:
				(node as MeshInstance3D).set_surface_override_material(i, made)
			elif shape.get_surface_count() == 1:
				node.material_override = made
			else:
				# Many of a thing made of several materials: they share one changed copy
				var copy: Mesh = changed.get(shape)
				if not copy:
					copy = shape.duplicate()
					changed[shape] = copy
				copy.surface_set_material(i, made)
				many.mesh = copy

## The cords round the wall are nearer to root and stone than to meat: nobody is to be told yet.
func _dress_rim() -> void:
	for node: MeshInstance3D in find_children("WallRim*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var was := node.mesh.surface_get_material(i) as ShaderMaterial
			if was != WorldMaterials.find("flesh_prop"):
				continue
			var cord: ShaderMaterial = was.duplicate()
			cord.set_shader_parameter("tint", Color(0.42, 0.37, 0.37))
			cord.set_shader_parameter("albedo_mix", 0.6)
			cord.set_shader_parameter("scale", 3.2)
			cord.set_shader_parameter("translucency", 0.12)
			cord.set_shader_parameter("glow_energy", 0.0)
			node.set_surface_override_material(i, cord)

## Vance's strings of lamps burn as warm as the rest of her light.
func _dress_bulbs() -> void:
	const PATH := "res://world/kit/string_lights.res"
	var warm: ArrayMesh = null
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var many := (node as MultiMeshInstance3D).multimesh if node is MultiMeshInstance3D else null
		var shape: Mesh = many.mesh if many else ((node as MeshInstance3D).mesh if node is MeshInstance3D else null)
		if not shape or shape.resource_path != PATH:
			continue
		if not warm:
			warm = shape.duplicate()
			for i in warm.get_surface_count():
				if warm.surface_get_material(i) == WorldMaterials.find("lamp_glass"):
					var glass: ShaderMaterial = warm.surface_get_material(i).duplicate()
					glass.set_shader_parameter("tint", Color("ffb45e"))
					glass.set_shader_parameter("energy", 2.4)
					warm.surface_set_material(i, glass)
		if many:
			many.mesh = warm
		else:
			(node as MeshInstance3D).mesh = warm

## Things to pick up that have a shape of their own.
func _dress_fork() -> void:
	for id: String in ["Fork", "KeepPhoto", "KeepKite"]:
		var thing := get_node_or_null("Play/" + id) as Pickup
		if not thing or thing.is_queued_for_deletion():
			continue
		if thing._model:
			thing._model.hide()
		match id:
			"Fork":
				var m := MeshInstance3D.new()
				m.mesh = load("res://world/kit/fork_hero.res")
				thing.add_child(m)
			"KeepPhoto":
				var photo := CisternPicture.new()
				photo.picture = "crew"
				photo.width = 0.36
				photo.height = 0.248
				photo.curl = 0.01
				photo.rotation_degrees.x = 14.0
				photo.position.y = 0.13
				thing.add_child(photo)
			"KeepKite":
				thing.add_child(CisternKite.new())
