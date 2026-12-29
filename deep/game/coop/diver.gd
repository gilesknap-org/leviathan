class_name CoopDiver extends Node3D
# The other player's body: Marlow's or Moss's suit, going by what their machine says they do. It holds the gear of the
# first-person view, brought to where this body's hands are.

## Where the right wrist is when it holds something, seen from the eye.
const HAND := Vector3(0.13, -0.25, -0.30)
const POSES := {
	wave = Vector3(-0.16, 0.44, -0.12), wait = Vector3(0.02, 0.06, -0.5), five = Vector3(0.1, 0.38, -0.36),
	now = Vector3(0.0, 0.2, -0.36), point = Vector3(0.05, 0.02, -0.52),
}

var who: CoopPartner
var pose := &""
var pose_time := 0.0
var suit: CoopSuit

var _sight := Node3D.new()
var _held: FpModel
var _held_id := &""
var _bones: Skeleton3D
var _grips: Array[int] = [-1, -1]
var _set_back := Vector3.ZERO
var _phase := 0.0
var _stepped := false
var _swing := 0.0
var _kick := 0.0
var _turn := 0.0
## How far the legs point away from the chest, for somebody walking sideways.
var _aside := 0.0
## How far, from 0 to 1, each of these has taken the body over from the clip.
var _flying := 0.0
var _creeping := 0.0
var _climbing := 0.0
## The ladder they are on.
var _ladder: Ladder
var _busy: Array[float] = [0.0, 0.0]
var _going := Vector3.ZERO
var _rope: MeshInstance3D
var _bolt: MeshInstance3D
var _bolt_light := OmniLight3D.new()
var _hum: Node
var _flash := preload("res://core/fx/muzzle.gd").new()
var _roll := 0.0

func setup(partner: CoopPartner, number: int) -> void:
	who = partner
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	suit = CoopSuit.body(number)
	add_child(suit.model())
	suit.shaped.connect(_shape)
	add_child(_sight)
	_flash.setup(false)
	add_child(_flash)
	_rope = Build.part(self, BoxMesh.new(), Build.paint("33312e", 0.8, 0.5))
	_bolt = Build.part(self, BoxMesh.new(), Fx._glow(Color("9fd0ff"), 5.0))
	for m: MeshInstance3D in [_rope, _bolt]:
		m.top_level = true
		m.visible = false
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt_light.light_color = Color("8ecbff")
	_bolt_light.omni_range = 8.0
	_bolt_light.visible = false
	add_child(_bolt_light)

## How strongly to do a thing that goes on or off.
static func _ease(from: float, on: bool, delta: float) -> float:
	return lerpf(from, float(on), 1.0 - exp(-14.0 * delta))

func strike_pose(what: StringName, time: float) -> void:
	pose = what
	pose_time = time

# ---- every frame -------------------------------------------------------

func _process(delta: float) -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		return
	if _flash.visible:
		_flash.advance(delta)
		_flash.global_position = muzzle()
	var view := who.view
	var speed := Vector3(who.velocity.x, 0, who.velocity.z)
	var pace := speed.length()
	pose_time = maxf(pose_time - delta, 0.0)
	if pose_time <= 0.0:
		pose = &""
	var grounded := who.motor.on_ground
	_kick = maxf(_kick - delta * 7.0, 0.0)
	_swing = maxf(_swing - delta * 2.6, 0.0)
	# The body turns after the head, and at once when walking.
	_find_ladder()
	var off := wrapf((_ladder.facing() if _ladder else view.yaw) - _turn, -PI, PI)
	_turn += off * (1.0 - exp(-(9.0 if pace > 0.5 or absf(off) > 0.8 else 1.5) * delta))
	rotation = Vector3(0, _turn, 0)
	_going = Basis(Vector3.UP, _turn).inverse() * speed
	_phase = fmod(_phase + pace * delta * (1.55 if pace > 5.5 else 1.95), TAU)
	_step_sounds(pace, grounded)
	_flying = _ease(_flying, not grounded and not who.down, delta)
	_climbing = _ease(_climbing, _ladder != null and not who.down, delta)
	_creeping = _ease(_creeping, grounded and who.motor.crouched and pace > 0.3 and not who.down, delta)
	_move(pace, delta)
	_equip()
	suit.lit(view.lamp_on)
	for side in 2:
		_busy[side] = _ease(_busy[side], not _place(side).is_empty(), delta)

## The clip for the whole body, and how fast.
func _move(pace: float, delta: float) -> void:
	var back := 1.0
	var aside := 0.0
	if pace > 0.3:
		aside = atan2(-_going.x, -_going.z)
		if absf(aside) > 1.75:
			back = -1.0
			aside = wrapf(aside - PI, -PI, PI)
	_aside = lerpf(_aside, clampf(aside, -1.1, 1.1), 1.0 - exp(-10.0 * delta))
	if who.down:
		suit.play(&"downed")
	elif _helping():
		suit.play(&"revive")
	elif who.motor.crouched:
		suit.play(&"crouch")
	elif pace < 0.3 or not who.motor.on_ground:
		suit.play(&"idle")
	else:
		var clip := &"walk" if pace < 2.6 else &"run"
		suit.play(clip, back * pace / float(suit.info[String(clip)].speed))

## Bent over the other player, who lies in front of them.
func _helping() -> bool:
	var other := Pair.partner_of(who)
	return other != null and not Pair.is_up(other) and who.velocity.length() < 0.3 and who.view.pitch < -0.3 and _kick <= 0.0 \
			and other.global_position.distance_to(who.global_position) < CoopPeople.HELP_REACH

# ---- on top of the clip ------------------------------------------------

func _shape() -> void:
	if not is_instance_valid(who) or not who.is_inside_tree():
		return
	if who.down:
		_hold()
		_lines()
		return
	var view := who.view
	var gaze := Basis.from_euler(Vector3(view.pitch, view.yaw - _turn, 0))
	if absf(_aside) > 0.01 and _flying < 0.99:
		suit.turn("hips", Basis(Vector3.UP, _aside))
		suit.turn("spine", Basis(Vector3.UP, -_aside))
	if not _helping():
		suit.turn("spine", Basis(Vector3.RIGHT, view.pitch * 0.15))
		suit.turn("chest", Basis(Vector3.RIGHT, view.pitch * 0.15))
		suit.look("head", Basis.from_euler(Vector3(view.pitch * 0.9, view.yaw - _turn, 0)))
	_sight.transform = Transform3D(gaze, suit.at("neck").origin + Vector3(0, suit.info.eye_height - suit.rest("neck").origin.y, _kick * 0.05))
	_hold()
	_legs()
	for side in 2:
		var place := _place(side)
		if place:
			suit.reach(&"arm", side, place[0], Vector3(side - 0.5, -0.8, 0.6), _busy[side])
			suit.hold(side, place[1], _busy[side], side == 1 or not pose)
	_lines()

## The nearest, while their machine says they climb.
func _find_ladder() -> void:
	if who.motor.mode != PlayerMotor.Mode.LADDER:
		_ladder = null
	elif not _ladder:
		var near := 2.5
		for l: Ladder in get_tree().get_nodes_in_group(&"ladder"):
			var gap := l.line(clampf(l.to_local(who.global_position).y, 0.0, l.size.y)).distance_to(who.global_position)
			if gap < near:
				near = gap
				_ladder = l

## Where a hand or foot has hold of the ladder.
func _rung(side: int, above: float, apart: float) -> Vector3:
	var grip := _ladder.grip(side, _ladder.to_local(who.global_position).y, above)
	var x := (side * 2.0 - 1.0) * (apart if _ladder.rungs else apart * 0.3)
	return to_local(_ladder.to_global(Vector3(_ladder.holds.x + x, grip.y, _ladder.holds.y + 0.1 * sin(grip.x * PI))))

func _legs() -> void:
	for side in 2:
		var x := side * 2.0 - 1.0
		if _ladder and _climbing > 0.01:
			var sole := suit.at("foot_r" if side else "foot_l").basis
			suit.reach(&"leg", side, _rung(1 - side, Climbing.FEET, 0.12) + Vector3(0, 0.1, 0.12), Vector3(x * 0.5, 0.2, -1), _climbing)
			suit.keep_foot(side, sole)
			continue
		if _creeping > 0.01:
			var t := _phase * 1.3 + side * PI
			var way := _going.normalized()
			var foot := suit.limb("foot", side) + (way * cos(t) * 0.2 + Vector3.UP * maxf(sin(t), 0.0) * 0.12) * _creeping
			var sole := suit.at("foot_r" if side else "foot_l").basis
			suit.reach(&"leg", side, foot, Vector3(x * 0.3, 0.1, -1))
			suit.keep_foot(side, sole)
		if _flying > 0.01:
			var hip := suit.limb("thigh", side)
			var t := Time.get_ticks_msec() * 0.0021 + side * 2.0
			var drop := suit.leg * (0.72 if side else 0.9)
			suit.reach(&"leg", side, hip + Vector3(x * 0.03, -drop, (0.02 if side else 0.16) + sin(t) * 0.04), Vector3(x * 0.2, 0.1, -1), _flying)

## Where the wrist belongs and which way the hand looks, or nothing when the clip may have the arm.
func _place(side: int) -> Array:
	var x := side * 2.0 - 1.0
	var shoulder := suit.limb("upperarm", side)
	if side == 0 and pose:
		var t := Time.get_ticks_msec() / 1000.0
		var to: Vector3 = POSES[String(pose)]
		match pose:
			&"wave": to.x += sin(t * 11.0) * 0.14
			&"now": to.y += 0.3 * absf(sin(t * PI))
			&"point": to = _sight.basis * to
		return [shoulder + to, Basis.from_euler(Vector3(0.0 if pose == &"point" else 1.2, 0, 0))]
	if who.down or _helping():
		return []
	if _ladder and not _ladder.rungs and _ladder.holds.y > 0.0:
		# A fist round a rope: upright, as round a handle, the rope running through it, and no higher than these arms reach. The ladder
		# in the shaft, which draws its own rungs, has them where every ladder has
		return [_rung(side, Climbing.HANDS, 0.0) + Vector3(x * 0.03, -0.2, 0.045), Basis.IDENTITY]
	if _ladder:
		return [_rung(side, Climbing.HANDS, ClimbingHands.APART) + Vector3(0, -0.06, 0.05), Basis.from_euler(Vector3(1.1, 0, 0))]
	if who.flags & CoopPartner.HOOK and side == 0:
		var way := (to_local(who.hook_at) - shoulder).normalized()
		return [shoulder + way * 0.5, _toward(way)]
	var rope := _rope_way()
	if rope and (side == 0 or not _held):
		var grip: Dictionary = CoopLine.current.grips[Pair.slot_of(who)]
		var along := (0.3 if side else 0.48) + (0.1 * sin(_phase_of_winch() + side * PI) if grip.reel != 0.0 else 0.0)
		return [Vector3(x * 0.03, CoopLine.belt(who), -0.12) + rope * along, _toward(rope)]
	if not _held or who.flags & CoopPartner.MENU or (_held_id == &"spanner" and side == 0):
		return []
	if who.flags & CoopPartner.RELOADING and side == 0:
		return [_sight.transform * Vector3(-0.04, -0.38 + sin(Time.get_ticks_msec() * 0.012) * 0.06, -0.3), _sight.basis]
	var hand := _sight.transform * (HAND if side else Vector3(-0.02, -0.24, -0.52))
	if _bones and _grips[side] >= 0:
		hand = to_local((_bones.global_transform * _bones.get_bone_global_pose(_grips[side])).origin)
	return [hand, _sight.basis * _held.transform.basis.orthonormalized() if side else _sight.basis]

static func _phase_of_winch() -> float:
	return Time.get_ticks_msec() * 0.008

static func _toward(way: Vector3) -> Basis:
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK)

## Which way the Line goes from the belt of somebody braced, hanging or at the winch.
func _rope_way() -> Vector3:
	var line := CoopLine.current
	var slot := Pair.slot_of(who)
	if not is_instance_valid(line) or not line.strung() or not line.holds(slot) or line.points.size() < 2:
		return Vector3.ZERO
	var grip: Dictionary = line.grips[slot]
	if not (grip.hanging or grip.braced or grip.reel != 0.0):
		return Vector3.ZERO
	var next: Vector3 = line.points[1] if line.ends[0] == "@%d" % slot else line.points[-2]
	return (to_local(next) - Vector3(0, CoopLine.belt(who), 0)).normalized()

# ---- weapons -----------------------------------------------------------

func _equip() -> void:
	if who.weapon != _held_id:
		_held_id = who.weapon
		if _held:
			_held.queue_free()
			_held = null
		if _held_id and FpModel.find_model(_held_id):
			_held = FpModel.new()
			_sight.add_child(_held)
			_held.setup(_held_id, true)
			_find_grips()
	if who.flags & CoopPartner.SWING and _swing <= 0.0:
		_swing = 1.0
		Sfx.play(&"spanner_swing", who.aim_point())

func _hold() -> void:
	if _held:
		_held.visible = not who.down and not _ladder
		var t := sin(_swing * PI)
		_held.transform = Transform3D(Basis.from_euler(Vector3(-t * 1.2 + _kick * 0.1, t * 0.9, 0)), _set_back + Vector3(0.0, 0.06 * t, _kick * 0.06))

## The gear is modelled round a pair of hands. Bring its right one to where this body's right
## hand can be, and let both arms reach for the hands it was made for.
func _find_grips() -> void:
	_bones = null
	_grips = [-1, -1]
	_set_back = Vector3(0, 0, -0.06)
	var found := _held.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	_bones = found[0]
	_grips = [_bones.find_bone("hand_l"), _bones.find_bone("hand_r")]
	if _grips[1] >= 0:
		_set_back = HAND - _held.global_transform.affine_inverse() * _bones.global_transform * _bones.get_bone_global_pose(_grips[1]).origin

func muzzle() -> Vector3:
	return _held.muzzle.global_position if _held and _held.muzzle else who.eye_position() + who.view.forward() * 0.6

## Their gun went off. Tracers and holes come over by themselves; this is the body and the bang.
func shoot(id: StringName) -> void:
	_kick = 1.0
	if id in [&"rivet_gun", &"breacher"]:
		_roll = fmod(_roll + 0.618, 1.0)
		_flash.fire(_roll, 1.9 if id == &"breacher" else 1.0)
		_flash.global_position = muzzle()
	Sfx.play(StringName(String(id).trim_suffix("_gun") + "_fire"), muzzle())

func _lines() -> void:
	var beam: bool = who.flags & CoopPartner.BEAM != 0
	_rope.visible = who.flags & CoopPartner.HOOK != 0
	_bolt.visible = beam and randf() > 0.15
	_bolt_light.visible = beam
	if beam and not is_instance_valid(_hum):
		_hum = Sfx.loop(&"arc_lance_loop", self)
	elif not beam and is_instance_valid(_hum):
		_hum.queue_free()
	if _rope.visible:
		_stretch(_rope, to_global(suit.limb("hand", 0)), who.hook_at, 0.012)
	if beam:
		var from := muzzle()
		var end := who.eye_position() + who.view.forward() * 11.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(who.eye_position(), end, Layers.WORLD))
		if hit:
			end = hit.position
		_stretch(_bolt, from, end + Vector3(randf(), randf(), randf()) * 0.1, 0.03)
		_bolt_light.global_position = from.lerp(end, 0.4)
		_bolt_light.light_energy = randf_range(1.4, 3.0) * (0.26 if Settings.on(&"reduce_motion") else 1.0)

func _stretch(m: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var gap := from.distance_to(to)
	if gap > 0.05:
		m.global_transform = Transform3D(Fx._facing(to - from).scaled_local(Vector3(width, width, gap)), (from + to) * 0.5)

func _step_sounds(pace: float, grounded: bool) -> void:
	var up := sin(_phase * 2.0) > 0.0
	if up == _stepped:
		return
	_stepped = up
	if not up or pace < 1.0 or not grounded or who.down:
		return
	var ray := PhysicsRayQueryParameters3D.create(who.global_position + Vector3.UP * 0.3, who.global_position + Vector3.DOWN * 0.6, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var kind := &"water" if who.motor.water else (Surfaces.of(hit.collider) if hit else &"metal")
	Sfx.play(StringName("step_%s%s" % [kind, "_run" if pace > 5.5 else ""]), who.global_position, -8.0 if pace < 3.0 else -3.0)
