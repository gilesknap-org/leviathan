class_name Grapple extends Node3D
# The hook: hauls Marlow to anchor points, yanks small things off their feet, tears off plates.

const CONE := 9.0
const FLIGHT := 70.0

enum Phase { IDLE, FLYING, ATTACHED, RETURN }

var arsenal: Arsenal
var cooldown := 0.0
var phase := Phase.IDLE

var _target: Node3D
var _at := Vector3.ZERO
var _head := Vector3.ZERO
var _rope := MeshInstance3D.new()
var _hook := MeshInstance3D.new()
var _attached := 0.0

func setup(owner_arsenal: Arsenal) -> void:
	arsenal = owner_arsenal
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var cable := BoxMesh.new()
	_rope.mesh = cable
	_rope.material_override = Build.paint("33312e", 0.8, 0.5)
	_hook.mesh = Build.tube(0.0, 0.05, 0.16)
	_hook.material_override = Build.paint("8c8f92", 0.9, 0.35)
	for m: MeshInstance3D in [_rope, _hook]:
		m.visible = false
		add_child(m)

## What the hook would catch right now, for the HUD and for firing.
func candidate() -> Node3D:
	var player := arsenal.player
	var eye := player.view.aim_origin()
	var ahead := player.view.forward()
	var best: Node3D
	var least := CONE
	for node: Node3D in get_tree().get_nodes_in_group(&"grapple_point") + get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node.is_in_group(&"enemy")
		if enemy and not node.can_hook():
			continue
		if not enemy and not node.enabled:
			continue
		var point: Vector3 = node.hook_point() if enemy else node.global_position
		var to := point - eye
		if to.length() > arsenal.info(&"grapple").reach * (0.65 if enemy else 1.0) or to.length() < 1.8:
			continue
		var off := rad_to_deg(ahead.angle_to(to.normalized()))
		if off < least and _sees(eye, point):
			least = off
			best = node
	return best

func _sees(eye: Vector3, point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, point, Layers.WORLD)
	var hit := arsenal.player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit or hit.position.distance_to(point) < 0.7

func fire() -> void:
	var player := arsenal.player
	if player.motor.mode == PlayerMotor.Mode.HOOK:
		player.motor.stop_hook()
		return
	if not Game.loadout.has_weapon(&"grapple") or cooldown > 0.0 or phase != Phase.IDLE:
		return
	_target = candidate()
	var eye := player.view.aim_origin()
	if _target:
		_at = _point()
	else:
		var ray := PhysicsRayQueryParameters3D.create(eye, eye + player.view.forward() * 14.0, Layers.WORLD)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		_at = hit.position if hit else ray.to
	phase = Phase.FLYING
	_head = _origin()
	cooldown = arsenal.info(&"grapple").interval
	arsenal.hands.gesture(&"grapple", 0.5)
	Sfx.play(&"grapple_fire")
	Settings.rumble(0.3, 0.4, 0.08)
	Game.make_noise(player.global_position, 10.0, player)

func _point() -> Vector3:
	return _target.hook_point() if _target.is_in_group(&"enemy") else _target.global_position

func _origin() -> Vector3:
	if arsenal.hands.shown == &"grapple":
		return arsenal.hands.muzzle_position()
	return arsenal.player.view.camera.global_transform * Vector3(-0.24, -0.2, -0.4)

func tick(delta: float) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	match phase:
		Phase.FLYING:
			if is_instance_valid(_target):
				_at = _point()
			_head = _head.move_toward(_at, FLIGHT * delta)
			if _head.distance_to(_at) < 0.1:
				_catch()
		Phase.ATTACHED:
			_attached += delta
			if is_instance_valid(_target):
				_head = _point()
			var hauling := arsenal.player.motor.mode == PlayerMotor.Mode.HOOK
			if not hauling and _attached > 0.35:
				phase = Phase.RETURN
		Phase.RETURN:
			_head = _head.move_toward(_origin(), FLIGHT * 1.4 * delta)
			if _head.distance_to(_origin()) < 0.6:
				phase = Phase.IDLE
				Sfx.play(&"grapple_return", null, -6.0)

func _catch() -> void:
	_attached = 0.0
	if not is_instance_valid(_target):
		phase = Phase.RETURN
		Sfx.play(&"grapple_miss", _at)
		Fx.burst(&"sparks", _at, Vector3.UP, 0.6)
		return
	phase = Phase.ATTACHED
	Settings.rumble(0.2, 0.7, 0.12)
	Sfx.play(&"grapple_hit", _at)
	if _target.is_in_group(&"enemy"):
		var data := arsenal.info(&"grapple")
		var pull := (_origin() - _at).normalized()
		var hit := Hit.make(data.damage, data.hit_kind, arsenal.player, _at, pull, data.force)
		hit.stagger = data.stagger
		_target.hooked(hit)
		arsenal.player.view.add_trauma(0.25)
	else:
		arsenal.player.motor.start_hook(_at)
		if _target.has_signal("hooked"):
			_target.emit_signal("hooked")

func _process(_delta: float) -> void:
	var out := phase != Phase.IDLE
	_rope.visible = out
	_hook.visible = out
	if not out:
		return
	var from := _origin()
	var gap := from.distance_to(_head)
	if gap < 0.05:
		return
	var facing := Fx._facing(_head - from)
	_rope.global_transform = Transform3D(facing.scaled_local(Vector3(0.012, 0.012, gap)), (from + _head) * 0.5)
	_hook.global_transform = Transform3D(facing * Basis(Vector3.RIGHT, -PI / 2), _head)
