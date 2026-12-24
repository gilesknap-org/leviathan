class_name FpModel extends Node3D
# One first-person model. Uses res://models/gear/fp_<id>.glb when it exists; otherwise FpParts
# builds a stand-in that animates in code. Clips: idle, fire, reload, equip, inspect, vent.
# Real models hold both arms, are placed around the camera, and are drawn with their own field
# of view so that the player's setting does not stretch them.

const FOV := 75.0
## Clip names an artist may use for ours.
const SYNONYMS := {&"equip": [&"draw"], &"fire": [&"swing_a", &"zap"], &"vent": [&"overheat", &"cool", &"reload"]}

var id := &""
var authored := false
var parts := {}
var muzzle: Node3D
var player: AnimationPlayer
var lengths := {}

var _clip := &""
var _time := 0.0
var _span := 1.0
var _rest := {}
var _swings := 0
var _running := false

## On show (on a bench, lying about) it is drawn like anything else, without arms.
func setup(weapon: StringName, on_show := false) -> void:
	id = weapon
	var path := find_model(weapon)
	if path:
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		add_child(scene)
		authored = true
		var players := scene.find_children("*", "AnimationPlayer", true, false)
		if players:
			player = players[0]
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			for clip: StringName in [&"idle", &"sprint", &"fire_loop"]:
				_loop(clip)
			if player.has_animation(&"idle"):
				player.play(&"idle")
				player.advance(0)
		muzzle = _named(scene, "muzzle")
	else:
		FpParts.build(self, weapon)
		for key: String in parts:
			_rest[key] = (parts[key] as Node3D).transform
	if not muzzle:
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0, 0.05, -0.6)
		add_child(muzzle)
	if on_show:
		for arms: Node3D in find_children("arms*", "MeshInstance3D", true, false):
			arms.hide()
	else:
		_dress(self)

static func find_model(weapon: StringName) -> String:
	for candidate: String in [weapon, String(weapon).replace("_", ""), String(weapon).get_slice("_", 0)]:
		var path := "res://models/gear/fp_%s.glb" % candidate
		if ResourceLoader.exists(path):
			return path
	return ""

func _named(node: Node, word: String) -> Node3D:
	for child: Node in node.find_children("*", "Node3D", true, false):
		if word in child.name.to_lower():
			return child
	var skeletons := node.find_children("*", "Skeleton3D", true, false)
	for skeleton: Skeleton3D in skeletons:
		for i in skeleton.get_bone_count():
			if word in skeleton.get_bone_name(i).to_lower():
				var hold := BoneAttachment3D.new()
				skeleton.add_child(hold)
				hold.bone_idx = i
				return hold
	return null

func _loop(clip: StringName) -> void:
	if player and player.has_animation(clip):
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR

## Keep hands from sinking into walls, and out of world shadows.
func _dress(node: Node) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.layers = WeaponHands.LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for i in m.get_surface_override_material_count() if not m.material_override else 0:
			var base := m.get_active_material(i) as BaseMaterial3D
			if base:
				m.set_surface_override_material(i, _close(base, authored))
		if m.material_override is BaseMaterial3D:
			m.material_override = _close(m.material_override)

static var _close_ups := {}
static func _close(material: BaseMaterial3D, own_view := false) -> BaseMaterial3D:
	if not _close_ups.has(material):
		var m: BaseMaterial3D = material.duplicate()
		m.use_z_clip_scale = true
		m.z_clip_scale = 0.4
		m.use_fov_override = own_view
		m.fov_override = FOV
		_close_ups[material] = m
	return _close_ups[material]

func has_clip(clip: StringName) -> bool:
	return player and player.has_animation(clip)

func _find(clip: StringName) -> StringName:
	if clip == &"fire" and has_clip(&"swing_b"):
		_swings += 1
		return &"swing_a" if _swings % 2 else &"swing_b"
	if clip == &"reload":
		_swings = 0
	if clip == &"fire" and has_clip(&"fire_b"):
		# One clip for each barrel.
		_swings += 1
		return &"fire" if _swings % 2 else &"fire_b"
	if has_clip(clip):
		return clip
	for other: StringName in SYNONYMS.get(clip, []):
		if has_clip(other):
			return other
	return &""

## Play a clip stretched to last `time` seconds. Shots and swings keep the pace they were drawn at.
func play(clip: StringName, time: float, rate := 0.0) -> void:
	_clip = clip
	_time = 0.0
	_span = maxf(time, 0.01)
	var name_ := _find(clip)
	if name_:
		_running = false
		player.stop(true)
		player.play(name_, 0.03, rate if rate > 0.0 else player.get_animation(name_).length / _span)
		player.advance(0)
		if has_clip(&"idle"):
			player.queue(&"idle")

func hold(clip: StringName) -> void:
	if has_clip(clip):
		_running = false
		player.play(clip, 0.08)

## Fix something to the right hand, drawn the way the hand is.
func put_in_hand(item: Node3D, at: Transform3D) -> void:
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		add_child(item)
		return
	var grip := BoneAttachment3D.new()
	skeletons[0].add_child(grip)
	grip.bone_name = "hand_r"
	grip.add_child(item)
	item.transform = at
	_dress(item)

func stop() -> void:
	_clip = &""
	if has_clip(&"idle"):
		player.play(&"idle", 0.15)
	_reset()

## Swap between the resting and running loops; leaves one-shot clips alone.
func run(on: bool) -> void:
	if not has_clip(&"sprint") or player.current_animation not in [&"idle", &"sprint", &""]:
		return
	if on != _running or player.current_animation == &"":
		_running = on
		player.play(&"sprint" if on else &"idle", 0.22)

func _reset() -> void:
	for key: String in _rest:
		(parts[key] as Node3D).transform = _rest[key]

## Where the model must go to bring its sights (rear, front, in the weapon bone's space) to the
## middle of the view, `gap` metres from the eye.
func aligned(rear: Vector3, front: Vector3, gap: float) -> Transform3D:
	var skeletons := find_children("*", "Skeleton3D", true, false)
	if not authored or skeletons.is_empty():
		return Transform3D.IDENTITY
	var skeleton: Skeleton3D = skeletons[0]
	var bone := skeleton.find_bone("weapon")
	if bone < 0:
		return Transform3D.IDENTITY
	var gun := global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(bone)
	var a := gun * rear
	var ahead := (gun * front - a).normalized()
	var up := (gun.basis * Vector3.BACK).normalized()
	var held := Transform3D(Basis.looking_at(ahead, up), a)
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, -gap)) * held.affine_inverse()

func animate(delta: float) -> void:
	if authored or not _clip:
		return
	_time += delta
	_reset()
	if _time >= _span:
		_clip = &""
		return
	FpParts.pose(self, _clip, _time / _span)

## Rest-relative offset for a procedural part.
func shift(key: String, move: Vector3, turn := Vector3.ZERO) -> void:
	if parts.has(key):
		var node: Node3D = parts[key]
		var rest: Transform3D = _rest[key]
		node.transform = Transform3D(rest.basis * Basis.from_euler(turn * (PI / 180.0)), rest.origin + move)
