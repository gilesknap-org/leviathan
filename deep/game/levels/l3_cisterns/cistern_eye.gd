class_name CisternEye extends Node3D
# The Eye. Faces -Z, some 27 m of it showing between the lids. Shut, it is only the far wall of the lake. If the sculptor's model arrives
# (models/setpieces/eye.glb) and carries an "open" clip, that is used and only the lights stay ours.

const RADIUS := 24.0
## How far the model reaches forward from its centre, at its own size.
const FRONT := 13.6
## How bright the light behind the iris is, awake.
const IRIS_LIGHT := 15.0
const MODEL := "res://models/setpieces/eye.glb"

@export var open := 0.0:
	set(v):
		open = v
		_push()
@export var wake := 0.0:
	set(v):
		wake = v
		_push()
@export var pupil := 1.0:
	set(v):
		pupil = v
		_push()

var target: Node3D
## Where it looks, as yaw and pitch in radians.
var gaze := Vector2.ZERO
var lake: ShaderMaterial:
	set(v):
		lake = v
		lake.set_shader_parameter("mirror", _mirror.get_texture())
var _mirror := CisternMirror.new()
var _ball := ShaderMaterial.new()
var _lids := ShaderMaterial.new()
var _glow := OmniLight3D.new()
var _beam := SpotLight3D.new()
var _rims: Array[OmniLight3D] = []
var _hold := 0.0
var _off := Vector2.ZERO
var _clip: AnimationPlayer
var _bones: Skeleton3D
var _aim := -1
var _iris: MeshInstance3D
var _iris_paint: Array[BaseMaterial3D] = []

func _ready() -> void:
	var noise: Texture2D = load("res://world/textures/noise/noise.webp")
	_ball.shader = load("res://levels/l3_cisterns/eye.gdshader")
	_ball.set_shader_parameter("fibres", noise)
	_ball.set_shader_parameter("centre", global_position)
	_lids.shader = load("res://levels/l3_cisterns/lid.gdshader")
	_lids.set_shader_parameter("noise", noise)
	_lids.set_shader_parameter("radius", RADIUS)
	_lids.set_shader_parameter("skin", load("res://world/textures/flesh/albedo.webp") if ResourceLoader.exists("res://world/textures/flesh/albedo.webp") else noise)
	if ResourceLoader.exists(MODEL):
		var made: Node3D = (load(MODEL) as PackedScene).instantiate()
		add_child(made)
		var found := made.find_children("*", "AnimationPlayer", true, false)
		if found and (found[0] as AnimationPlayer).has_animation(&"open"):
			_clip = found[0]
			_fit(made)
		else:
			made.queue_free()
	if not _clip:
		var globe := SphereMesh.new()
		globe.radius = RADIUS
		globe.height = RADIUS * 2.0
		globe.radial_segments = 128
		globe.rings = 64
		_add(globe, _ball)
		for upper: bool in [true, false]:
			var m := _add(_lid_mesh(upper), _lids)
			m.custom_aabb = AABB(Vector3.ONE * -50.0, Vector3.ONE * 100.0)
	for lamp: Light3D in [_glow, _beam]:
		lamp.light_color = Color("ffb45e")
		lamp.light_energy = 0.0
		add_child(lamp)
	_glow.position = Vector3(0, 0, -RADIUS - 9.0)
	_glow.omni_range = 70.0
	_glow.omni_attenuation = 0.9
	_glow.light_volumetric_fog_energy = 0.02
	_beam.position = Vector3(0, 0, -RADIUS - 0.5)
	_beam.spot_range = 95.0
	_beam.spot_angle = 58.0
	_beam.spot_attenuation = 0.8
	_beam.shadow_enabled = true
	_beam.light_volumetric_fog_energy = 0.07
	# Two dim lamps close under the brows, so that the folds of the lids can be read
	for side: float in [-1.0, 1.0]:
		var rim := OmniLight3D.new()
		rim.light_color = Color("58b8ff")
		rim.light_energy = 0.0
		rim.omni_range = 46.0
		rim.omni_attenuation = 0.8
		rim.light_volumetric_fog_energy = 0.0
		rim.position = Vector3(side * 20.0, 14.0, -RADIUS - 10.0)
		add_child(rim)
		_rims.append(rim)
	add_child(_mirror)
	for m: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		m.layers |= CisternMirror.LAYER
	_push()

## The sculptor's eye: brought up to size, and its gaze, pupil and light put in our hands.
func _fit(made: Node3D) -> void:
	made.scale = Vector3.ONE * RADIUS / FRONT
	_clip.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_clip.get_animation(&"idle_open").loop_mode = Animation.LOOP_LINEAR
	_clip.play(&"open")
	_bones = made.find_children("*", "Skeleton3D", true, false)[0]
	_aim = _bones.find_bone("aim")
	for m: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if m.name.begins_with("eye_iris"):
			_iris = m
		if m.name.begins_with("eye_iris") or m.name.begins_with("eye_flecks") or m.name.begins_with("eye_well"):
			var paint: BaseMaterial3D = m.get_active_material(0).duplicate()
			paint.set_meta(&"was", paint.emission_energy_multiplier)
			m.set_surface_override_material(0, paint)
			_iris_paint.append(paint)

## The clip first, then what the level decides: where she looks, how wide the pupil is, how awake she is.
func _pose(delta: float) -> void:
	if open >= 0.999:
		if _clip.current_animation != &"idle_open":
			_clip.play(&"idle_open", 0.8)
		_clip.advance(delta)
	else:
		if _clip.current_animation != &"open":
			_clip.play(&"open")
		# The sculptor's lids part slowly at first; ours are already a slit at a few hundredths.
		_clip.seek(pow(open, 0.5) * _clip.current_animation_length, true)
	var parent := _bones.get_bone_global_pose(_bones.get_bone_parent(_aim)).basis.orthonormalized()
	var look := parent.inverse() * _bones.global_basis.orthonormalized().inverse() * global_basis.orthonormalized() * Basis.from_euler(Vector3(gaze.y, gaze.x, 0)) \
		* global_basis.orthonormalized().inverse() * _bones.global_basis.orthonormalized() * parent
	_bones.set_bone_pose_rotation(_aim, (look * _bones.get_bone_rest(_aim).basis).get_rotation_quaternion())
	var wide := pupil * 2.0 - 1.0
	_iris.set(&"blend_shapes/dilate", maxf(wide, 0.0))
	_iris.set(&"blend_shapes/constrict", maxf(-wide, 0.0))
	for paint in _iris_paint:
		paint.emission_energy_multiplier = paint.get_meta(&"was") * lerpf(0.3, IRIS_LIGHT, wake)

func _add(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	return m

static func _lid_mesh(upper: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 96
	var h := 64
	for j in h + 1:
		for i in w + 1:
			st.set_color(Color(1.0 if upper else 0.0, 0, 0))
			st.set_uv(Vector2(2.0 * i / w - 1.0, pow(float(j) / h, 1.6)))
			st.add_vertex(Vector3(2.0 * i / w - 1.0, float(j) / h, 0))
	for j in h:
		for i in w:
			var a := j * (w + 1) + i
			for k: int in [a, a + 1, a + w + 1, a + 1, a + w + 2, a + w + 1]:
				st.add_index(k)
	return st.commit()

func _push() -> void:
	if not is_node_ready() and _ball.shader == null:
		return
	var turn := (global_basis * Basis.from_euler(Vector3(gaze.y, gaze.x, 0))).inverse() if is_inside_tree() else Basis.IDENTITY
	_ball.set_shader_parameter("pupil", pupil)
	_ball.set_shader_parameter("wake", wake)
	_ball.set_shader_parameter("turn", turn)
	if lake:
		lake.set_shader_parameter("eye_open", open)
		_mirror.shown = open > 0.001
	_lids.set_shader_parameter("open", open)
	_lids.set_shader_parameter("wake", wake)
	_glow.light_energy = 24.0 * wake * open
	_beam.light_energy = 14.0 * wake * open
	for rim in _rims:
		rim.light_energy = 5.0 + 9.0 * wake
	_glow.visible = open > 0.001
	_beam.visible = open > 0.001
	if _iris:
		_pose(0.0)

func _process(delta: float) -> void:
	if open <= 0.01:
		return
	var aim := Vector2.ZERO
	if is_instance_valid(target):
		var to := (target.global_position - global_position) * global_basis
		aim = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	_hold -= delta
	if _hold <= 0.0:
		# Living eyes are never quite still
		_hold = randf_range(0.5, 2.4)
		_off = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6)) * 0.022
	gaze = gaze.lerp((aim + _off).clamp(Vector2(-0.45, -0.35), Vector2(0.45, 0.35)), 1.0 - exp(-7.0 * delta))
	if _iris:
		_pose(delta)
	_push()
