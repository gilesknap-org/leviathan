class_name FeverNode extends Node3D
# An infected node: shut while any of its feeders live, then open, then burnt by the player. l4_fever.gd listens for the
# flag and lets the cure run outwards. Feeders are FeverFeeder children, or any in group `feeders`.
# With two it folds up again unless one of them holds it open: NodeSinew.

@export var flag := &""
## Group name its feeders carry.
@export var feeders := &""
@export var hold := 2.6

signal opened
signal burnt

const HERE := "res://levels/l4_fever/"
var is_open := false
## Only with two, and how far it lets the petals open.
var sinew: NodeSinew
var spread := 0.0
var _use: Interactable
var _petals: ShaderMaterial
var _dry := 4.0
var _light: OmniLight3D
var _open := 0.0
var _burn := 0.0

func _ready() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	body.set_meta(&"surface", &"flesh")
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.05
	shape.shape = ball
	shape.position.y = 1.1
	body.add_child(shape)
	_petals = ShaderMaterial.new()
	_petals.shader = load(HERE + "node.gdshader")
	_petals.set_shader_parameter(&"noise", load("res://world/textures/noise/noise.webp"))
	_petals.set_shader_parameter(&"veins", load(HERE + "textures/veins.webp"))
	var m := MeshInstance3D.new()
	m.name = "Heart"
	m.mesh = load(HERE + "props/node.res")
	m.material_override = _petals
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	m.extra_cull_margin = 2.0
	add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff8a2a")
	_light.omni_range = 13.0
	_light.position.y = 2.6
	_light.light_volumetric_fog_energy = 1.4
	add_child(_light)
	_use = Interactable.new()
	_use.name = "Use"
	_use.verb = "Burn out the node"
	_use.hold_time = hold
	_use.once = true
	_use.enabled = false
	_use.extra_reach = 1.4
	_use.position.y = 1.4
	add_child(_use)
	# A part of what is used, or its own flesh would stand between it and the hand
	body.position.y = -1.4
	_use.add_child(body)
	_use.used.connect(func(_p: Player) -> void: burn())
	Game.flag_changed.connect(_on_flag)
	if Coop.active and Coop.paired:
		sinew = NodeSinew.new()
		sinew.name = "Sinew"
		sinew.node = self
		add_child(sinew)
	if Game.flag(flag):
		_burn = 1.0
		_open = 1.0
		_after()
		return
	for f: FeverFeeder in _mine():
		f.broken.connect(func() -> void: _count.call_deferred(true))
	_count.call_deferred(false)

func _mine() -> Array:
	return get_tree().get_nodes_in_group(feeders).filter(func(n: Node) -> bool: return is_instance_valid(n) and not n.is_queued_for_deletion() and n.health > 0.0)

func left() -> int:
	return _mine().size()

func _count(tell: bool) -> void:
	if not is_inside_tree() or is_open or Game.flag(flag):
		return
	var n := left()
	if n > 0:
		if tell:
			Game.set_objective("Break %d more feeder%s" % [n, "" if n == 1 else "s"])
		return
	is_open = true
	_use.enabled = true
	FeverSound.once("node_open", self, 0.0, 14.0)
	Sfx.play(&"brood_birth", global_position)
	Fx.shake(0.35, global_position, 20.0)
	Game.set_objective("Burn out the node" if not sinew or sinew.one else "One holds the node open, the other burns it")
	opened.emit()

## With two: shut, it says what it wants.
func held_open(yes: bool) -> void:
	_use.needs_flag = &"" if yes else &"l4_never"
	_use.locked_text = "It has folded up. Pull the ring to open it"

## The host burnt it: here it is only seen and heard.
func _on_flag(id: StringName, value: Variant) -> void:
	if id == flag and value and Coop.guest:
		_use.enabled = false
		FeverSound.once("cure", self, 3.0, 40.0)

func burn() -> void:
	if Game.flag(flag):
		return
	_use.enabled = false
	Game.make_noise(global_position, 30.0, null)
	Fx.explosion(global_position + Vector3.UP * 1.5, 0.1, 0.0)
	Fx.flash(global_position + Vector3.UP * 2.0, Color("9ad0ff"), 18.0, 24.0, 1.2)
	FeverSound.once("cure", self, 3.0, 40.0)
	burnt.emit()
	_after()
	Game.set_flag(flag)

func _after() -> void:
	set_process(true)

## A feeder out of reach takes a round. Somebody without any would be here for ever, so she coughs up some she has swallowed.
func _cough(delta: float) -> void:
	_dry -= delta
	if _dry > 0.0 or Coop.guest or Game.in_combat():
		return
	_dry = 4.0
	for p in Coop.players():
		var load_ := Coop.supplies(p)
		if left() == 0 or not p.alive or p.global_position.distance_to(global_position) > 16.0 or absf(p.global_position.y - global_position.y) > 5.0:
			continue
		if int(load_.loaded.get(&"rivet_gun", 0)) + int(load_.loaded.get(&"breacher", 0)) + int(load_.reserve.get("rivets", 0)) + int(load_.reserve.get("shells", 0)) > 0:
			continue
		_dry = 20.0
		var way := (p.global_position - global_position) * Vector3(1, 0, 1)
		Pickup.drop(get_parent(), global_position + way.normalized() * minf(way.length() * 0.6, 2.4) + Vector3.UP * 1.2, &"rivets", 14)
		Sfx.play(&"sac_burst", global_position)
		return

func _process(delta: float) -> void:
	var burnt_out: bool = Game.flag(flag) == true
	if not burnt_out and not is_open:
		_cough(delta)
	_open = move_toward(_open, 1.0 if burnt_out else spread if sinew and is_open else float(is_open), delta * (3.0 if sinew else 0.7))
	_burn = move_toward(_burn, 1.0 if burnt_out else 0.0, delta * 0.35)
	_petals.set_shader_parameter(&"open", _open)
	_petals.set_shader_parameter(&"burnt", _burn)
	_light.light_color = Color("ff8a2a").lerp(Color("7ab8ff"), smoothstep(0.1, 0.6, _burn))
	_light.light_energy = lerpf(2.4 + 2.5 * WorldFx.pulse + 3.0 * _open, 2.2, _burn)
