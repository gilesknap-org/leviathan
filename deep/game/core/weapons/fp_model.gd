class_name FpModel extends Node3D
# One first-person model. Uses res://models/gear/fp_<id>.glb when it exists; otherwise FpParts
# builds a stand-in that animates in code. Clips: idle, fire, reload, equip, inspect, vent.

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

func setup(weapon: StringName) -> void:
	id = weapon
	var path := find_model(weapon)
	if path:
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		add_child(scene)
		authored = true
		var players := scene.find_children("*", "AnimationPlayer", true, false)
		if players:
			player = players[0]
			_loop(&"idle")
		muzzle = _named(scene, "muzzle")
	else:
		FpParts.build(self, weapon)
		for key: String in parts:
			_rest[key] = (parts[key] as Node3D).transform
	if not muzzle:
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0, 0.05, -0.6)
		add_child(muzzle)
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
				m.set_surface_override_material(i, _close(base))
		if m.material_override is BaseMaterial3D:
			m.material_override = _close(m.material_override)

static var _close_ups := {}
static func _close(material: BaseMaterial3D) -> BaseMaterial3D:
	if not _close_ups.has(material):
		var m: BaseMaterial3D = material.duplicate()
		m.use_z_clip_scale = true
		m.z_clip_scale = 0.4
		_close_ups[material] = m
	return _close_ups[material]

func has_clip(clip: StringName) -> bool:
	return player and player.has_animation(clip)

## Play a clip stretched to last `time` seconds.
func play(clip: StringName, time: float) -> void:
	_clip = clip
	_time = 0.0
	_span = maxf(time, 0.01)
	if has_clip(clip):
		player.stop()
		player.play(clip, 0.04, player.get_animation(clip).length / _span)
		if has_clip(&"idle"):
			player.queue(&"idle")

func stop() -> void:
	_clip = &""
	if has_clip(&"idle"):
		player.play(&"idle", 0.15)
	_reset()

func _reset() -> void:
	for key: String in _rest:
		(parts[key] as Node3D).transform = _rest[key]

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
