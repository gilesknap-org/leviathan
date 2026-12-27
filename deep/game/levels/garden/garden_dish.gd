class_name GardenDish extends Interactable
# A flower that holds light. A touch turns it to the next of its aims; what it was given it sends on.

signal turned

## Where it can look, in the level.
var aims: Array[Vector3] = []
var value := 0
## Set by the puzzle: how much light falls into it.
var lit := 0.0
var _head := Node3D.new()
var _dish: MeshInstance3D
var _stem: MeshInstance3D
var _beam := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _lamp := OmniLight3D.new()
var _shown := 0.0
var _dir := Vector3.UP
var _glow := 0.0

func _ready() -> void:
	super()
	verb = "Turn the flower"
	extra_reach = 0.8
	_stem = GardenLife.mesh_of("stem")
	add_child(_stem)
	_head.position.y = 1.45
	add_child(_head)
	_dish = GardenLife.mesh_of("dish")
	_head.add_child(_dish)
	var p := Marker3D.new()
	p.name = "UsePoint"
	p.position.y = 1.4
	add_child(p)
	_point = p
	var rod := CylinderMesh.new()
	rod.top_radius = 0.10
	rod.bottom_radius = 0.10
	rod.height = 1.0
	rod.radial_segments = 14
	rod.cap_top = false
	rod.cap_bottom = false
	_beam.mesh = rod
	_paint.shader = load("res://levels/garden/beam.gdshader")
	_beam.material_override = _paint
	_beam.top_level = true
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_lamp.light_color = Color("ffdf9e")
	_lamp.omni_range = 5.0
	_lamp.top_level = true
	add_child(_lamp)
	_dir = _want()

func heart() -> Vector3:
	return global_position + Vector3.UP * 1.45

func _want() -> Vector3:
	return (aims[value] - heart()).normalized() if aims else Vector3.UP

## It has come round to where it was told to look.
func settled() -> bool:
	return _dir.dot(_want()) > 0.9995

func _use(_player: Player) -> void:
	Coop.tell(self, &"turn", (value + 1) % aims.size())

## With two, on both machines.
func coop_told(_what: StringName, to: Variant) -> void:
	if not to is int or to < 0 or to >= aims.size():
		return
	value = to
	_glow = 1.0
	if not Coop.guest:
		Sfx.play(StringName("garden_note_%d" % [3, 5, 8, 6][value % 4]), heart())
	var lv := Game.level
	if lv and lv.has_method(&"ring"):
		lv.ring(global_position + Vector3.UP * 0.2)
	turned.emit()

func _process(delta: float) -> void:
	_glow = maxf(_glow - delta * 0.8, 0.0)
	var want := _want()
	if _dir.dot(want) < -0.98:
		_dir = (_dir + Vector3(0.05, 0.12, 0.03)).normalized()
	_dir = _dir.slerp(want, 1.0 - exp(-4.5 * delta)).normalized()
	_head.global_basis = Basis(Quaternion(Vector3.UP, _dir))
	_dish.set_instance_shader_parameter(&"struck", maxf(_glow * _glow, _shown * 0.55))
	_shown = move_toward(_shown, lit, delta * 2.5)
	_beam.visible = _shown > 0.01
	_lamp.visible = _shown > 0.01
	if _shown > 0.01:
		var from := heart() + _dir * 0.15
		var long := heart().distance_to(aims[value]) if settled() else 9.0
		var q := PhysicsRayQueryParameters3D.create(from, from + _dir * long, Layers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end: Vector3 = hit.position if hit else from + _dir * long
		_beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, _dir)) * Basis.from_scale(Vector3(1, from.distance_to(end), 1)), (from + end) * 0.5)
		_paint.set_shader_parameter(&"strength", _shown * 0.9)
		_lamp.global_position = end - _dir * 0.4
		_lamp.light_energy = _shown * 2.5
