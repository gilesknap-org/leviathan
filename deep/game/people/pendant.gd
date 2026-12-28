class_name Pendant extends LightFixture
# An enamelled shade on a flex: a warm cone below, a bulb you can see, a little spill above.
# Origin at the shade's rim; `flex` metres of cable go up from it.

@export var flex := 1.2
@export var scale_by := 1.0
## How far the light above the shade goes, against the usual.
@export var spill := 1.0
@export var enamel := Color("35564a")

var _bulb: StandardMaterial3D
var _spill := OmniLight3D.new()

func _ready() -> void:
	kind = "spot"
	if color.a <= 0.0:
		color = Color("ffb060")
	if energy <= 0.0:
		energy = 4.2
	if reach <= 0.0:
		reach = 4.2
	if angle <= 0.0:
		angle = 62.0
	if fog < 0.0:
		fog = 0.5
	_bulb = Build.paint("ffd9a0", 0.0, 0.4, 5.0).duplicate()
	_spill.light_color = color
	_spill.omni_range = reach * 0.8 * spill
	_spill.omni_attenuation = 1.6
	_spill.light_specular = 0.1
	_spill.position.y = 0.32 * scale_by
	_spill.shadow_enabled = false
	super()
	light.position.y = 0.06 * scale_by
	add_child(_spill)
	var s := scale_by
	var shade := StandIn.loft([[0.0, 0.2 * s, 0.2 * s], [0.012 * s, 0.202 * s, 0.202 * s], [0.06 * s, 0.17 * s, 0.17 * s], [0.12 * s, 0.07 * s, 0.07 * s], [0.16 * s, 0.04 * s, 0.04 * s], [0.2 * s, 0.03 * s, 0.03 * s]], 30, 2.0)
	var out := Build.part(self, shade, Build.paint(enamel.to_html(false), 0.0, 0.25))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var under := Build.part(self, StandIn.loft([[0.14 * s, 0.045 * s, 0.045 * s], [0.1 * s, 0.075 * s, 0.075 * s], [0.05 * s, 0.165 * s, 0.165 * s], [0.004 * s, 0.195 * s, 0.195 * s]], 30, 2.0), Build.paint("fff0d0", 0.0, 0.5, 0.35))
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := Build.part(self, Build.ball(Vector3(0.07, 0.09, 0.07) * s), _bulb, Vector3(0, 0.05 * s, 0))
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if flex > 0.0:
		Build.part(self, Build.tube(0.005, 0.005, flex, 6), Build.paint("1b1815", 0.0, 0.7), Vector3(0, 0.2 * s + flex * 0.5, 0))

func _show(amount: float) -> void:
	super(amount)
	_spill.light_energy = base_energy * 0.13 * amount
	_spill.visible = amount > 0.004
	_bulb.emission_energy_multiplier = 5.0 * amount
