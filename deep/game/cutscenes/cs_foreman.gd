extends "res://cutscenes/own_eyes.gd"
# Somebody is still at work with his face to the wall. He hears his name, stops, and turns out to be the size
# of a lorry; the small man inside it says the only thing he has left. Then it is not him any more.
# An actor plays him. The real one is hidden, and stands where the actor stopped when the scene gives back control.
# Two of the great arches meet before his cave, a pace and a half above the floor, and leave a gate 2.5 m wide between
# their ends: whoever is to be seen in there is seen through it. He is as wide as that himself, so nobody sees him pass.

const AT_WALL := Vector3(0.1, -36, -22.2)
const STOPS := Vector3(1.55, -36, -13.4)
## Three strides of his short of where he stops, and what he still rolls on after the last of them.
const STRIDE := 0.945
const ROLL := 0.42
const COMES := STOPS + Vector3.FORWARD * (STRIDE * 3.0 + ROLL)
## Where Marlow and Moss call from, and where they have backed away to.
const CALL: Array[Vector3] = [Vector3(0.4, -36, -6.9), Vector3(-1.85, -36, -6.2)]
const MARKS: Array[Vector3] = [Vector3(0.8, -35.95, -5.4), Vector3(-1.2, -35.95, -5.0)]

var _boss: Foreman
var _dunmore: Actor
var _face: Node3D
var _nod: Nod
var _feet: Tread
var _arms: Tendrils
var _cutting := true
var _spark := 0.0
var _saw: Node
var _glare: OmniLight3D
## How far Marlow has a hand up against the light.
var _shield := 0.0
var _guns: Array[Dictionary] = []

func _init() -> void:
	pauses = {&"fore_01": 4.1, &"fore_02": 11.9}
	tail = 4.3

func _direct() -> void:
	var mine := Coop.number(marlow())
	for child in Game.level.get_node("Play/FightForeman").get_children():
		if child is Foreman:
			_boss = child
			_boss.hide()
	_dress_him()
	var disc := BoneSpin.new()
	disc.bone = _dunmore.skeleton.find_bone("cutter")
	disc.rate = 4.0
	_dunmore.skeleton.add_child(disc)
	var beam := _headlamp(_dunmore, 9.0, 24.0)
	beam.position = Vector3(0.31, 3.2, -1.05)
	beam.rotation_degrees.x = -9.0
	var front := lamp(Vector3(-1.5, 2.3, -3.0), Color("ffc890"), 0.0, 5.5, _dunmore)
	_saw = loop(&"foreman_saw", _dunmore, 2.0)

	var people: Array[CoopExtra] = [me(CALL[0], 0.0), other(CALL[1], -8.0)]
	var caller: CoopExtra
	for p in people:
		if not p:
			continue
		p.hide()
		p.look(_face)
		p.position = CALL[p.number] + Vector3(0.75, 0, 2.3) if p.number == 0 else CALL[p.number]
		if p.number == 0:
			caller = p
			p.suit.shaped.connect(_hand_up.bind(p))
		_gun(p, Game.loadout.current if p == people[0] else (Coop.people.theirs.current if Coop.together() else &"rivet_gun"))

	var turn := after(&"fore_01", 1.35)
	var hit := turn + 3.75
	var come := hit + 2.5
	var halt := come + 2.1
	var face := halt + 1.55
	var gone := after(&"fore_02", 0.45)
	# Something is still running, back there.
	var eye := marlow().view.camera
	var cave := Vector3(0.2, -34.2, -20.0)
	var ahead := -eye.global_basis.z
	var towards := (cave - eye.global_position).normalized()
	var first := eye.global_position + (ahead if ahead.dot(towards) > -0.2 else towards) * 10.0
	shot(0.0, eye.global_position, first, {look_to = cave, fov = eye.fov, fov_to = eye.fov - 10.0, ease = -2.2})
	# Marlow comes up to the edge of the light and calls into it.
	shot(2.3, Vector3(-0.45, -35.1, -3.0), Vector3(0.0, -34.2, -12.0), {to = Vector3(-1.05, -35.2, -3.3), fov = 45.0, fov_to = 42.0, ease = 1.0})
	act(2.3, func() -> void:
		for p in people:
			if p:
				p.show()
		caller.walk(PackedVector3Array([CALL[0]])))
	# From where he stands, whoever calls is a spark in the dark, and the blade runs down.
	shot(on(&"fore_01", 1.2), Vector3(-1.82, -34.5, -23.4), Vector3(0.1, -34.75, -9.0), {to = Vector3(-1.72, -34.75, -23.3), fov = 46.0, fov_to = 42.0, ease = 1.0})
	act(on(&"fore_01", 1.75), func() -> void:
		_cutting = false
		disc.rate = 0.0
		if is_instance_valid(_saw):
			_saw.queue_free()
		Sfx.play(&"steam", AT_WALL + Vector3.UP * 2.0, 2.0)
		Fx.burst(&"steam", _dunmore.global_transform * Vector3(0.3, 2.9, 0.7), Vector3.UP, 0.8))
	light(on(&"fore_01", 1.2), turn - 0.25, CALL[0] + Vector3(-1.0, 1.9, -1.6), Color("ffd9a8"), 1.6, 3.6)
	# He turns, and there is a great deal of him to turn.
	shot(turn - 0.25, Vector3(2.2, -35.25, -18.55), Vector3(0.2, -34.2, -22.0), {to = Vector3(2.35, -35.3, -18.1), look_to = Vector3(0.15, -34.15, -21.9), fov = 58.0, ease = 1.0})
	light(turn - 0.25, hit, Vector3(3.3, -32.7, -19.4), Color("ffe0b0"), 2.6, 7.0)
	act(turn, _turn_round)
	sound(turn + 0.1, &"metal_groan", _dunmore, 0.0)
	# His lamp finds Marlow.
	shot(hit, Vector3(0.2, -34.35, -9.6), Vector3(0.45, -34.35, -6.0), {to = Vector3(0.1, -34.4, -9.1), look_to = Vector3(0.7, -34.35, -5.4), fov = 34.0, ease = 1.0})
	var find := _headlamp(self, 0.0, 15.0)
	find.position = Vector3(-1.6, -32.6, -13.5)
	find.look_at_from_position(find.position, CALL[0] + Vector3(0.3, 1.5, 0.5))
	act(hit, func() -> void:
		beam.hide()
		find.look_at(CALL[0] + Vector3(-2.6, 1.4, 0.6))
		var sweep := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		sweep.tween_property(find, "light_energy", 7.0, 0.35)
		sweep.parallel().tween_method(func(k: float) -> void: find.look_at(CALL[0] + Vector3(-2.6 + 2.9 * k, 1.4, 0.6)), 0.0, 1.0, 0.8))
	act(hit + 0.5, _shade.bind(1.0, 0.3))
	act(hit + 1.0, _back_off.bind(caller))
	for i in 4:
		sound(hit + 0.15 + 0.7 * i, &"foreman_step", Vector3(1.2, -36, -20.5 + i * 1.1), 2.0)
	# He comes by, and stops; and what is before him has become very small.
	shot(come, Vector3(-0.35, -35.5, -16.25), Vector3(0.75, -34.9, -7.5), {to = Vector3(-0.4, -35.45, -16.35), look_to = Vector3(1.0, -33.45, -9.0), fov = 62.0, ease = -1.6})
	act(come, func() -> void:
		beam.show()
		find.hide()
		front.light_energy = 1.5
		_march())
	# All of him.
	shot(halt, Vector3(1.85, -34.85, -2.9), Vector3(0.95, -34.0, -13.0), {to = Vector3(1.98, -34.9, -3.0), fov = 44.0, fov_to = 41.0, ease = 1.0})
	act(halt + 0.35, _shade.bind(0.0, 0.7))
	# There is somebody in it.
	shot(face, Vector3(0.55, 2.35, -2.1), Vector3(0.0, 2.54, -0.35), {to = Vector3(0.3, 2.42, -1.75), ride = _dunmore, fov = 30.0, fov_to = 24.0, ease = 1.0})
	act(face, func() -> void: lamp(Vector3(0.6, 2.5, -1.6), Color("ffcf98"), 0.8, 2.4, _dunmore))
	act(face, func() -> void: _arms.open = 0.25)
	act(face + 0.35, _part.bind(1.0, 1.1))
	sound(face + 0.3, &"membrane", _dunmore, -4.0)
	act(on(&"fore_02", -0.8), _raise.bind(1.0, 1.1))
	act(after(&"fore_02", -0.2), _raise.bind(-0.4, 0.6))
	# There was: his lamp goes out.
	for wink: Array in [[0.0, 2.0], [0.07, 9.0], [0.2, 1.0], [0.26, 5.0], [0.36, 0.0]]:
		act(after(&"fore_02", wink[0]), func() -> void: beam.light_energy = wink[1])
	sound(after(&"fore_02", 0.02), &"arc_stop", _dunmore, 0.0)
	shot(gone, Vector3(2.75, -32.3, -15.5), Vector3(0.65, -34.65, -6.5), {to = Vector3(2.95, -32.15, -15.3), look_to = Vector3(0.75, -34.7, -6.5), fov = 44.0, ease = 1.0})
	light(gone, gone + 1.9, Vector3(0.1, -33.6, -7.4), Color("ffd9a8"), 1.8, 4.5)
	act(gone, func() -> void:
		_part(0.0, 0.5)
		for g in _guns:
			g.up = true
			g.who.rest = &"aim"
			g.who.play(&"aim")
			g.who.position = MARKS[g.who.number] - Vector3.UP * 0.05
			g.who.rotation_degrees.y = toward(MARKS[g.who.number], STOPS))
	act(gone + 0.35, func() -> void:
		disc.rate = 4.0
		Sfx.play(&"foreman_rev", _dunmore.global_position + Vector3.UP * 2.0, 3.0)
		Fx.burst(&"black_smoke", _dunmore.global_transform * Vector3(0.3, 3.4, 0.7), Vector3.UP, 0.7))
	# Back behind the glass.
	var there := Transform3D(Basis(Vector3.UP, deg_to_rad(toward(MARKS[mine], STOPS))), MARKS[mine])
	var over := gone + 1.9
	var rig := Node3D.new()
	add_child(rig)
	shot(over, Vector3.ZERO, Vector3(0, 0, -8), {ride = rig, fov = 46.0, fov_to = Settings.vertical_fov(), ease = -1.5})
	act(gone, _slip_in.bind(rig, there, 0.0))
	act(over, func() -> void:
		create_tween().tween_method(func(k: float) -> void: _slip_in(rig, there, k), 0.0, 1.0, finish_time() - over)
		create_tween().tween_property(front, "light_energy", 0.0, 1.2))
	if mine == 0:
		player_after = there

func _process(delta: float) -> void:
	super(delta)
	_spark -= delta
	if _glare:
		_glare.light_energy = randf_range(1.0, 3.0) if _cutting else 0.0
	if _cutting and _spark <= 0.0:
		_spark = randf_range(0.03, 0.12)
		var at := _dunmore.global_transform * Vector3(1.02, 0.95, -1.3)
		Fx.burst(&"sparks", at, Vector3(randf_range(-0.6, 0.6), 0.9, 0.7).normalized(), 1.6)
	_dunmore.position.y = lerpf(_dunmore.position.y, minf(_feet.at[0].origin.y, _feet.at[1].origin.y), 1.0 - exp(-7.0 * delta))

# ---- him ---------------------------------------------------------------

func _dress_him() -> void:
	_dunmore = actor("res://models/creatures/foreman.glb", AT_WALL, 0.0, &"dunmore")
	for clip: StringName in [&"idle", &"walk"]:
		_dunmore.player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_dunmore.play(&"idle", 0.0)
	_dunmore.player.advance(0)
	var bones := _dunmore.skeleton
	_face = Node3D.new()
	_dunmore.add_child(_face)
	_face.position = Vector3(0, 2.7, -0.3)
	_nod = Nod.new()
	_nod.bone = bones.find_bone("miner_head")
	bones.add_child(_nod)
	_arms = Tendrils.new()
	bones.add_child(_arms)
	_feet = Tread.new()
	_feet.body = _dunmore
	_feet.ground = func(x: float, z: float) -> float: return floor_at(x, z, -36.0).y
	bones.add_child(_feet)
	_feet.stand()
	_feet.landed.connect(func(where: Vector3) -> void:
		Sfx.play(&"foreman_step", where, 2.0)
		Fx.burst(&"dust", where, Vector3.UP, 0.7))
	_dunmore.position.y = _feet.at[0].origin.y
	_glare = lamp(Vector3(0.9, 1.3, -1.0), Color("ffb060"), 2.0, 4.0, _dunmore)

func _headlamp(under: Node3D, energy: float, reach: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = Color("ffe6bc")
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = 24.0
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 0.7
	under.add_child(l)
	return l

## Six steps on the spot: one foot opens, the body follows it, the other closes.
func _turn_round() -> void:
	const STEP := 0.6
	_dunmore.player.play(&"walk", 0.35, 0.7 / STEP)
	_dunmore.player.seek(0.8, true)
	var feet := create_tween()
	for i in 6:
		var to: float = [-55.0, -75.0, -120.0, -145.0, -180.0, -180.0][i]
		feet.tween_callback(_feet.step.bind(1 - i % 2, Transform3D(Basis(Vector3.UP, deg_to_rad(to)), AT_WALL), STEP * 0.94))
		feet.tween_interval(STEP)
	feet.tween_callback(_dunmore.play.bind(&"idle", 0.5))
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_dunmore, "rotation_degrees:y", -180.0, STEP * 5.7)

## Three strides, out of the picture's back, and the last foot brought up.
func _march() -> void:
	_dunmore.position = Vector3(COMES.x, floor_at(COMES.x, COMES.z, -36.0).y, COMES.z)
	_dunmore.rotation_degrees.y = -180.0
	_dunmore.player.play(&"walk", 0.0)
	_dunmore.player.seek(0.0, true)
	_feet.walk()
	var go := create_tween()
	go.tween_method(_along, 0.0, STRIDE * 3.0, 2.1)
	go.tween_callback(func() -> void:
		_dunmore.play(&"idle", 0.6)
		# So that he breathes on in step with the one who takes his place.
		_dunmore.player.seek(fposmod(-(finish_time() - _time), 4.0))
		_feet.step(1, Transform3D(Basis(Vector3.UP, PI), STOPS), 0.75))
	go.tween_method(_along, STRIDE * 3.0, STRIDE * 3.0 + ROLL, 2.0 * ROLL / 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _along(way: float) -> void:
	_dunmore.position.x = COMES.x
	_dunmore.position.z = COMES.z + way

func _raise(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_nod, "lift", to, seconds)

func _part(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_arms, "open", to, seconds)

func _settle() -> void:
	if Coop.number(marlow()) == 1:
		marlow().place(Transform3D(Basis(Vector3.UP, deg_to_rad(toward(MARKS[1], STOPS))), MARKS[1]))
	if not is_instance_valid(_boss):
		return
	_boss.show()
	_boss.global_position = STOPS + Vector3.UP * 0.05
	_boss.global_rotation = Vector3(0, PI, 0)
	_boss.reset_physics_interpolation()
	# Awake already, so that he does not tear himself out of a wall that is not there.
	_boss.dormant = false
	_boss.model.freeze(false)
	_boss.model.play(&"idle")

# ---- those who called --------------------------------------------------

func _shade(to: float, seconds: float) -> void:
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(self, "_shield", to, seconds)

## The left hand up between the glass and the light.
func _hand_up(who: CoopExtra) -> void:
	if _shield < 0.01:
		return
	var head := who.suit.at("head").origin
	who.suit.reach(&"arm", 0, head + Vector3(-0.1, 0.12, -0.34), Vector3(-0.9, -0.5, -0.1), _shield)
	who.suit.hold(0, Basis.from_euler(Vector3(1.35, 0.5, 0.2)), _shield, false)

## Two steps backwards, without taking an eye off him.
func _back_off(who: CoopExtra) -> void:
	var to := MARKS[0] - Vector3.UP * 0.05
	var seconds := 1.05
	who.suit.clips.play(&"walk", 0.2)
	who.suit.clips.speed_scale = -who.position.distance_to(to) / seconds / 1.56
	var back := create_tween()
	back.tween_property(who, "position", to, seconds)
	back.parallel().tween_property(who, "rotation_degrees:y", toward(MARKS[0], STOPS), seconds)
	back.tween_callback(func() -> void:
		who.suit.clips.speed_scale = 1.0
		who.suit.clips.play(&"idle", 0.3))

## Round the shoulder and in behind the glass. `k` from 0 to 1.
func _slip_in(rig: Node3D, there: Transform3D, k: float) -> void:
	k = smoothstep(0.0, 1.0, k)
	var eye := there.origin + Vector3.UP * PlayerMotor.EYE
	var b := there.basis
	var a := eye + b * Vector3(0.66, 0.06, 1.0)
	var c := eye + b * Vector3(0.78, 0.02, -0.12)
	var here := a.lerp(c, k).lerp(c.lerp(eye, k), k)
	rig.global_transform = Transform3D(b, here)

## The gear is modelled round a pair of hands: bring its right one to where this body's can be. As CoopDiver does it.
func _gun(who: CoopExtra, id_: StringName) -> void:
	if not id_ or not FpModel.find_model(id_):
		id_ = &"rivet_gun"
	var sight := Node3D.new()
	who.add_child(sight)
	var gun := FpModel.new()
	sight.add_child(gun)
	gun.setup(id_, true)
	gun.hide()
	var g := {who = who, sight = sight, gun = gun, up = false, bones = null, grips = [-1, -1]}
	var found := gun.find_children("*", "Skeleton3D", true, false)
	if found:
		var bones: Skeleton3D = found[0]
		g.bones = bones
		g.grips = [bones.find_bone("hand_l"), bones.find_bone("hand_r")]
		if g.grips[1] >= 0:
			gun.position = CoopDiver.HAND - gun.global_transform.affine_inverse() * bones.global_transform * bones.get_bone_global_pose(g.grips[1]).origin
	_guns.append(g)
	who.suit.shaped.connect(_grip.bind(g))

func _grip(g: Dictionary) -> void:
	if not g.up:
		return
	var who: CoopExtra = g.who
	var sight: Node3D = g.sight
	(g.gun as Node3D).visible = _camera.global_position.distance_to(who.head()) > 0.55
	sight.position = who.suit.at("neck").origin + Vector3(0, float(who.suit.info.eye_height) - who.suit.rest("neck").origin.y, 0)
	for side in 2:
		var hand := sight.transform * (CoopDiver.HAND if side else Vector3(-0.02, -0.24, -0.52))
		if g.bones and g.grips[side] >= 0:
			hand = who.to_local(((g.bones as Skeleton3D).global_transform * (g.bones as Skeleton3D).get_bone_global_pose(g.grips[side])).origin)
		who.suit.reach(&"arm", side, hand, Vector3(side - 0.5, -0.8, 0.6))
		who.suit.hold(side, sight.basis)

# ---- on his bones ------------------------------------------------------

## The miner's own head: -1 hanging, 1 looking at whoever spoke.
class Nod extends SkeletonModifier3D:
	var bone := -1
	var lift := -0.6

	func _process_modification_with_delta(_delta: float) -> void:
		if bone >= 0:
			var s := get_skeleton()
			s.set_bone_pose_rotation(bone, s.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, -lift * 0.42))

## What grows out of his back holds still and draws aside from his face: 0 as the clip has it, 1 aside.
class Tendrils extends SkeletonModifier3D:
	var open := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		if open < 0.01:
			return
		var s := get_skeleton()
		for side: String in ["_l", "_r"]:
			var out := 1.0 if side == "_r" else -1.0
			for limb: Array in [["pa1", 0.45, 0.25], ["pa2", 0.3, 0.6], ["pb1", 0.0, 0.2], ["pb2", 0.0, 0.3]]:
				var bone := s.find_bone(limb[0] + side)
				s.set_bone_pose_rotation(bone, s.get_bone_pose_rotation(bone).slerp(s.get_bone_rest(bone).basis.get_rotation_quaternion(), open * 0.85))
				var pose := s.get_bone_global_pose(bone)
				pose.basis = Basis(Vector3.BACK, limb[2] * out * open) * Basis(Vector3.RIGHT, limb[1] * open) * pose.basis
				s.set_bone_global_pose(bone, pose)

## His feet stay where they were put down until they are lifted, on whatever the ground is there.
class Tread extends SkeletonModifier3D:
	signal landed(where: Vector3)
	const NAMES: Array = [["thigh_l", "shin_l", "foot_l"], ["thigh_r", "shin_r", "foot_r"]]
	const ANKLE := 0.25
	## When each foot leaves the ground in `walk`, and how long it is in the air.
	const LIFTS: Array[float] = [0.14, 0.84]
	const AIR := 0.56

	var body: Actor
	var ground: Callable
	## Under each ankle, on the floor: left, right.
	var at: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	var _walks := false
	var _down: Array[bool] = [false, false]
	var _off: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var _steps: Array[Dictionary] = [{}, {}]
	## Where the clip `idle` has them, seen from the body.
	var _stance: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

	func stand() -> void:
		var s := get_skeleton()
		for side in 2:
			_stance[side] = s.get_bone_global_pose(s.find_bone(NAMES[side][2])).origin * Vector3(1, 0, 1)
			at[side] = _sole(body.global_transform, side)

	func walk() -> void:
		_walks = true
		_down = [false, false]
		_off = [Vector3.ZERO, Vector3.ZERO]

	## Put one foot where it belongs once the body stands like `there`.
	func step(side: int, there: Transform3D, seconds: float) -> void:
		_walks = false
		_steps[side] = {from = at[side], to = _sole(there, side), k = 0.0, seconds = seconds}

	func _sole(there: Transform3D, side: int) -> Transform3D:
		var p := there * _stance[side]
		p.y = ground.call(p.x, p.z)
		return Transform3D(there.basis.orthonormalized(), p)

	func _process_modification_with_delta(delta: float) -> void:
		var s := get_skeleton()
		var into := s.global_transform.affine_inverse()
		for side in 2:
			var foot := s.get_bone_global_pose(s.find_bone(NAMES[side][2]))
			var to := at[side]
			var up := 0.0
			var sole := true
			if _walks:
				var clip := s.global_transform * (foot.origin * Vector3(1, 0, 1))
				clip.y = ground.call(clip.x, clip.z)
				var phase := fposmod(body.player.current_animation_position - LIFTS[side], 1.4)
				if phase > AIR:
					if not _down[side]:
						_down[side] = true
						at[side] = Transform3D(body.global_basis.orthonormalized(), clip)
						landed.emit(clip)
					to = at[side]
				else:
					if _down[side]:
						_down[side] = false
						_off[side] = at[side].origin - clip
					to = Transform3D(body.global_basis.orthonormalized(), clip + _off[side] * (1.0 - smoothstep(0.0, 1.0, phase / AIR)))
					at[side] = to
					up = maxf(foot.origin.y - ANKLE, 0.0)
					sole = false
			elif _steps[side]:
				var go: Dictionary = _steps[side]
				go.k = minf(go.k + delta / go.seconds, 1.0)
				var k := smoothstep(0.0, 1.0, go.k)
				to = Transform3D(Basis((go.from.basis as Basis).get_rotation_quaternion().slerp((go.to.basis as Basis).get_rotation_quaternion(), k)), (go.from.origin as Vector3).lerp(go.to.origin, k))
				up = sin(go.k * PI) * 0.2
				at[side] = to
				if go.k >= 1.0:
					_steps[side] = {}
					landed.emit(to.origin)
			var flat := into.basis * to.basis * s.get_bone_global_rest(s.find_bone(NAMES[side][2])).basis
			_bend(s, side, into * (to.origin + Vector3.UP * (ANKLE + up)), flat if sole else foot.basis)

	## As CoopSuit.reach: two bones, the knee to the front.
	func _bend(s: Skeleton3D, side: int, to: Vector3, foot: Basis) -> void:
		var a := s.find_bone(NAMES[side][0])
		var b := s.find_bone(NAMES[side][1])
		var c := s.find_bone(NAMES[side][2])
		var rests: Array[Vector3] = [s.get_bone_global_rest(a).origin, s.get_bone_global_rest(b).origin, s.get_bone_global_rest(c).origin]
		var upper := rests[0].distance_to(rests[1])
		var lower := rests[1].distance_to(rests[2])
		var from := s.get_bone_global_pose(a).origin
		var way := to - from
		var gap := clampf(way.length(), absf(upper - lower) + 0.05, upper + lower - 0.005)
		way = way.normalized()
		var bend := (Vector3.FORWARD - way * Vector3.FORWARD.dot(way)).normalized()
		var along := (upper * upper - lower * lower + gap * gap) / (2.0 * gap)
		var knee := from + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
		_face(s, a, CoopSuit._frame(knee - from, bend) * CoopSuit._frame(rests[1] - rests[0], Vector3.FORWARD).inverse() * s.get_bone_global_rest(a).basis)
		_face(s, b, CoopSuit._frame(from + way * gap - knee, bend) * CoopSuit._frame(rests[2] - rests[1], Vector3.FORWARD).inverse() * s.get_bone_global_rest(b).basis)
		_face(s, c, foot)

	func _face(s: Skeleton3D, bone: int, basis: Basis) -> void:
		var pose := s.get_bone_global_pose(bone)
		pose.basis = basis.orthonormalized()
		s.set_bone_global_pose(bone, pose)
