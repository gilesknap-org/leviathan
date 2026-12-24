class_name CisternSpill extends Node3D
# Where a pool runs over its lip at high water. The node sits on the lip and the water falls along its -Z side.

@export var width := 3.0
@export var fall := 15.0
## Mean level of the pool that feeds it. The node's own height is the lip.
@export var level := 16.4
@export var throw := 1.3

var flow := 0.0
var _sheet: ShaderMaterial
var _mist: GPUParticles3D
var _sound: AudioStreamPlayer3D

func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	for i in rows + 1:
		var t := float(i) / rows
		var down := fall * t * t * 0.55 + fall * t * 0.45
		for k in 7:
			var x := float(k) / 6.0
			st.set_uv(Vector2(x, down / fall))
			st.add_vertex(Vector3((x - 0.5) * width * (1.0 + 0.25 * t), 0.05 - down, -throw * sqrt(t) - 0.25 * sin(x * PI)))
	for i in rows:
		for k in 6:
			var a := i * 7 + k
			for v: int in [a, a + 1, a + 7, a + 1, a + 8, a + 7]:
				st.add_index(v)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	_sheet = ShaderMaterial.new()
	_sheet.shader = load("res://levels/l3_cisterns/spill.gdshader")
	_sheet.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	_sheet.set_shader_parameter("height", fall)
	m.material_override = _sheet
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(m)
	if DisplayServer.get_name() != "headless":
		var mat := WorldEffect._dot(Color(0.5, 0.8, 0.95, 0.10), false)
		mat.albedo_texture = load("res://world/textures/noise/wisp.png")
		_mist = WorldEffect._emitter(26, 2.6, Vector3(width * 0.6, 0.1, 0.8), Vector2(2.2, 2.2), mat)
		var p: ParticleProcessMaterial = _mist.process_material
		p.initial_velocity_max = 0.7
		p.spread = 180.0
		p.angle_max = 360.0
		WorldEffect._fade(p, Color.WHITE)
		_mist.position = Vector3(0, -fall + 0.4, -throw)
		add_child(_mist)
	_sound = Sfx.loop(&"waterfall_loop", self, -60.0)

func _process(_delta: float) -> void:
	flow = clampf((level + WorldFx.tide - global_position.y) / 0.5, 0.0, 1.0)
	visible = flow > 0.02
	_sheet.set_shader_parameter("amount", flow)
	if _mist:
		_mist.amount_ratio = maxf(flow, 0.02)
	if _sound:
		_sound.volume_db = linear_to_db(maxf(flow, 0.001)) - 2.0
