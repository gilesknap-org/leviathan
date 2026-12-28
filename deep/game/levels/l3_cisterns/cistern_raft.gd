class_name CisternRaft extends AnimatableBody3D
# A floating thing to stand on: a broad glowing cap that has come loose. Rides the tide, dips under a landing.

@export var radius := 1.9
## Height of its rim over the water.
@export var ride := 0.3
@export var tint := 0.4
@export var tidal := true

## So much higher than the tide has it: PairLocks.
var lift := 0.0

var _base := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _phase := 0.0
var _look: Node3D
var _pad := TriggerVolume.new()
## Goes on below the raft for players only, so that whoever swims against it stays at its edge, where Jump finds it, and does not
## slip under. Enemies and bullets pass as if it were not there; acid bursts on it, and a mark set by pointing stops at it.
var _collar := AnimatableBody3D.new()
## Ids of the players it lets through. Asking the body itself is an error once one of them has left the game.
var _passing: Array[int] = []

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	sync_to_physics = false
	collision_layer = Layers.WORLD
	collision_mask = 0
	add_to_group(&"nav_ignore")
	# Goes by the tide, whose clock two machines share
	add_to_group(&"coop_local")
	set_meta(&"surface", &"flesh")

func _ready() -> void:
	_base = position.y
	_phase = position.x * 1.7 + position.z
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = radius * 0.94
	disc.height = 0.5
	shape.shape = disc
	shape.position.y = -0.25
	add_child(shape)
	_collar.sync_to_physics = false
	_collar.collision_layer = Layers.ENEMY
	_collar.collision_mask = 0
	_collar.add_to_group(&"nav_ignore")
	# Goes with the raft, on each machine: the host must not place it as well
	_collar.add_to_group(&"coop_local")
	var below := CollisionShape3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = disc.radius
	ring.height = 1.6
	below.shape = ring
	below.position.y = -1.2
	_collar.add_child(below)
	add_child(_collar)
	_look = Node3D.new()
	add_child(_look)
	var cap := MeshInstance3D.new()
	cap.mesh = cap_mesh(radius)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://levels/l3_cisterns/cap.gdshader")
	mat.set_shader_parameter("tint", tint)
	cap.material_override = mat
	cap.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_look.add_child(cap)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_phase * 10.0)
	var hair := []
	for i in 34:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.85
		hair.append([Vector3(cos(a) * r, -0.2, sin(a) * r), rng.randf_range(0.5, 1.7), 6])
	var threads := MeshInstance3D.new()
	threads.mesh = CisternThreads.mesh(hair, 3)
	threads.material_override = CisternThreads.material(0.7)
	threads.extra_cull_margin = 2.0
	_look.add_child(threads)
	var glow := OmniLight3D.new()
	glow.light_color = Color("22a8ff").lerp(Color("30ffb0"), tint)
	glow.light_energy = 0.9
	glow.omni_range = radius * 2.6
	glow.position.y = 0.7
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 32.0
	add_child(glow)
	_pad.size = Vector3(radius * 1.4, 0.8, radius * 1.4)
	_pad.position.y = 0.4
	_pad.add_to_group(&"coop_local")
	add_child(_pad)
	_pad.player_entered.connect(func(p: Player) -> void: _dip_speed -= clampf(-p.velocity.y * 0.12, 0.25, 0.9))
	_ride(0.0)
	# Whatever may stop the raft itself, whoever is under it is let through
	get_tree().physics_frame.connect(_let_all_through)

func _physics_process(delta: float) -> void:
	_ride(delta)

func _let_all_through() -> void:
	if is_inside_tree():
		for player: Player in get_tree().get_nodes_in_group(&"player"):
			_let_through(player)

## A soft thing: whoever is under it comes up through it. Otherwise the falling tide would press them into the rock.
func _let_through(player: Player) -> void:
	var off := player.global_position - global_position
	var id := player.get_instance_id()
	var through := id in _passing
	if through and (off.y > -0.35 or Vector2(off.x, off.z).length() > radius + 0.45):
		_passing.erase(id)
		remove_collision_exception_with(player)
		_collar.remove_collision_exception_with(player)
	elif not through and off.y < -0.9 and Vector2(off.x, off.z).length() < radius - 0.2:
		_passing.append(id)
		add_collision_exception_with(player)
		_collar.add_collision_exception_with(player)

func _ride(delta: float) -> void:
	var load_ := 0.07 if _pad.has_player() else 0.0
	_dip_speed += ((-load_ - _dip) * 30.0 - _dip_speed * 4.0) * delta
	_dip += _dip_speed * delta
	var time := WorldFx.current.time if WorldFx.current else 0.0
	position.y = _base + lift + (WorldFx.tide if tidal else 0.0) + ride + _dip + sin(time * 0.9 + _phase) * 0.03
	_look.rotation = Vector3(sin(time * 0.7 + _phase) * 0.02, 0, cos(time * 0.55 + _phase) * 0.02 + _dip * 0.2)

## A shallow dish with a turned-up, wavy rim. UV: angle, 0 centre to 1 rim to 2 underneath.
static func cap_mesh(r: float, seg := 48) -> ArrayMesh:
	var profile := [Vector2(0, 0.0), Vector2(0.3, 0.005), Vector2(0.6, 0.0), Vector2(0.85, 0.02), Vector2(0.96, 0.09), Vector2(1.03, 0.17), Vector2(1.0, 0.10), Vector2(0.86, -0.12), Vector2(0.55, -0.32), Vector2(0.2, -0.42), Vector2(0, -0.44)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size():
		for i in seg + 1:
			var a := TAU * i / seg
			var p: Vector2 = profile[j]
			var wave := 1.0 + p.x * (0.035 * sin(a * 5.0) + 0.025 * sin(a * 9.0 + 1.0))
			var lift := 0.03 * sin(a * 7.0) * smoothstep(0.8, 1.0, p.x)
			st.set_uv(Vector2(float(i) / seg, 2.0 * j / (profile.size() - 1)))
			st.add_vertex(Vector3(cos(a) * p.x * r * wave, p.y + lift, sin(a) * p.x * r * wave))
	for j in profile.size() - 1:
		for i in seg:
			var a := j * (seg + 1) + i
			var b := a + seg + 1
			for k: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()
