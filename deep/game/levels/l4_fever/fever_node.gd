class_name FeverNode extends Node3D
# An infected node: shut while any of its feeders live, then open, then burnt by the player. l4_fever.gd listens for the
# flag and lets the cure run outwards. Feeders are FeverFeeder children, or any in group `feeders`.

@export var flag := &""
## Group name its feeders carry.
@export var feeders := &""
@export var hold := 2.6

signal opened
signal burnt

const HERE := "res://levels/l4_fever/"
var is_open := false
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
	Game.set_objective("Burn out the node")
	opened.emit()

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
	if _dry > 0.0 or not Game.level or not Game.level.player or Game.in_combat():
		return
	_dry = 4.0
	# Of two, either: the host knows what both carry
	var dry := Coop.players().filter(func(who: Player) -> bool:
		var load_ := Coop.supplies(who)
		return who.alive and who.global_position.distance_to(global_position) <= 16.0 and absf(who.global_position.y - global_position.y) <= 5.0 \
			and int(load_.loaded.get(&"rivet_gun", 0)) + int(load_.loaded.get(&"breacher", 0)) + int(load_.reserve.get("rivets", 0)) + int(load_.reserve.get("shells", 0)) == 0)
	if left() == 0 or dry.is_empty() or Coop.guest:
		return
	var p: Player = dry[0]
	_dry = 20.0
	var way := (p.global_position - global_position) * Vector3(1, 0, 1)
	Pickup.drop(get_parent(), global_position + way.normalized() * minf(way.length() * 0.6, 2.4) + Vector3.UP * 1.2, &"rivets", 14)
	Sfx.play(&"sac_burst", global_position)

func _process(delta: float) -> void:
	var burnt_out: bool = Game.flag(flag) == true
	if not burnt_out and not is_open:
		_cough(delta)
	_open = move_toward(_open, 1.0 if is_open or burnt_out else 0.0, delta * 0.7)
	_burn = move_toward(_burn, 1.0 if burnt_out else 0.0, delta * 0.35)
	_petals.set_shader_parameter(&"open", _open)
	_petals.set_shader_parameter(&"burnt", _burn)
	_light.light_color = Color("ff8a2a").lerp(Color("7ab8ff"), smoothstep(0.1, 0.6, _burn))
	_light.light_energy = lerpf(2.4 + 2.5 * WorldFx.pulse + 3.0 * _open, 2.2, _burn)
