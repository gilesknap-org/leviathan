class_name EnemyModel extends Node3D
# The visible creature: res://models/creatures/<id>.glb with its .json. Owns hitboxes, clips,
# limb loss and the fall of the body.

## Something was asked of the body: the function here and its arguments (for flinch and die, the hit's).
signal did(what: StringName, args: Array)

const WoundMap := preload("res://enemies/wound_map.gd")
const LivingMaterial := preload("res://enemies/living_material.gd")
const TissueMotion := preload("res://enemies/tissue_motion.gd")
const GroundPose := preload("res://enemies/ground_pose.gd")
const Looks := preload("res://enemies/creature_looks.gd")
const DIR := "res://models/creatures/"
## How much brighter than the steady light a running pulse is.
const FLOW := 5.0
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"cling", &"charge_loop", &"lie"]

## -2 chooses locally. An arriving guest or a saved survivor can supply its original row.
var look := -2
var spawn_key := ""
var body: Enemy
var info := {}
var player: AnimationPlayer
var skeleton: Skeleton3D
var hitboxes: Array[Hitbox] = []

var wounds: WoundMap
var watching: Player
var _ground: GroundPose
var _motion: TissueMotion
var _posed: Dictionary[int, Transform3D] = {}
var _scene: Node3D
var _action := &""
var _action_left := 0.0
var _contact_in := -1.0
var _lean := Vector3.ZERO
var _lean_speed := Vector3.ZERO
var _tell := 0.0
var _tell_span := 1.0
var _glow := OmniLight3D.new()
## The light sits so close to a small body that at full strength it burns it white.
var _reach := 1.0
var _frozen := false
var _hider: BoneHider
var _spin: BoneSpin
var _silent := false
var _doll: Ragdoll
var remote_limp := false
var _followers: Array[Array] = []
var _emitters: Array[Array] = []
var _lit := 0.0
var _rise: Tween

func setup(owner_body: Enemy) -> void:
	body = owner_body
	_silent = DisplayServer.get_name() == "headless"
	if FileAccess.file_exists("%s%s.json" % [DIR, body.id]):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s%s.json" % [DIR, body.id]))
		if data is Dictionary:
			info = data
	var art := Looks.select(self)
	var file := "%s%s.glb" % [DIR, body.id]
	_use_scene((load(file) as PackedScene).instantiate(), art)
	_glow.light_energy = 0.0
	_glow.omni_range = 2.5
	_glow.light_color = Color("ffb04a") if body.blood == &"blood" else Color("8fd0ff")
	_glow.visible = false
	_glow.position = Vector3(0, body.eye_height, -0.3)
	_reach = clampf(body.eye_height / 1.4, 0.35, 1.0)
	add_child(_glow)

func _use_scene(scene: Node3D, art: Dictionary) -> void:
	_scene = scene
	add_child(scene)
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	if players:
		player = players[0]
		player.playback_default_blend_time = 0.14
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		for clip in LOOPS:
			if player.has_animation(clip):
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var skeletons := scene.find_children("*", "Skeleton3D", true, false)
	if not skeletons:
		_add_box(self, Vector3(0, body.body_height * 0.5, 0), Vector3(body.body_radius, body.body_height, 0), &"body", 1.0)
		return
	skeleton = skeletons[0]
	if art or Looks.rows(body.id):
		Looks.dress(skeleton, art)
	wounds = WoundMap.new()
	if not _silent:
		_fit()
		_own_light()
		Settings.changed.connect(_detail)
	wounds.bind(self)
	_hider = BoneHider.new()
	skeleton.add_child(_hider)
	if info.has("spin_bone"):
		_spin = BoneSpin.new()
		_spin.bone = RigHitboxes.find_bone(skeleton, [info.spin_bone])
		skeleton.add_child(_spin)
	RigHitboxes.build(self)

func look_name() -> String:
	return Looks.label(body.id, look)

## Residents are already in the guest's scene when the host names their look.
## No new AI, animation, hitboxes or bone attachments on a late join.
func receive_look(choice: String) -> void:
	var next := Looks.named(body.id, choice)
	if next < 0 or next == look or not skeleton:
		return
	look = next
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			mesh.set_surface_override_material(i, null)
	Looks.dress(skeleton, Looks.rows(body.id)[look])
	if not _silent:
		_emitters.clear()
		wounds.surfaces.clear()
		_own_light()

func _fit() -> void:
	_ground = GroundPose.new()
	_ground.bind(self)
	_motion = TissueMotion.new()
	_motion.bind(self)

## Remember only render corrections. At death the skeleton has already restored the
## authored clip, but the physical bones must start from what was on screen.
func pose_bone(bone: int, pose: Transform3D) -> void:
	skeleton.set_bone_global_pose(bone, pose)
	_posed[bone] = skeleton.get_bone_pose(bone)

func hand_over() -> void:
	if _posed.is_empty():
		return
	for child in skeleton.get_children():
		if child is Looks.ScaleSkin and _posed.has(skeleton.find_bone("root")):
			child.active = false
	# Write from the root outwards, even if the flinch came last.
	for bone in skeleton.get_bone_count():
		if _posed.has(bone):
			skeleton.set_bone_pose(bone, _posed[bone])
	_posed.clear()

## A body part may use a chain of boxes. Find the closest matching one,
## or the nearest solid bone for an unlabelled blast.
func near_bone(hit: Hit) -> int:
	var best := -1
	var nearest := INF
	for f in _followers:
		var box := f[0] as Hitbox
		if not is_instance_valid(box) or not box.collision_layer:
			continue
		var distance := box.global_position.distance_squared_to(hit.position)
		if hit.part != &"body" and box.part != hit.part:
			distance += 100.0
		if distance < nearest:
			best = f[1]
			nearest = distance
	if info.get("height", 1.0) < RigHitboxes.SMALL and hit.part == &"body":
		best = RigHitboxes.find_bone(skeleton, ["body", "root"])
	return best

## Glowing materials of its own, so that it can flare before a blow and go dark when it dies.
func _own_light() -> void:
	var copies := {}
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count() if mesh.mesh else 0:
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if not paint or paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			if not copies.has(paint):
				var skin := LivingMaterial.from_paint(paint, body.blood == &"ichor")
				copies[paint] = skin
				wounds.surfaces.append(skin)
				if paint.emission_enabled:
					var energy := paint.emission_energy_multiplier
					if info.get("flow_uv2"):
						skin.next_pass = _flow(paint)
						energy *= 0.5
						skin.set_shader_parameter(&"energy", energy)
					_emitters.append([skin, energy])
			mesh.set_surface_override_material(i, copies[paint])

func _detail(key: StringName) -> void:
	if key == &"quality":
		for skin in wounds.surfaces:
			skin.set_shader_parameter(&"detail", float(Settings.values.quality > 0))

## Pulses that run outwards along the body, over the steady light.
func _flow(paint: BaseMaterial3D) -> ShaderMaterial:
	var flow := ShaderMaterial.new()
	flow.shader = load("res://enemies/flow.gdshader")
	flow.set_shader_parameter(&"light", paint.emission_texture)
	flow.set_shader_parameter(&"power", paint.emission_energy_multiplier * FLOW)
	return flow

func _shine(share: float) -> void:
	for m: Array in _emitters:
		m[0].set_shader_parameter(&"energy", m[1] * share)
		if m[0].next_pass is ShaderMaterial:
			m[0].next_pass.set_shader_parameter(&"power", m[1] * share * FLOW)

func _cool() -> void:
	for skin in wounds.surfaces:
		skin.set_shader_parameter(&"pulse_amount", 0.0)
	create_tween().tween_method(_shine, 1.0, 0.1, 1.4)

## size: (radius, height, _) makes a capsule; (radius, 0, 0) a sphere.
func _add_box(parent: Node3D, at: Vector3, size: Vector3, part: StringName, multiplier: float) -> Hitbox:
	if size.y > size.x * 2.0:
		var capsule := CapsuleShape3D.new()
		capsule.radius = size.x
		capsule.height = size.y
		return add_shape(parent, at, capsule, part, multiplier)
	var sphere := SphereShape3D.new()
	sphere.radius = size.x
	return add_shape(parent, at, sphere, part, multiplier)

func add_shape(parent: Node3D, at: Vector3, shape: Shape3D, part: StringName, multiplier: float) -> Hitbox:
	var box := Hitbox.new()
	box.part = part
	box.multiplier = multiplier
	box.owner_body = body
	var holder := CollisionShape3D.new()
	holder.shape = shape
	box.add_child(holder)
	box.position = at
	parent.add_child(box)
	hitboxes.append(box)
	return box

## Keep a hitbox on a bone. Not a BoneAttachment3D: breathing scales bones, and physics
## shapes must not be scaled.
func follow(box: Hitbox, bone: int, offset: Vector3) -> void:
	box.top_level = true
	_followers.append([box, bone, offset])
	_place(_followers[-1])

func _place(f: Array) -> void:
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(f[1])
	# While it rises only what is drawn is low, see curl_up()
	at.origin.y -= position.y
	f[0].global_transform = Transform3D(at.basis.orthonormalized(), at * (f[2] as Vector3))

func disable_hitboxes() -> void:
	for box in hitboxes:
		if is_instance_valid(box):
			box.collision_layer = 0

# ---- clips -------------------------------------------------------------

func has_clip(clip: StringName) -> bool:
	return player != null and player.has_animation(clip)

func length(clip: StringName) -> float:
	return player.get_animation(clip).length if has_clip(clip) else 0.5

func contact(clip: StringName) -> float:
	if info.get(clip) is Dictionary:
		# A leap is timed to the moment its feet leave the ground, not to where it lands.
		for key: String in ["takeoff", "launch", "release", "contact", "tell"]:
			if info[clip].has(key):
				return float(info[clip][key])
	return length(clip) * 0.45

func play(clip: StringName, speed := 1.0) -> void:
	did.emit(&"play", [clip, speed])
	_start(clip, speed)

func _start(clip: StringName, speed := 1.0) -> void:
	if not has_clip(clip):
		return
	_action = clip
	_action_left = length(clip) / speed
	_contact_in = -1.0
	player.speed_scale = 1.0
	if player.current_animation == clip:
		player.stop(true)
	player.play(clip, -1, speed)

## Play an attack so that its contact frame arrives after `windup` seconds.
func play_attack(clip: StringName, windup: float) -> void:
	did.emit(&"play_attack", [clip, windup])
	if not has_clip(clip):
		clip = &"attack_a"
		if not has_clip(clip):
			return
	var at := maxf(contact(clip), 0.05)
	var speed := at / maxf(windup, 0.05)
	_start(clip, speed)
	_action_left = windup + maxf(length(clip) - at, 0.0)
	_contact_in = windup

## Keep `clip` as the base pose until play() or release().
func hold(clip: StringName) -> void:
	did.emit(&"hold", [clip])
	_start(clip)
	_action_left = INF

## The clip that it keeps, if any.
func held() -> StringName:
	return _action if _action_left == INF else &""

func release() -> void:
	did.emit(&"release", [])
	_action_left = 0.0

func freeze(on: bool) -> void:
	did.emit(&"freeze", [on])
	_frozen = on
	if not on and position.y < 0.0 and body.alive:
		stand(0.5)
	if player:
		if on:
			player.pause()
		else:
			player.play()

## Asleep in the pose from which it gets up, drawn `below` where it stands: the floor under it is not level. Its hitboxes stay.
func curl_up(below: float) -> void:
	if has_clip(&"spawn"):
		player.play(&"spawn", 0.0, 0.001)
		player.seek(0.0, true)
		player.pause()
		position.y = -below

## Up from there, over so many seconds.
func stand(seconds := 0.0) -> void:
	if _rise:
		_rise.kill()
	if seconds > 0.0:
		_rise = create_tween()
		_rise.tween_property(self, "position:y", 0.0, seconds)
	else:
		position.y = 0.0

## Movement clips, driven every tick with the real ground speed.
func move(speed: float, delta: float) -> void:
	if _frozen:
		return
	_action_left -= delta
	if _contact_in > 0.0:
		_contact_in -= delta
		if _contact_in <= 0.0 and player:
			# The strike itself plays at its authored speed.
			player.speed_scale = 1.0
			player.play(player.current_animation, -1, 1.0)
	if _action_left <= 0.0:
		_action = &""
		if player:
			_locomotion(speed)
	for f in _followers:
		if f[0].collision_layer:
			_place(f)
	if _silent:
		return
	_spring(delta)

func _locomotion(speed: float) -> void:
	var clip := &"idle"
	var rate := 1.0
	if speed > 0.25:
		var walk := _stride(&"walk", body.walk_speed)
		var run := _stride(&"run", body.run_speed)
		clip = &"run" if speed > (walk + run) * 0.5 and player.has_animation(&"run") else &"walk"
		rate = clampf(speed / maxf(run if clip == &"run" else walk, 0.1), 0.5, 2.4)
	if player.has_animation(clip) and (player.current_animation != clip or not player.is_playing()):
		player.play(clip, 0.18)
	player.speed_scale = rate if player.current_animation == clip else 1.0

## The ground speed a clip was drawn for.
func _stride(clip: StringName, usual: float) -> float:
	return float(info[clip].get("speed", usual)) if info.get(clip) is Dictionary else usual

## The body gives a little under every blow, whether or not it is hurt enough to flinch.
func jolt(hit: Hit) -> void:
	did.emit(&"jolt", _facts(hit))
	_give(hit, 0.45)

func _give(hit: Hit, share: float) -> void:
	if _motion:
		_motion.struck(hit, share)
	var local := body.global_basis.inverse() * hit.direction
	_lean_speed += Vector3(local.z, 0, -local.x) * clampf(hit.damage * 0.22 + 2.0, 2.0, 7.0) * share

## Recoil of the whole body from a hit, on top of any clip.
func flinch(hit: Hit) -> void:
	did.emit(&"flinch", _facts(hit))
	_give(hit, 1.0)
	if not _action and has_clip(&"hit"):
		_start(&"hit", 1.4)

func _facts(hit: Hit) -> Array:
	return [hit.damage, hit.kind, hit.position, hit.direction, hit.force, hit.part, hit.weak]

## Glow brighter up to the blow, so attacks read in the dark.
func tell(windup: float) -> void:
	did.emit(&"tell", [windup])
	_tell = windup + 0.12
	_tell_span = _tell

func _spring(delta: float) -> void:
	var lean := Spring.settle(_lean, _lean_speed, 160.0, 15.0, delta)
	_lean = lean[0]
	_lean_speed = lean[1]
	rotation = _lean.limit_length(0.6)
	_tell = maxf(_tell - delta, 0.0)
	var glow := 1.0 - _tell / _tell_span if _tell > 0.0 else 0.0
	_glow.visible = glow > 0.02
	_glow.light_energy = glow * glow * 2.6 * _reach
	if glow != _lit:
		_lit = glow
		_shine(1.0 + glow * 4.0 * _reach)

# ---- parts -------------------------------------------------------------

func part_node(part: StringName) -> Node3D:
	for box in hitboxes:
		if is_instance_valid(box) and box.part == part:
			return box
	return null

func part_position(part: StringName) -> Vector3:
	var node := part_node(part)
	return node.global_position if node else body.aim_point()

## A mesh of its own on the skeleton, by name.
func skin_mesh(called: String) -> MeshInstance3D:
	return skeleton.find_child(called, true, false) as MeshInstance3D if skeleton else null

## `along` is how far down the bone, in metres.
func bone_position(called: String, along := 0.0) -> Vector3:
	var bone := RigHitboxes.find_bone(skeleton, [info.get(called, called)]) if skeleton else -1
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone) * Vector3(0, along, 0) if bone >= 0 else body.eye_position()

func mouth_position() -> Vector3:
	var mouth: Dictionary = info.get("mouth", {})
	return bone_position(mouth.get("bone", "head"), mouth.get("offset", 0.0))

## How fast the spinning part turns, in turns a second.
func spin(rate: float) -> void:
	if _spin and _spin.rate != rate:
		did.emit(&"spin", [rate])
		_spin.rate = rate

## Throw off a separate mesh.
func _shed(called: String, direction: Vector3, radius: float, life: float, sound: StringName, wet := false) -> void:
	var cover := skin_mesh(called)
	if not cover or not cover.visible:
		return
	if _silent:
		for mesh in _pieces(cover):
			mesh.hide()
		return
	var main := cover.bake_mesh_from_current_skeleton_pose()
	var middle := main.get_aabb().get_center()
	var centred := ArrayMesh.new()
	for mesh in _pieces(cover):
		if mesh.visible:
			_append_scrap(centred, mesh, middle, main if mesh == cover else mesh.bake_mesh_from_current_skeleton_pose())
			mesh.hide()
	Fx.scrap(centred, null, Transform3D(cover.global_basis.orthonormalized(), cover.global_transform * middle), direction * 5.0 + Vector3.UP * 3.0, radius, life, sound, wet)

func _pieces(cover: MeshInstance3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [cover]
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_meta(&"piece", "") == String(cover.name):
			out.append(mesh)
	return out

func _append_scrap(centred: ArrayMesh, cover: MeshInstance3D, middle: Vector3, baked: ArrayMesh) -> void:
	for s in baked.get_surface_count():
		var arrays := baked.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i] -= middle
		arrays[Mesh.ARRAY_VERTEX] = points
		centred.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := cover.get_active_material(s)
		if material is ShaderMaterial and LivingMaterial.owns_shader(material.shader):
			# Scrap has a new origin and is no longer skinned.
			material = material.duplicate()
			material.set_shader_parameter(&"count", 0)
		centred.surface_set_material(centred.get_surface_count() - 1, material)

func detach(part: StringName, direction: Vector3) -> void:
	did.emit(&"detach", [part, direction])
	for box in hitboxes:
		if is_instance_valid(box) and box.part == part:
			box.collision_layer = 0
	if info.get("plates", {}).has(String(part)):
		var core := part_node(StringName(info.plates[String(part)]))
		if core:
			core.collision_layer = Layers.HITBOX
		_shed(part, direction, 0.14, 25.0, &"plate_drop")
	elif skeleton and body.loose_parts.has(part):
		_shed(body.loose_parts[part], direction, 0.09, 25.0, &"gib", true)
	elif _hider:
		_hider.hide_bone(RigHitboxes.bone_for(self, part))

## Undo detach(), for things that grow back.
func restore(part: StringName) -> void:
	did.emit(&"restore", [part])
	for box in hitboxes:
		if is_instance_valid(box) and box.part == part:
			box.collision_layer = Layers.HITBOX
	if body.loose_parts.has(part):
		var cover := skin_mesh(body.loose_parts[part])
		if cover:
			for mesh in _pieces(cover):
				mesh.show()
	if _hider:
		_hider.show_bone(RigHitboxes.bone_for(self, part))

# ---- death -------------------------------------------------------------

func die(hit: Hit) -> void:
	var limp := remote_limp if Coop.guest else body.goes_limp(hit)
	did.emit(&"die", _facts(hit) + [limp])
	_glow.visible = false
	_tell = 0.0
	if _silent:
		return
	_cool()
	if player and skeleton and limp:
		_doll = Ragdoll.start(self, hit)
		if _doll:
			# After the ragdoll, which would otherwise put lost limbs back.
			skeleton.move_child(wounds, -1)
			skeleton.move_child(_hider, -1)
			player.pause()
			return
	var clip := body.death_clip(hit)
	if has_clip(clip):
		_start(clip)

## Take the body away without a blink.
func sink() -> void:
	did.emit(&"sink", [])
	if _doll:
		_doll.sink()
	else:
		create_tween().tween_property(self, "position:y", -1.2, 2.5)
