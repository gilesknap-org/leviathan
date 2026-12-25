class_name CisternMirror extends SubViewport
# What the black lake shows of the Eye: the Eye alone, seen by a camera as far under the water as yours is over it.
# A camera cannot look out of a mirror left-handed, so the picture is flipped, and lake.gdshader flips it back.

const LAYER := 1 << 18

var water := 22.7
var shown := false:
	set(v):
		shown = v
		render_target_update_mode = UPDATE_ALWAYS if v else UPDATE_DISABLED
var _camera := Camera3D.new()

func _init() -> void:
	# After whatever moves the player's camera, or a scene's
	process_priority = 1000
	use_hdr_2d = true
	positional_shadow_atlas_size = 0
	render_target_update_mode = UPDATE_DISABLED
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("3a6c80")
	air.ambient_light_energy = 1.2
	_camera.environment = air
	_camera.cull_mask = LAYER
	add_child(_camera)

func _process(_delta: float) -> void:
	var from := get_parent().get_viewport().get_camera_3d()
	if not shown or not from:
		return
	size = Vector2i((get_parent().get_viewport().get_visible_rect().size * 0.5).ceil())
	var at := from.get_global_transform_interpolated()
	var over := Basis.from_scale(Vector3(1, -1, 1))
	at.origin.y = 2.0 * water - at.origin.y
	at.basis = over * at.basis.orthonormalized() * Basis.from_scale(Vector3(-1, 1, 1))
	_camera.global_transform = at
	_camera.fov = from.fov
	_camera.keep_aspect = from.keep_aspect
	_camera.near = from.near
	_camera.far = from.far
	_camera.make_current()
