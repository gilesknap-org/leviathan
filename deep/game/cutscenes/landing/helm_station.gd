class_name HelmStation extends Node3D
# What Marlow has in reach: the wheel, the binnacle and the instruments, finer than the boat's own, which make room.

const MODEL: PackedScene = preload("res://models/setpieces/helm_station.glb")
const FACES: Texture2D = preload("res://cutscenes/landing/helm_dials.webp")
const SCOPE: Shader = preload("res://cutscenes/landing/helm_radar.gdshader")
## Where the boat's own instruments stand, above the board.
const OLD := AABB(Vector3(-1.26, 2.3535, -3.17), Vector3(2.51, 0.4265, 0.67))
## The mate's chair, and how far aft it goes to leave Tully room.
const CHAIR := AABB(Vector3(-1.05, 1.539, -2.04), Vector3(0.65, 1.25, 0.62))
const CHAIR_BACK := 0.1
const SPAN := 125.0
const SIZES: Array[float] = [0.05, 0.057, 0.057, 0.057, 0.057, 0.05, 0.0835]
## The middle of the grab rail over the starboard end of the board, and half its length.
const GRAB := Vector3(0.95, 2.72, -2.70)
const GRAB_HALF := 0.15
const LEVER_FOOT := Vector3(0.985, 2.43, -2.8)

var _needles: Array[Node3D] = []
var _card: Node3D
var _card_rest: Transform3D
var _lever: Node3D
var _scope := ShaderMaterial.new()
var _shining: Array[StandardMaterial3D] = []

func build(boat: Node3D) -> void:
	_clear(boat.find_child("wheelhouse_interior", true, false))
	var model := MODEL.instantiate()
	add_child(model)
	var rim := model.find_child("helm_wheel", true, false) as MeshInstance3D
	var old := boat.find_child("wheel", true, false) as MeshInstance3D
	old.mesh = rim.mesh
	rim.free()
	_lever = model.find_child("helm_lever", true, false)
	_card = model.find_child("compass_card", true, false)
	_card_rest = _card.transform
	_scope.shader = SCOPE
	_paint(model, "scope", _scope)
	_paint(model, "dials", _face(0.10))
	_paint(model, "compass_card", _face(0.16))
	_paint(model, "lamps_0", _bulb(Color("ffb45a"), 1.6))
	_paint(model, "lamps_1", _bulb(Color("ff2a12"), 1.3))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.5, 0.6, 0.6, 0.05)
	glass.roughness = 0.12
	glass.metallic_specular = 0.7
	_paint(model, "panes", glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("14110e")
	ink.roughness = 0.5
	var needle := _paint(model, "needle", ink)
	for i in SIZES.size():
		var hand: Node3D = needle.duplicate()
		var pin := model.find_child("gauge_%d" % i, true, false) as Node3D
		pin.add_child(hand)
		hand.transform = Transform3D(Basis.from_scale(Vector3.ONE * SIZES[i]), Vector3.ZERO)
		_needles.append(hand)
	needle.free()
	_grab_rail()

## Something to hold on to: a brass bar on two feet.
func _grab_rail() -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color("7d5a2a")
	brass.metallic = 0.85
	brass.roughness = 0.34
	var foot := 2.435
	for spec: Array in [[GRAB, Vector3.RIGHT, GRAB_HALF * 2.0, 0.0125], [GRAB + Vector3(-GRAB_HALF, (foot - GRAB.y) * 0.5, 0.0), Vector3.UP, GRAB.y - foot, 0.010],
			[GRAB + Vector3(GRAB_HALF, (foot - GRAB.y) * 0.5, 0.0), Vector3.UP, GRAB.y - foot, 0.010],
			[Vector3(GRAB.x - GRAB_HALF, foot + 0.006, GRAB.z), Vector3.UP, 0.012, 0.026], [Vector3(GRAB.x + GRAB_HALF, foot + 0.006, GRAB.z), Vector3.UP, 0.012, 0.026]]:
		_brass(spec[0], spec[1], spec[2], spec[3], brass)
	for side: float in [-1.0, 1.0]:
		var knob := SphereMesh.new()
		knob.radius = 0.019
		knob.height = 0.038
		knob.radial_segments = 20
		knob.rings = 10
		knob.material = brass
		var at_ := MeshInstance3D.new()
		at_.mesh = knob
		add_child(at_)
		at_.position = GRAB + Vector3(side * GRAB_HALF, 0.0, 0.0)

func _brass(at_: Vector3, along: Vector3, length: float, radius: float, paint: Material) -> void:
	var rod := CylinderMesh.new()
	rod.height = length
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.radial_segments = 20
	rod.rings = 0
	rod.material = paint
	var bar := MeshInstance3D.new()
	bar.mesh = rod
	add_child(bar)
	bar.transform = Transform3D(Basis(Quaternion(Vector3.UP, along)), at_)

func _paint(model: Node, part: String, paint: Material) -> MeshInstance3D:
	var out := model.find_child(part, true, false) as MeshInstance3D
	out.material_override = paint
	return out

func _face(glow: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_texture = FACES
	out.albedo_color = Color(0.8, 0.8, 0.8)
	out.roughness = 0.75
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.emission_enabled = true
	out.emission = Color("ffb866")
	out.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	out.emission_texture = FACES
	out.emission_energy_multiplier = glow
	_shining.append(out)
	return out

func _bulb(tint: Color, glow: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = tint * 0.4
	out.roughness = 0.2
	out.emission_enabled = true
	out.emission = tint
	out.emission_energy_multiplier = glow
	_shining.append(out)
	return out

## Take the boat's own instruments off the board. Its shelves stay, under the new ones.
func _clear(console: MeshInstance3D) -> void:
	var made := ArrayMesh.new()
	for i in console.mesh.get_surface_count():
		var arrays := console.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var gone := PackedByteArray()
		gone.resize(points.size())
		for v in points.size():
			gone[v] = int(OLD.has_point(points[v]))
			if CHAIR.has_point(points[v]):
				points[v].z += CHAIR_BACK
		arrays[Mesh.ARRAY_VERTEX] = points
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for c in range(0, corners.size(), 3):
			if not (gone[corners[c]] or gone[corners[c + 1]] or gone[corners[c + 2]]):
				kept.append(corners[c])
				kept.append(corners[c + 1])
				kept.append(corners[c + 2])
		if kept:
			arrays[Mesh.ARRAY_INDEX] = kept
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			made.surface_set_material(made.get_surface_count() - 1, console.get_active_material(i))
	console.mesh = made

## How far the lever has been pulled, 0 to 1, and where the bow points and how she lies.
func at(t: float, pulled: float, bow: float, tilt: Vector3) -> void:
	_lever.transform = Transform3D(Basis.IDENTITY, LEVER_FOOT) * Transform3D(Basis(Vector3.RIGHT, lever_turn(pulled))) * Transform3D(Basis.IDENTITY, -LEVER_FOOT)
	_scope.set_shader_parameter(&"at", t)
	_card.transform = _card_rest * Transform3D(Basis(Vector3.UP, -bow + 0.9 + 0.06 * sin(t * 1.7)))
	var hum := sin(t * 47.0) * sin(t * 13.1)
	# Fuel, turns, oil, water, volts, amps, and the radio's scale: from 0 to 1.
	var shown: Array[float] = [0.3 + tilt.x * 0.25 + 0.02 * sin(t * 2.1), lerpf(0.62, 0.34, pulled) + 0.012 * hum + tilt.x * 0.12,
		0.46 - 0.1 * pulled + 0.008 * hum, 0.52, 0.63 + 0.01 * sin(t * 3.3) * hum, 0.42 + 0.03 * sin(t * 5.1) + 0.02 * hum, 0.2425]
	for i in _needles.size():
		_needles[i].rotation.y = deg_to_rad(SPAN * (1.0 - 2.0 * shown[i]))

static func lever_turn(pulled: float) -> float:
	return deg_to_rad(46.0) * pulled

func blackout() -> void:
	_scope.set_shader_parameter(&"power", 0.0)
	for paint in _shining:
		paint.emission_energy_multiplier = 0.0
