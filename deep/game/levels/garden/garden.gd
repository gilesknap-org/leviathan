extends Level
# The Garden. Keeps what the whole place shares: its air, the rings that run out from every note, who walks through the grass,
# and how far each of the three cuts has closed. The strider and the things that sing have scripts of their own here.

const MATERIALS: Array[String] = ["skin", "petal", "lamp", "stalk", "rib", "veil", "polyp", "grass", "ribbon", "paper"]
## The air under a roof, and over the great hollow.
const NEAR := {ambient = "5e5070", ambient_energy = 0.95, fog = "3c3160", fog_density = 0.007, volume = 0.012, volume_color = "a48fd0",
	exposure = 1.12, contrast = 1.16, saturation = 1.22, shadows = "160e2c", lights = "fff2e2", sdfgi = 1.0}
const WIDE := {ambient = "525f86", ambient_energy = 1.05, fog = "38447c", fog_density = 0.007, volume = 0.010, volume_color = "94a8e0",
	exposure = 1.18, contrast = 1.14, saturation = 1.22, shadows = "101434", lights = "fff2e2", sdfgi = 1.0}
## Same order as WOUNDS in gbody.py, and the flag that closes each.
const CUTS := [
	{flag = &"garden_light", at = Vector3(34.0, -2.5, -60.0), reach = 12.0},
	{flag = &"garden_water", at = Vector3(35.5, -3.0, -77.0), reach = 10.5},
	{flag = &"puzzle_duet", at = Vector3(33.5, -2.5, -93.0), reach = 12.0},
]
const MEND := 9.0

## Set by the view renderer: nobody is playing.
var viewing := false
var mended: Array[float] = [0.0, 0.0, 0.0]
var strider: GardenStrider
## The hands are down unless something has to be fought.
var fighting := false
var _materials: Array[ShaderMaterial] = []
var _rings: Array[Vector4] = []
var _next_ring := 0
var _wide := -1.0
var _footing := Vector3.ZERO
var _wait := 0.0
var _lowered := false
var _paper: ShaderMaterial

func _ready() -> void:
	theme = &"garden"
	for i in 6:
		_rings.append(Vector4(0, -900, 0, -1))
	var cuts := []
	for i in CUTS.size():
		cuts.append(Vector4(CUTS[i].at.x, CUTS[i].at.y, CUTS[i].at.z, CUTS[i].reach))
		mended[i] = 1.0 if Game.flag(CUTS[i].flag) else 0.0
	for id in MATERIALS:
		var m: ShaderMaterial = load("res://levels/garden/materials/%s.tres" % id)
		m.set_shader_parameter(&"wounds", cuts)
		_materials.append(m)
	_paper = _materials[-1]
	_paper.set_shader_parameter(&"open", 1.0 if Game.flag(&"garden_open") else 0.0)
	_show()
	for body: Node in get_node("Rock").find_children("*", "CollisionObject3D", true, false):
		body.set_meta(&"surface", "flesh")
	super()

func _part(id: String) -> Node:
	return find_child(id, true, false)

func _start() -> void:
	_footing = player.global_position
	strider = _part("Strider")
	Game.flag_changed.connect(_on_flag)
	# Leaving the quiet room draws the weapon again; it goes back down
	player.arsenal.weapon_changed.connect(func(_id: StringName) -> void: _lowered = false)
	for id: StringName in [&"MendLight", &"MendWater"]:
		var touch: Interactable = _part(id)
		if touch:
			touch.enabled = not Game.flag(CUTS[0 if id == &"MendLight" else 1].flag)
			touch.used.connect(func(_p: Player) -> void:
				touch.enabled = false
				Game.set_flag(CUTS[0 if id == &"MendLight" else 1].flag))
	_hook(&"Arrive", _arrive)
	_hook(&"Leave", _end)
	var shut := CollisionShape3D.new()
	shut.name = "PaperShape"
	var disc := CylinderShape3D.new()
	disc.radius = 5.4
	disc.height = 0.4
	shut.shape = disc
	shut.rotation.x = PI * 0.5
	_part("PaperWall").add_child(shut)
	var guard: EncounterZone = _part("Defend")
	if guard:
		guard.started.connect(func() -> void: rouse(true))
		guard.completed.connect(func() -> void:
			rouse(false)
			_open_paper())
	if Game.flag(&"garden_open"):
		_open_paper(true)

func _hook(id: StringName, what: Callable) -> void:
	var t: TriggerVolume = _part(id)
	if t:
		t.player_entered.connect(func(_p: Player) -> void: what.call())

func _arrive() -> void:
	if not Game.flag(&"garden_seen") and not Story.in_cutscene:
		Game.set_flag(&"garden_seen")
		await Story.cutscene(&"cs_garden")

# ---- notes ---------------------------------------------------------------

## A bright ring runs out through ground and plants from here.
func ring(at: Vector3) -> void:
	_rings[_next_ring] = Vector4(at.x, at.y, at.z, 0.0)
	_next_ring = (_next_ring + 1) % _rings.size()

# ---- mending -------------------------------------------------------------

func _on_flag(id: StringName, value: Variant) -> void:
	if not value:
		return
	for i in CUTS.size():
		if CUTS[i].flag == id and mended[i] < 1.0:
			Sfx.play(&"garden_heal", CUTS[i].at)
			create_tween().tween_method(func(k: float) -> void:
				mended[i] = k
				_show(), mended[i], 1.0, MEND)
			_count()

func closed() -> int:
	var n := 0
	for c: Dictionary in CUTS:
		n += int(bool(Game.flag(c.flag)))
	return n

func _count() -> void:
	if closed() == 3:
		Game.set_flag(&"garden_whole")
	Game.set_objective(["", "Heal two more cuts", "Heal the last cut", "Go through the ring"][closed()])

func _show() -> void:
	for m in _materials:
		m.set_shader_parameter(&"mended", mended)

# ---- the end -------------------------------------------------------------

func _open_paper(at_once := false) -> void:
	Game.set_flag(&"garden_open")
	var wall: CollisionShape3D = _part("PaperWall").get_child(0)
	if at_once:
		_paper.set_shader_parameter(&"open", 1.0)
	else:
		Sfx.play(&"membrane", Vector3(2, -2.4, -307))
		await create_tween().tween_method(func(k: float) -> void: _paper.set_shader_parameter(&"open", k), 0.0, 1.0, 5.0).set_trans(Tween.TRANS_SINE).finished
	if wall:
		wall.disabled = true

func _end() -> void:
	if Game.flag(&"garden_open") and not finished and player.alive:
		finish()

# ---- hands ---------------------------------------------------------------

func rouse(on: bool) -> void:
	fighting = on
	if on and player and player.arsenal.current:
		_lowered = false
		player.arsenal._busy = 0.0
		player.arsenal._equip(player.arsenal.current)

func _rest_hands() -> void:
	if fighting or not player or not player.alive:
		return
	player.arsenal._busy = 0.4
	player.arsenal._next = &""
	if not _lowered:
		_lowered = true
		player.arsenal.hands.lower()

# ---- every frame ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if viewing or not player or not is_instance_valid(player):
		return
	_rest_hands()
	var at := player.global_position
	# The air over the hollow bears you up: nobody is hurt by falling here
	if at.y < -5.0 and at.z < -134.0 and at.z > -220.0 and player.velocity.y < -6.5:
		player.velocity.y = -6.5
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	if at.y < -45.0:
		player.velocity = Vector3.ZERO
		player.global_position = _footing + Vector3.UP * 0.2
		player.reset_physics_interpolation()
	elif player.is_on_floor() and not (strider and strider.riding()):
		_footing = at

func _process(delta: float) -> void:
	for i in _rings.size():
		if _rings[i].w >= 0.0:
			_rings[i].w += delta
			if _rings[i].w > 3.2:
				_rings[i].w = -1.0
	var feet: Array[Vector4] = []
	if player and is_instance_valid(player):
		var p := player.global_position
		feet.append(Vector4(p.x, p.y, p.z, 1.15))
	for b: Node3D in get_tree().get_nodes_in_group(&"biscuit"):
		if feet.size() < 4:
			feet.append(Vector4(b.global_position.x, b.global_position.y, b.global_position.z, 0.7))
	while feet.size() < 4:
		feet.append(Vector4(0, -900, 0, 0.1))
	for m in _materials:
		m.set_shader_parameter(&"rings", _rings)
		m.set_shader_parameter(&"walkers", feet)
	_ease_air(delta)

func _ease_air(delta: float) -> void:
	var fx := WorldFx.current
	var cam := get_viewport().get_camera_3d()
	if not fx or not cam or not fx.environment:
		return
	var z := cam.global_position.z
	var want := smoothstep(-122.0, -138.0, z) * smoothstep(-232.0, -216.0, z)
	var to := want if _wide < 0.0 or fx.time < 0.3 else move_toward(_wide, want, delta * 0.4)
	if absf(to - _wide) < 0.001:
		return
	_wide = to
	WorldLook.blend(fx.environment.environment, NEAR, WIDE, _wide)
	for k: String in NEAR:
		fx._live[k] = Color(NEAR[k]).lerp(Color(WIDE[k]), _wide).to_html(false) if NEAR[k] is String else lerpf(NEAR[k], WIDE[k], _wide)
