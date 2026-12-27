class_name TopsideBlowhole extends Node3D
# The way down. Shut like an eye until she trusts the morning; then it sighs mist as she breathes out, and lets you go
# down a rope as she breathes in. Fall in without one and she sneezes. Origin at the middle of the crater floor.

signal went_down

const RADIUS := 2.7

## Flags wanted before the lid opens, and before you may leave.
@export var opens_with := PackedStringArray(["puzzle_lens", "topside_drill"])
var open := 0.0
var _lid := ShaderMaterial.new()
var _plug := StaticBody3D.new()
var _mist: GPUParticles3D
var _rope := Interactable.new()
var _line := MeshInstance3D.new()
var _sneeze := TriggerVolume.new()
var _out := false
var _leaving := false

func _ready() -> void:
	_lid.shader = load("res://levels/topside/shaders/eyelid.gdshader")
	_lid.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	_lid.set_shader_parameter(&"radius", RADIUS + 0.75)
	var skin := MeshInstance3D.new()
	skin.name = "Lid"
	skin.mesh = _disc()
	skin.material_override = _lid
	skin.position.y = -0.12
	skin.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 2, 8))
	add_child(skin)
	var shape := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = RADIUS + 0.4
	drum.height = 0.6
	shape.shape = drum
	_plug.add_child(shape)
	_plug.position.y = 0.0
	_plug.collision_layer = 1
	_plug.set_meta(&"surface", &"flesh")
	add_child(_plug)
	_mist = _plume()
	add_child(_mist)
	_rope.name = "Rope"
	_rope.verb = "Climb down the rope"
	_rope.position = Vector3(RADIUS + 0.7, 0.75, -0.6)
	_rope.extra_reach = 0.8
	_rope.takes_all = true
	_rope.used.connect(_on_rope)
	add_child(_rope)
	_line.visible = false
	add_child(_line)
	_sneeze.name = "Nose"
	# Each player is thrown by their own machine
	_sneeze.add_to_group(&"coop_local")
	_sneeze.size = Vector3(5, 5, 5)
	_sneeze.position.y = -9.0
	_sneeze.player_entered.connect(_on_fell)
	add_child(_sneeze)
	Game.flag_changed.connect(func(_id: StringName, _v: Variant) -> void: _try_open())
	_try_open.call_deferred(true)

func ready_to_open() -> bool:
	for f in opens_with:
		if not Game.flag(StringName(f)):
			return false
	return true

func _try_open(at_once := false) -> void:
	if open > 0.0 or not ready_to_open():
		return
	Game.set_flag(&"topside_open")
	if at_once:
		_set_open(1.0)
		return
	var t := create_tween()
	t.tween_method(_set_open, 0.001, 0.35, 1.6).set_trans(Tween.TRANS_ELASTIC)
	t.tween_interval(0.5)
	t.tween_method(_set_open, 0.35, 1.0, 3.2).set_trans(Tween.TRANS_SINE)
	TopsideSound.once("sigh", self, 4.0, 40.0, 0.8)

func _set_open(v: float) -> void:
	open = v
	_lid.set_shader_parameter(&"open", v)
	_plug.process_mode = Node.PROCESS_MODE_INHERIT
	(_plug.get_child(0) as CollisionShape3D).set_deferred(&"disabled", v > 0.6)

## She is breathing in: the hills are rising.
func drawing_in() -> bool:
	return WorldFx.current != null and cos(WorldFx.current.time * TAU / WorldFx.current.breath_period) > 0.12

func _process(_delta: float) -> void:
	var out := not drawing_in()
	if out != _out:
		_out = out
		if out and open > 0.5:
			TopsideSound.once("sigh", self, 2.0, 26.0)
	_mist.emitting = open > 0.3 and out
	_rope.enabled = not _leaving and (open > 0.9 or open == 0.0)
	var why := _why_not()
	_rope.needs_flag = &"topside_never" if why else &""
	_rope.locked_text = why

## What to tell somebody who cannot go down yet. Empty when they can.
func _why_not() -> String:
	if open == 0.0:
		return "Stop the west hill drill and turn the lighthouse lens" if not Game.flag(&"topside_drill") and not Game.flag(&"puzzle_lens") \
			else "Stop the drill on the west hill" if not Game.flag(&"topside_drill") else "Turn the lighthouse lens towards the sun"
	if not Game.flag(&"topside_rope"):
		return "Fetch the rope by the campfire"
	if not Game.flag(&"topside_biscuit"):
		return "Follow the cries to the fallen mast"
	return "" if drawing_in() else "Wait for her to breathe in"

func _on_rope(player: Player) -> void:
	if _leaving or _why_not():
		return
	_leaving = true
	if Coop.together():
		Coop.tell(self, &"down", null)
		leave((Game.level as Level).player)
	else:
		leave(player)

## With two, each goes down on their own machine, at the same time.
func coop_told(what: StringName, _value: Variant) -> void:
	if what == &"sneeze":
		_show_sneeze()
	elif what == &"down" and not _leaving:
		_leaving = true
		leave((Game.level as Level).player)

## Down the middle, turning once, with the ring of sky getting smaller.
func leave(player: Player) -> void:
	player.set_control(false)
	player.set_physics_process(false)
	_hang_rope()
	var eye := player.global_position
	# The second one a body's length above the first, on the other side of the rope
	var second := Coop.together() and Coop.number(player) == 1
	var by := Vector3(-0.45, 2.3, 0.1) if second else Vector3.ZERO
	var t := create_tween()
	t.tween_property(player, "global_position", global_position + Vector3(1.1, 0.4, 0) + by, 1.3).set_trans(Tween.TRANS_SINE).from(eye)
	t.tween_property(player, "global_position", global_position + Vector3(0.7, -13.5, 0) + by, 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(player.view, "pitch", 1.15, 4.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(player.view, "yaw", player.view.yaw + 1.6, 8.0)
	TopsideSound.once("sigh", self, 2.0, 30.0, 1.25)
	await t.finished
	went_down.emit()

## Whoever it is, their own machine throws them, and the other one is told: they are gone again before it sees them fall.
func _on_fell(player: Player) -> void:
	if _leaving or not Coop.mine(player):
		return
	player.velocity = Vector3.ZERO
	player.place(Transform3D(Basis(Vector3.UP, -PI / 2.0), global_position + Vector3(0, 1.5, 0)))
	player.velocity = Vector3(7.5, 11.0, 2.0)
	if Coop.guest:
		_show_sneeze()
		Coop.ask(self, &"fell")
	else:
		Coop.tell(self, &"sneeze")
		Game.set_flag(&"topside_sneezed")

func coop_asked(_player: Player, what: StringName, _value: Variant) -> void:
	if what == &"fell" and open > 0.5:
		_show_sneeze()
		Game.set_flag(&"topside_sneezed")

func _show_sneeze() -> void:
	TopsideSound.once("sneeze", self, 6.0, 40.0)
	Fx.shake(0.7)
	_mist.restart()

func _hang_rope() -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.035
	m.bottom_radius = 0.035
	m.height = 17.0
	_line.mesh = m
	_line.material_override = WorldMaterials.find("rope")
	_line.position = Vector3(0.45, -7.6, 0)
	_line.show()

func _disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const TURNS := 108
	const RINGS := 9
	for j in RINGS + 1:
		for i in TURNS + 1:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(pow(float(j) / RINGS, 1.4), float(i) / TURNS))
			st.add_vertex(Vector3(cos(TAU * i / TURNS), 0, sin(TAU * i / TURNS)) * float(j) / RINGS)
	for j in RINGS:
		for i in TURNS:
			var a := j * (TURNS + 1) + i
			for k: int in [a, a + 1, a + TURNS + 1, a + TURNS + 1, a + 1, a + TURNS + 2]:
				st.add_index(k)
	return st.commit()

func _plume() -> GPUParticles3D:
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_texture = load("res://world/textures/noise/wisp.png")
	tint.albedo_color = Color(1.0, 0.93, 0.84, 0.30)
	tint.vertex_color_use_as_albedo = true
	tint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tint.billboard_keep_scale = true
	tint.proximity_fade_enabled = true
	tint.proximity_fade_distance = 1.4
	tint.backlight_enabled = true
	tint.backlight = Color(0.8, 0.6, 0.4)
	var p := WorldEffect._emitter(90, 7.0, Vector3(1.4, 0.2, 1.4), Vector2(5.0, 5.0), tint)
	p.position.y = -1.5
	p.visibility_aabb = AABB(Vector3(-25, -4, -25), Vector3(50, 60, 50))
	var m: ParticleProcessMaterial = p.process_material
	m.direction = Vector3.UP
	m.spread = 7.0
	m.initial_velocity_min = 7.0
	m.initial_velocity_max = 10.5
	m.damping_min = 0.5
	m.damping_max = 1.0
	m.gravity = Vector3(-1.1, 0.0, -0.6)
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.scale_min = 0.6
	m.scale_max = 1.5
	WorldEffect._fade(m, Color(1, 1, 1, 0.9), 0.12, 0.3)
	return p
