class_name TopsideNellie extends Node3D
# The Nellie, sat down on the beach since the sea went out from under her in the night, and the winch that gets her off.
# Heave when she (the big one) breathes out: that is when the water comes up. Origin at the Nellie's waterline amidships.

const HEAVES := 3
## What Marlow and Tully have to say over the wreck, before anybody hauls: how near, and the lines.
const NEAR := 15.0
const WRECK: Array[StringName] = [&"dt_wreck_1", &"dt_wreck_2", &"dt_wreck_3", &"dt_wreck_4"]

## Where she ends up, relative to where she lies.
@export var afloat := Vector3(17.0, 0.0, 6.0)
var done := 0
var _hull := Node3D.new()
var _winch := Interactable.new()
var _start: Transform3D
var _line := MeshInstance3D.new()
var _ropes := ImmediateMesh.new()
var _bollard: Node3D
var _busy := false
var _body := StaticBody3D.new()
var _drum: Node3D
var _time := 0.0

func _ready() -> void:
	add_to_group(&"persistent")
	add_child(_hull)
	var boat: Node3D = (load("res://models/setpieces/nellie.glb") as PackedScene).instantiate()
	_hull.add_child(boat)
	_drum = boat.find_child("winch_drum", true, false)
	for name_: String in ["searchlight_beam"]:
		var part := boat.find_child(name_, true, false) as Node3D
		if part:
			part.hide()
	_body.collision_layer = 1
	_body.set_meta(&"surface", &"metal")
	for part: String in ["hull", "wheelhouse", "deck_gear"]:
		var m := boat.find_child(part, true, false)
		var mesh := m as MeshInstance3D
		if m and not mesh:
			var inner := m.find_children("*", "MeshInstance3D", true, false)
			mesh = inner[0] if inner else null
		if mesh:
			var shape := CollisionShape3D.new()
			shape.shape = mesh.mesh.create_trimesh_shape()
			_body.add_child(shape)
	_hull.add_child(_body)
	_hull.position = Vector3(0, 0.15, 0)
	_hull.rotation_degrees = Vector3(2.0, 0, 13.0)
	_start = _hull.transform
	_winch.name = "Winch"
	_winch.hold_time = 1.1
	_winch.verb = "Haul on the winch line"
	_winch.used.connect(_on_haul)
	add_child(_winch)
	_line.name = "Rope"
	_line.mesh = _ropes
	_line.top_level = true
	_line.material_override = WorldMaterials.find("rope")
	add_child(_line)

## The hand winch on the jetty, where the line comes ashore.
func lead_to(post: Node3D) -> void:
	_bollard = post
	_winch.global_position = post.global_position + Vector3.UP * 0.9
	if not Coop.guest and not Game.flag("said_" + WRECK[0]):
		_look_back()

## Once, when somebody first stands by the wreck, and only into silence. A guest hears it through the host.
func _look_back() -> void:
	var watch := Timer.new()
	watch.wait_time = 0.4
	watch.autostart = true
	add_child(watch)
	await watch.timeout
	while done == 0 and not _busy and not (_by_the_wreck() and _quiet() and Story.voice_at() < 0.0):
		await watch.timeout
	if done > 0 or _busy:
		watch.queue_free()
		return
	for id in WRECK:
		# Straight on from line to line, or another that waits its turn comes in between
		while not _quiet():
			await watch.timeout
		Game.set_flag("said_" + id)
		await Story.say_line(Story.line("direct", id).merged({id = id}))
	watch.queue_free()

func _by_the_wreck() -> bool:
	return Coop.players().any(func(p: Player) -> bool: return p.alive and minf(p.global_position.distance_to(_hull.global_position), p.global_position.distance_to(_winch.global_position)) < NEAR)

func _quiet() -> bool:
	return not Story.in_cutscene and not Story.playing_recording() and not Game.in_combat() and Game.calm_for() >= Story.AFTER_COMBAT

func save_key() -> String:
	return Persistent.key(self)

func save_state() -> Variant:
	return done if done else null

func load_state(value: Variant) -> void:
	done = int(value)
	_place(float(done) / HEAVES)
	_winch.enabled = done < HEAVES

func coop_told(what: StringName, _value: Variant) -> void:
	if what == &"stuck" and not _busy:
		_busy = true
		_winch.enabled = false
		_strain()

## She does not move, and says so.
func _strain() -> void:
	TopsideSound.once("winch", _winch, -4.0, 8.0, 0.8)
	# The guest hears this one from the host
	if Coop.host:
		Sfx.play(&"metal_groan", global_position, -4.0)
	await get_tree().create_timer(1.6, false).timeout
	_winch.enabled = done < HEAVES
	_busy = false

static func water_rising() -> bool:
	return WorldFx.current != null and cos(WorldFx.current.time * TAU / WorldFx.current.breath_period) < -0.05

func _on_haul(_who: Player) -> void:
	if _busy or done >= HEAVES:
		return
	_busy = true
	_winch.enabled = false
	if not water_rising():
		Coop.tell(self, &"stuck", null)
		_strain()
		return
	done += 1
	_haul()

## Guest: the host has hauled, or it was so when this one came.
func show_state(value: Variant) -> void:
	var to := int(value) if value != null else 0
	if to == done + 1 and not _busy:
		done = to
		_busy = true
		_winch.enabled = false
		_haul()
	elif to != done:
		load_state(to)

func _haul() -> void:
	TopsideSound.once("winch", _winch, 0.0, 10.0)
	Sfx.play(&"metal_groan", global_position)
	var from := float(done - 1) / HEAVES
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(_place, from, float(done) / HEAVES, 3.0 if done < HEAVES else 6.0)
	if _drum:
		t.parallel().tween_property(_drum, "rotation:x", _drum.rotation.x + 9.0, 3.0)
	await t.finished
	_busy = false
	_winch.enabled = done < HEAVES
	if done >= HEAVES:
		TopsideSound.once("horn", _hull, 4.0, 40.0)
		Game.set_flag(&"topside_nellie")
		_tell("The Nellie is afloat")
	else:
		_tell("She moved. Haul again when the water rises (%d of %d)" % [done, HEAVES])

## Off to one side: getting the boat off is nobody's orders, and must not hide what is.
func _tell(text: String) -> void:
	if is_instance_valid(Game.level) and Game.level.hud:
		Game.level.hud.notice(text)

func _place(share: float) -> void:
	var up := smoothstep(0.15, 1.0, share)
	_hull.position = _start.origin.lerp(afloat, share)
	_hull.rotation = _start.basis.get_euler().lerp(Vector3(0, 0.35 * share, 0), up)

func _process(delta: float) -> void:
	_time += delta
	if done >= HEAVES and not _busy:
		_hull.position = afloat + Vector3(0, -0.22 * WorldFx.breath + sin(_time * 0.9) * 0.10, 0)
		_hull.rotation = Vector3(sin(_time * 0.7) * 0.02, 0.35, sin(_time * 0.83) * 0.045)
	elif not _busy:
		_winch.verb = "Haul on the winch line" if water_rising() else "Wait for the water to rise"
	if _bollard:
		var a := _bollard.global_position + Vector3.UP * 0.85
		var b := _hull.global_transform * Vector3(0, 1.76, -6.5)
		_ropes.clear_surfaces()
		_ropes.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var side := (b - a).cross(Vector3.UP).normalized() * 0.022
		for i in 17:
			var t := i / 16.0
			var p := a.lerp(b, t) - Vector3.UP * (0.25 if _busy else 0.9) * 4.0 * t * (1.0 - t)
			for s: float in [-1.0, 1.0]:
				_ropes.surface_set_normal(Vector3.UP)
				_ropes.surface_add_vertex(p + side * s + Vector3.UP * 0.02 * s)
		_ropes.surface_end()
