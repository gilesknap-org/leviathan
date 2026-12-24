extends Level
# The Cisterns. The tide, the swim and everything that answers them live in their own scripts here;
# this one joins them up.

const HERE := "res://levels/l3_cisterns/"

## Command line only, for looking at the level: tide=low|mid|high holds the water still.
var _hold := NAN
var _rock: ShaderMaterial

func _enter_tree() -> void:
	super()
	for a in OS.get_cmdline_user_args():
		for word in a.split(" "):
			if word.begins_with("tide="):
				_hold = {low = 27.0, mid = 0.0, high = 9.0}.get(word.get_slice("=", 1), 0.0)

func _ready() -> void:
	_dress_rock()
	_dress_water()
	CisternThreads.dress(self)
	super()

func _process(_delta: float) -> void:
	if not WorldFx.current:
		return
	if not is_nan(_hold):
		WorldFx.current.time = _hold
	_rock.set_shader_parameter("ebb", smoothstep(-0.3, 0.6, -cos(WorldFx.current.time * TAU / WorldFx.current.tide_period)))

## The shared rock material's textures with this level's shader, told where the pools are.
func _dress_rock() -> void:
	var from: ShaderMaterial = WorldMaterials.find("rock")
	_rock = ShaderMaterial.new()
	_rock.shader = load(HERE + "cistern_rock.gdshader")
	for p: Dictionary in from.shader.get_shader_uniform_list():
		var value: Variant = from.get_shader_parameter(p.name)
		if value != null:
			_rock.set_shader_parameter(p.name, value)
	_rock.set_shader_parameter("brightness", 2.7)
	_rock.set_shader_parameter("wall_tint", Color("6f8794"))
	_rock.set_shader_parameter("band_tint", Color("8fa09a"))
	_rock.set_shader_parameter("ground_tint", Color("7c8c92"))
	_rock.set_shader_parameter("seam_color", Color("1a9fd8"))
	_rock.set_shader_parameter("seam_glow", 0.35)
	_rock.set_shader_parameter("vein_glow", Color("2a7fc8"))
	_rock.set_shader_parameter("flesh_tint", Color("93a6b4"))
	var ellipse := []
	var height := PackedFloat32Array()
	for pool: CisternPool in find_children("*", "CisternPool", true, false):
		if pool.is_in_group(&"tidal"):
			ellipse.append(Vector4(pool.shore.x, pool.shore.y, pool.shore_radii.x, pool.shore_radii.y))
			height.append(pool.position.y)
	while ellipse.size() < 8:
		ellipse.append(Vector4(0, 0, 0.01, 0.01))
		height.append(-1000.0)
	_rock.set_shader_parameter("pool", ellipse)
	_rock.set_shader_parameter("pool_y", height)
	for chunk: MeshInstance3D in get_node("Rock").find_children("Chunk*", "MeshInstance3D", true, false):
		chunk.material_override = _rock

func _dress_water() -> void:
	var from: ShaderMaterial = WorldMaterials.find("tidal")
	var made := ShaderMaterial.new()
	made.shader = load(HERE + "cistern_water.gdshader")
	for p: Dictionary in from.shader.get_shader_uniform_list():
		var value: Variant = from.get_shader_parameter(p.name)
		if value != null:
			made.set_shader_parameter(p.name, value)
	made.set_shader_parameter("noise", load("res://world/textures/noise/noise.webp"))
	made.set_shader_parameter("ripple", 0.16)
	made.set_shader_parameter("clarity", 0.55)
	made.set_shader_parameter("foam", 0.25)
	made.set_shader_parameter("deep", Color("01060a"))
	made.set_shader_parameter("shallow", Color("0c3a48"))
	made.set_shader_parameter("fall_energy", 0.9)
	for water: MeshInstance3D in get_node("Water").get_children():
		water.material_override = made
