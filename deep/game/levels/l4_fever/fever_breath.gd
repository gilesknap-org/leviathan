class_name FeverBreath extends TriggerVolume
# Moving air on the level's breath. In: a column rises from the pit, spreads under the vault and carries anyone in the air
# outwards, and wind runs clockwise along the gallery. Out: the gallery wind turns round and the pit draws down.
# Position is the middle of the column at floor height; `size` is the whole place the wind blows in.

## Radius of the rising column, how deep it starts, and how high it lifts, from this node.
@export var column := 6.0
@export var depth := 14.0
@export var lift := 17.0
@export var rise := 10.0
## Ring in which the wind runs round: inner and outer radius, lowest and highest. Zero for none.
@export var ring := Vector2(20, 34)
@export var ring_height := Vector2(8, 22)
@export var ring_speed := 13.0
## Sideways speed given to anyone who has reached the top of the column.
@export var spread := 8.5

signal turned(way: int)

## -1 out, 0 still, 1 in; eased between.
static var flow := 0.0
static var travel := 0.0
static var _frame := -1

var _way := 0
var _player: Player
var _floating := 0.0
var _wisps: ShaderMaterial
var _hum: AudioStreamPlayer3D

static func _advance(delta: float) -> void:
	if _frame == Engine.get_physics_frames() or not WorldFx.current or WorldFx.current.breath_period <= 0.0:
		return
	_frame = Engine.get_physics_frames()
	var turn := cos(WorldFx.current.time * TAU / WorldFx.current.breath_period)
	flow = signf(turn) * smoothstep(0.42, 0.66, absf(turn))
	travel += flow * delta

func _ready() -> void:
	flow = 0.0
	if DisplayServer.get_name() != "headless":
		_make_wisps()
	_hum = FeverSound.loop("wind", self, -80.0, 26.0)

## Each machine carries its own.
func _entered(player: Player) -> void:
	if Coop.mine(player):
		_player = player

func _left(p: Player) -> void:
	if not Coop.mine(p):
		return
	_player = null
	Game.hearing_scale = 1.0

func _physics_process(delta: float) -> void:
	_advance(delta)
	var way := int(signf(flow)) if absf(flow) > 0.5 else 0
	if way != _way:
		_way = way
		turned.emit(way)
		if way:
			FeverSound.once("breath_in" if way > 0 else "breath_out", self, 0.0, 30.0)
			_shake_off()
	if _hum:
		_hum.volume_db = lerpf(-60.0, -7.0, sqrt(absf(flow)))
		_hum.pitch_scale = 1.0 + 0.12 * flow
	if _wisps:
		_wisps.set_shader_parameter(&"flow", flow)
		_wisps.set_shader_parameter(&"travel", travel)
	if is_instance_valid(_player):
		Game.hearing_scale = lerpf(1.0, 0.4, absf(flow))
		_carry(_player, delta)

func _carry(p: Player, delta: float) -> void:
	var m := p.motor
	if m.mode in [PlayerMotor.Mode.MANTLE, PlayerMotor.Mode.LADDER, PlayerMotor.Mode.HOOK]:
		return
	var at := p.global_position - global_position
	var flat := Vector2(at.x, at.z)
	var r := flat.length()
	var out := Vector3(at.x, 0, at.z) / maxf(r, 0.1)
	var v := p.velocity
	if r < column and at.y < lift and at.y > -depth - 1.0:
		if flow > 0.05:
			# Lifts off the ground as soon as the player hops, and stands in for the hop once it is strong
			if not m.on_ground or flow > 0.8:
				var top := smoothstep(lift, lift - 5.0, at.y)
				v.y = move_toward(v.y, rise * flow * top + 0.5, 46.0 * delta)
				m.body.floor_snap_length = 0.0
				_floating = 4.0
		elif flow < -0.05 and not m.on_ground:
			v.y = maxf(v.y, -11.0)                # drawn down, never dropped
	elif _floating > 0.0 and not m.on_ground and at.y > 5.0:
		# Out over the hall: the air goes outwards and the fall is slow
		var aim := out
		var wish := Vector3(v.x, 0, v.z)
		if wish.length() > 2.0:
			aim = (out + wish.normalized() * 1.2).normalized()
		v = Vector3(move_toward(v.x, aim.x * spread, 26.0 * delta), maxf(v.y, -2.2), move_toward(v.z, aim.z * spread, 26.0 * delta))
	if m.on_ground:
		_floating = 0.0
	else:
		_floating = maxf(_floating - delta, 0.0)
	if ring_speed > 0.0 and r > ring.x and r < ring.y and at.y > ring_height.x and at.y < ring_height.y and absf(flow) > 0.05 and _floating <= 0.0:
		var along := Vector3(-out.z, 0, out.x) * signf(flow)      # clockwise from above when she breathes in
		var speed := v.dot(along)
		if m.on_ground:
			v += along * 5.0 * absf(flow) * delta
		else:
			if speed < ring_speed:
				v += along * minf(24.0 * absf(flow) * delta, ring_speed - speed)
			v.y += 7.0 * absf(flow) * delta
			v -= out * maxf(v.dot(out), 0.0) * minf(3.0 * delta, 1.0)      # follows the curve
	p.velocity = v

## The first gust takes the climbers off the walls.
func _shake_off() -> void:
	var box := AABB(global_position - size * 0.5, size)
	for e: Node in get_tree().get_nodes_in_group(&"enemy"):
		if e is Skitter and e.alive and e._climbing and box.has_point(e.global_position):
			e.stagger()

func _make_wisps() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var kind := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in 520:
		var rising := i % 5 < 2 or ring_speed <= 0.0
		var k := Color(g.randf(), g.randf(), g.randf(), g.randf())
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(Vector3.ZERO); c.append(k); uv.append(q); kind.append(Vector2(1.0 if rising else 0.0, 0))
		var b := i * 4
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = kind; a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_wisps = ShaderMaterial.new()
	_wisps.shader = load("res://levels/l4_fever/wisps.gdshader")
	_wisps.set_shader_parameter(&"column", Vector3(column * 0.92, depth, lift))
	_wisps.set_shader_parameter(&"ring", Vector4(ring.x, ring.y, ring_height.x, ring_height.y))
	_wisps.set_shader_parameter(&"rise", rise)
	_wisps.set_shader_parameter(&"ring_speed", ring_speed)
	var m := MeshInstance3D.new()
	m.name = "Wisps"
	m.mesh = mesh
	m.material_override = _wisps
	m.custom_aabb = AABB(-size * 0.5, size)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
