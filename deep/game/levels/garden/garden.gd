extends Level
# The Garden. Keeps what the whole place shares: its air, the rings that run out from every note, who walks through the grass,
# and how far each of the three cuts has closed. The strider and the things that sing have scripts of their own here.

const MATERIALS: Array[String] = ["skin", "petal", "lamp", "stalk", "rib", "veil", "polyp", "grass", "ribbon", "paper"]
## The air under a roof, and over the great hollow.
const NEAR := {ambient = "5e5070", ambient_energy = 0.6, fog = "3c3160", fog_density = 0.004, volume = 0.006, volume_color = "a48fd0",
	exposure = 1.12, contrast = 1.21, saturation = 1.22, shadows = "160e2c", lights = "fff2e2", sdfgi = 1.0}
const WIDE := {ambient = "525f86", ambient_energy = 0.68, fog = "38447c", fog_density = 0.0044, volume = 0.0055, volume_color = "94a8e0",
	exposure = 1.18, contrast = 1.19, saturation = 1.22, shadows = "101434", lights = "fff2e2", sdfgi = 1.0}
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
var biscuit: Biscuit
var life := GardenLife.new()
var mending := GardenMending.new()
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
var _arriving := false
## The bearings of the near side, and where they are.
var _near := {}

func _ready() -> void:
	theme = &"garden"
	first_objective = "Follow the path down"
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
	# Water meshes share a group with the volumes, whose leaving code expects only volumes there.
	for m: Node in get_tree().get_nodes_in_group(&"water"):
		if not m is WaterVolume and is_ancestor_of(m):
			m.remove_from_group(&"water")
	life.name = "Life"
	add_child(life)
	add_child(mending)
	LateWays.join(self)
	super()

func _part(id: String) -> Node:
	return find_child(id, true, false)

func _start() -> void:
	_footing = player.global_position
	strider = _part("Strider")
	for id: String in ["GateMarker", "StriderMarker"]:
		_near[_part(id)] = _part(id).global_position
	Game.flag_changed.connect(_on_flag)
	strider.arrived.connect(func(far: bool) -> void:
		if far:
			Game.set_objective("Follow the heartbeat"))
	# Leaving the quiet room draws the weapon again; it goes back down
	player.arsenal.weapon_changed.connect(func(_id: StringName) -> void: _lowered = false)
	_bring_biscuit()
	_hook(&"Arrive", _arrive)
	if _part(&"Leave"):
		way_out(_part(&"Leave"), _end)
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
			if not Coop.guest:
				_open_paper()
			keep_progress())
		if guard.running:
			rouse(true)                          # somebody who comes in the middle of it
	if Game.flag(&"garden_open"):
		_open_paper(true)

func _hook(id: StringName, what: Callable) -> void:
	var t: TriggerVolume = _part(id)
	if t:
		t.player_entered.connect(func(_p: Player) -> void: what.call())

## Once both have come in, the first perhaps already further on: the scene shows them the place together.
func _arrive() -> void:
	if Game.flag(&"garden_seen") or Story.in_cutscene or _arriving:
		return
	_arriving = true
	var at: Vector3 = _part(&"Arrive").global_position
	var asked := false
	var place := _part(&"Arrive") as TriggerVolume
	var edge := at.z + place.size.z * 0.5 + 0.6
	var come_in := func(p: Player) -> bool: return p.alive and p.global_position.z < edge
	while not place.has_player() or Coop.together() and not Coop.players().all(come_in):
		if not place.has_player():               # gone away again, or it was the one who has left the game
			_arriving = false
			return
		if not asked and Coop.all_up():
			asked = true
			Coop.tale.ask_to_wait(Coop.nearest(at))
		await get_tree().create_timer(0.5, false).timeout
	_arriving = false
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
	if id == &"garden_open" and Coop.guest:
		_open_paper()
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
	# There is no checkpoint at each cut, and nobody should have to mend one twice.
	if Game.checkpoint_id and not Game.in_combat():
		Game.save()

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

# ---- Biscuit -------------------------------------------------------------

## It comes along, points at the cuts, and sniffs at whatever sings.
func _bring_biscuit() -> void:
	biscuit = (load("res://people/biscuit/biscuit.tscn") as PackedScene).instantiate()
	biscuit.position = player.global_position + player.global_basis * Vector3(1.4, 0.2, 1.0)
	biscuit.rotation.y = player.global_rotation.y
	add_child(biscuit)
	GardenLife.lift(biscuit.model, 0.6)
	_worth(&"DuetMarker", &"puzzle_duet")
	for c: Node in get_tree().get_nodes_in_group(&"garden_chime"):
		c.add_to_group(&"biscuit_likes")
	var note := _part("OlwensNote")
	if note:
		note.add_to_group(&"biscuit_likes")

func _worth(id: StringName, flag: StringName) -> void:
	var n := _part(id)
	if n:
		n.set_meta(&"flag", flag)
		n.add_to_group(&"biscuit_spot")

## The strider carries it too. It sits beside whoever rides, and is put down with them.
func _seat_biscuit(delta: float) -> void:
	if not biscuit or not strider or Coop.guest:
		return
	# With whom it goes, if they are up there
	var whom: Player = biscuit.friend if is_instance_valid(biscuit.friend) else player
	var up := strider.riding() and (not Coop.together() or strider.carries(whom)) and (strider.moving or biscuit.global_position.distance_to(whom.global_position) > 5.0)
	if up == biscuit.is_physics_processing():
		biscuit.set_physics_process(not up)
		biscuit.velocity = Vector3.ZERO
		if up:
			biscuit.act(&"sit", "happy")
			biscuit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		else:
			biscuit.set_following(true)
			biscuit._to(Biscuit.Do.FOLLOW)
	if up:
		var seat := strider.to_global(Vector3(1.5, 0.02, -0.9))
		var near := biscuit.global_position.distance_to(seat)
		if near > 12.0:
			biscuit.global_position = strider.to_global(Vector3(1.5, 0.02, 2.4))
			biscuit.reset_physics_interpolation()
		biscuit.global_position = biscuit.global_position.move_toward(seat, delta * (4.0 if near > 0.4 else 2.4))
		biscuit.global_rotation.y = lerp_angle(biscuit.global_rotation.y, strider.global_rotation.y, 1.0 - exp(-3.0 * delta))
		biscuit.model.watching = strider.to_global(Vector3(0, 5, -7))
		biscuit._share(delta)                    # it does not think up here, but the other machine still has to know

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
	_seat_biscuit(delta)
	var at := player.global_position
	# The air over the hollow bears you up: nobody is hurt by falling here
	if at.y < -5.0 and at.z < -134.0 and at.z > -220.0 and player.velocity.y < -6.5:
		player.velocity.y = -6.5
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	# From the strider's back, and from the far shelf, they lead on instead of back
	var rides: bool = strider and (strider.carries(player) if Coop.together() else strider.riding())
	var over := strider and (rides and strider.at_far or at.z < -200.0 and at.y > -10.0)
	for mark: Node3D in _near:
		mark.global_position = (_part("Picnic") as Node3D).global_position if over else _near[mark]
	if at.y < -45.0:
		player.velocity = Vector3.ZERO
		player.global_position = _footing + Vector3.UP * 0.2
		player.reset_physics_interpolation()
	elif player.is_on_floor() and not rides:
		_footing = at

func _process(delta: float) -> void:
	for i in _rings.size():
		if _rings[i].w >= 0.0:
			_rings[i].w += delta
			if _rings[i].w > 3.2:
				_rings[i].w = -1.0
	var feet: Array[Vector4] = []
	for who in Coop.players():
		var p := who.global_position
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
	fx.environment.environment.ssao_intensity = 3.2
	fx.environment.environment.ssao_light_affect = 0.3
	for k: String in NEAR:
		fx._live[k] = Color(NEAR[k]).lerp(Color(WIDE[k]), _wide).to_html(false) if NEAR[k] is String else lerpf(NEAR[k], WIDE[k], _wide)
