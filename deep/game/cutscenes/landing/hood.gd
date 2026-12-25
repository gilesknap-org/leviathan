class_name LandingHood extends CanvasLayer
# The join between the camera that flies into the wheelhouse and Marlow's own eyes: the black inside the hood. What
# belongs only to the one or the other changes behind it. A strip of the lit cabin stays in sight, so that it is no cut. The seat's first moment is 0.

## From here the view is Marlow's.
const EYES := -0.45
const SHUTS := -1.0
const CLEAR := 0.45

var _cloth := ColorRect.new()
var _paint := ShaderMaterial.new()

func _init() -> void:
	# Over the picture, under the scene player's words and the captions
	layer = 40
	_paint.shader = preload("res://cutscenes/landing/hood.gdshader")
	_cloth.material = _paint
	_cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cloth)

func at(t: float) -> void:
	visible = t > SHUTS and t < CLEAR
	if not visible:
		return
	var size := _cloth.size
	_paint.set_shader_parameter(&"wide", size.x / maxf(size.y, 1.0))
	_paint.set_shader_parameter(&"closing", clampf((t - SHUTS) / (EYES - SHUTS), 0.0, 1.0))
	_paint.set_shader_parameter(&"opening", clampf((t - EYES) / (CLEAR - EYES), 0.0, 1.0))

## How much of the way the lens still has to go to Marlow's eyes once it is theirs, 1 to 0. It comes in at the speed it had,
## about 1.2 m a second over 40 cm, and settles.
## `since` is the moment of the outside's last picture.
static func to_go(t: float, since := EYES) -> float:
	var u := clampf((t - since) / (CLEAR - since), 0.0, 1.0)
	return 2.0 * u * u * u - 3.0 * u * u + 1.0 - 3.0 * (u * u * u - 2.0 * u * u + u)
