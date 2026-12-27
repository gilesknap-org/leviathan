class_name GardenGrazer extends Node3D
# A warden with nothing to defend: it walks a little, puts its head down, walks a little. Its young play round it, and run to look at
# whoever comes. Looks only: nothing here can be hurt or get in the way.

const WALK := 0.9

var stray := 5.0
var young := 0
var _model: Node3D
var _clips: AnimationPlayer
var _home := Vector3.INF
var _to := Vector3.INF
var _rest := 1.0
var _down := false
var _kids: Array[Dictionary] = []
var _tick := 0.0

func _ready() -> void:
	_model = (load("res://models/creatures/warden.glb") as PackedScene).instantiate()
	add_child(_model)
	for p: AnimationPlayer in _model.find_children("*", "AnimationPlayer", true, false):
		_clips = p
	for id: StringName in [&"idle", &"walk"]:
		_clips.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 120.0
	GardenLife.lift(_model, 0.75)
	_clips.play(&"idle")
	for i in young:
		var kid := BiscuitModel.new()
		kid.name = "Young%d" % i
		add_child(kid)
		GardenLife.lift(kid, 0.6)
		kid.top_level = true
		kid.scale = Vector3.ONE * (1.25 - 0.2 * i)
		_kids.append({model = kid, at = Vector3.INF, yaw = 0.0, turn = i * 2.6, near = 0.0, met = false})

## It has found its ground, so it may be left to itself.
func settled() -> bool:
	return _home != Vector3.INF

func _physics_process(delta: float) -> void:
	_tick -= delta
	if _home == Vector3.INF:
		var hit := GardenLife.floor_under(self, global_position, 12.0)
		if not hit:
			return
		global_position = hit.position
		_home = hit.position
		for k in _kids:
			k.at = _home + Vector3(cos(k.turn), 0, sin(k.turn)) * 3.0
			var under := GardenLife.floor_under(self, k.at + Vector3.UP * 3.0, 8.0)
			k.at.y = maxf(under.position.y, GardenLife.water_over(self, under.position) - 0.26 * k.model.scale.y) if under else _home.y
	_graze(delta)
	for k in _kids:
		_play(k, delta)

func _graze(delta: float) -> void:
	if _rest > 0.0:
		_rest -= delta
		if _down and _clips.current_animation == "bow":
			# Head down, and slowly along the grass
			_clips.speed_scale = 0.10 if _clips.current_animation_position > 1.7 and _clips.current_animation_position < 3.3 and _rest > 2.0 else 0.8
		if _rest <= 0.0:
			_clips.speed_scale = 1.0
			var a := randf() * TAU
			_to = _home + Vector3(cos(a), 0, sin(a)) * randf_range(0.4, 1.0) * stray
			_clips.play(&"walk", 0.6)
		return
	var d := (_to - global_position) * Vector3(1, 0, 1)
	var hit := GardenLife.floor_under(self, global_position + Vector3.UP * 1.6, 4.0)
	if d.length() < 0.5 or not hit or hit.normal.y < 0.75:
		_rest = randf_range(9.0, 18.0)
		_down = randf() < 0.8
		_clips.play(&"bow" if _down else &"idle", 0.7)
		if not hit or hit.normal.y < 0.75:
			_to = _home
			global_position = global_position.move_toward(_home, 0.2)
		return
	rotation.y = rotate_toward(rotation.y, atan2(-d.x, -d.z), delta * 0.6)
	global_position += -global_basis.z * WALK * delta
	global_position.y = lerpf(global_position.y, hit.position.y, 1.0 - exp(-8.0 * delta))

## Round and round their mother; then somebody new comes, and that is better.
func _play(k: Dictionary, delta: float) -> void:
	var kid: BiscuitModel = k.model
	var who := GardenLife.friend(k.at)
	var to: Vector3
	var speed := 2.6
	var gap: float = who.global_position.distance_to(k.at) if who else 99.0
	var curious := gap < 11.0 and who.global_position.distance_to(_home) < stray + 12.0
	if curious:
		k.near += delta
		to = who.global_position + (k.at - who.global_position).normalized() * 2.4
		kid.watching = who.eye_position()
		speed = 3.4
	else:
		k.near = 0.0
		k.met = false
		kid.watching = Vector3.INF
		k.turn += delta * (0.75 if fmod(k.turn, 9.0) < 7.0 else 0.25)
		to = global_position + Vector3(cos(k.turn), 0, sin(k.turn)) * 3.2
	var d := (to - k.at) as Vector3
	d.y = 0.0
	if d.length() > (0.5 if curious else 0.15):
		var go := minf(speed, d.length() * 1.6)
		k.at += d.normalized() * go * delta
		k.yaw = lerp_angle(k.yaw, atan2(-d.x, -d.z), 1.0 - exp(-7.0 * delta))
		kid.play(&"run" if go > 1.9 else &"walk", clampf(go / (2.8 if go > 1.9 else 1.1), 0.7, 1.5))
	elif curious:
		var f: Vector3 = who.global_position - k.at
		k.yaw = lerp_angle(k.yaw, atan2(-f.x, -f.z), 1.0 - exp(-5.0 * delta))
		if not k.met:
			k.met = true
			k.near = 0.0
			kid.feel("happy")
			kid.play(&"happy")
			Sfx.play(&"biscuit_happy", k.at)
		elif k.near > 2.0:
			kid.feel("curious")
			kid.play(&"sit")
	var hit := GardenLife.floor_under(self, k.at + Vector3.UP * 1.5, 5.0)
	if not hit:			# the ground has risen over it: up again
		hit = GardenLife.floor_under(self, k.at + Vector3.UP * 5.0, 6.0)
	if hit:
		# Where the water is deeper than its legs are long it paddles
		var ground := maxf(hit.position.y, GardenLife.water_over(self, hit.position) - 0.26 * kid.scale.y)
		k.at.y = lerpf(k.at.y, ground, 1.0 - exp(-14.0 * delta))
	kid.global_transform = Transform3D(Basis(Vector3.UP, k.yaw).scaled(kid.scale), k.at)
