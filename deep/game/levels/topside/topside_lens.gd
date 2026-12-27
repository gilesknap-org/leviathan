class_name TopsideLens extends Node3D
# The lighthouse. The puzzle itself is res://puzzles/lens; this shows what it does to the coast (four beams, four answers)
# and, until the puzzle exists, gives the lantern a crank that does the same. Origin at the lamp.

const PUZZLE := "res://puzzles/lens/lens.tscn"

## From the gallery to the top of the lamp room's roof.
const ROOF := 8.3

var _room: Node
var _beams: Array[MeshInstance3D] = []
var _glints: Array[OmniLight3D] = []
var _drum := Node3D.new()
var _crank := Interactable.new()

func _ready() -> void:
	var level := owner if owner else get_parent()
	_room = level.find_child("Puzzle_lens")
	var real := ResourceLoader.exists(PUZZLE)
	if real:
		# The puzzle's lamp room stands where the lantern did, so the lantern goes on its roof, and the light comes from there
		for lantern: Node3D in level.find_children("Lantern*", "MeshInstance3D", true, false):
			lantern.position.y += ROOF
		position.y += ROOF
	else:
		# The stand-in room is a concrete box, which is not what one climbs a lighthouse for
		if _room:
			for c in _room.get_children():
				c.queue_free()
		_build_drum()
		_crank.name = "Crank"
		_crank.verb = "Turn the lens towards the sun"
		_crank.hold_time = 1.6
		_crank.once = true
		_crank.position = Vector3(0, -0.8, 1.75)
		_crank.used.connect(func(_p: Player) -> void: Game.set_flag(&"puzzle_lens"))
		add_child(_crank)
	for i in 4:
		var mark := level.find_child("Mark%d" % (i + 1)) as Node3D
		if mark:
			_beams.append(_beam(mark.global_position))
			_glints.append(_glint(mark))
	if Game.flag(&"puzzle_lens"):
		_crank.enabled = false
		_show(0.35 if Game.flag(&"topside_turned") else 0.0)

## Whether somebody is still in the lamp room, where none of it can be seen.
func indoors() -> bool:
	return _room and _room.get_children().any(func(q: Node) -> bool: return q.has_method(&"occupied") and q.call(&"occupied"))

func shine() -> void:
	_crank.enabled = false
	Sfx.play(&"lens_turn", global_position)
	var t := create_tween()
	if _drum.get_parent():
		t.tween_property(_drum, "rotation:y", _drum.rotation.y + 2.4, 2.0).set_trans(Tween.TRANS_SINE)
	for i in _beams.size():
		t.tween_callback(Sfx.play.bind(StringName("sunbeam_%d" % (i + 1)), _glints[i].global_position, 3.0, 1.0, 1.6))
		t.tween_method(_light_one.bind(i), 0.0, 1.0, 0.8)
	t.tween_interval(5.0)
	t.tween_method(_show, 1.0, 0.35, 6.0)

func _show(v: float) -> void:
	for i in _beams.size():
		_light_one(v, i)

func _light_one(v: float, i: int) -> void:
	_beams[i].visible = v > 0.01
	(_beams[i].material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.78, 0.42, 0.30 * v)
	_glints[i].light_energy = 7.0 * v

func _beam(to: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	var here := global_position
	tube.top_radius = 0.34
	tube.bottom_radius = 0.10
	tube.height = here.distance_to(to)
	tube.radial_segments = 10
	tube.cap_top = false
	tube.cap_bottom = false
	m.mesh = tube
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.disable_fog = true
	m.material_override = light
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	m.look_at_from_position((here + to) * 0.5, to, Vector3.UP)
	m.rotate_object_local(Vector3.RIGHT, -PI / 2.0)
	return m

func _glint(mark: Node3D) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color("ffd084")
	l.omni_range = 9.0
	l.light_energy = 0.0
	mark.add_child(l)
	l.position = Vector3(0, 0, -0.6)
	return l

## Rings of prism round a lamp: enough of a Fresnel lens to be glad of.
func _build_drum() -> void:
	add_child(_drum)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 0.9, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 0.9
	glass.emission_enabled = true
	glass.emission = Color("ffb85a")
	glass.emission_energy_multiplier = 0.35
	for i in 7:
		var ring := TorusMesh.new()
		var r := 0.62 - 0.045 * absf(i - 3.0)
		ring.inner_radius = r - 0.09
		ring.outer_radius = r
		ring.rings = 28
		ring.ring_segments = 6
		var m := MeshInstance3D.new()
		m.mesh = ring
		m.position.y = (i - 3) * 0.17
		m.material_override = glass
		_drum.add_child(m)
