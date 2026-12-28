class_name KettleDoor extends Door
# The steel front door, with a hatch at eye height that opens first. The hinge is on the west side seen
# from the landing's side; faces the room at yaw 180.

const WIDE := 1.28
const HIGH := 2.09

var _hatch: Node3D
var _glow := SpotLight3D.new()

func _ready() -> void:
	size = Vector3(WIDE, HIGH, 0.07)
	slide = Vector3.ZERO
	swing = 105.0
	open_time = 1.1
	lets_hunters = false
	super()

func _build() -> Node3D:
	var hinge := AnimatableBody3D.new()
	hinge.name = "Panel"
	hinge.sync_to_physics = false
	hinge.collision_layer = Layers.WORLD
	hinge.set_meta(&"surface", &"metal")
	hinge.position.x = -WIDE * 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, HIGH, 0.07)
	shape.shape = box
	shape.position = Vector3(WIDE * 0.5, HIGH * 0.5, 0)
	hinge.add_child(shape)
	var paint := WorldMaterials.find("paint_green")
	var steel := WorldMaterials.find("steel_dark")
	var top := Build.joint(hinge, "leaf", Vector3(WIDE * 0.5, 0, 0))
	# The leaf in four pieces round the hatch, 0.44 x 0.2 at 1.62
	Build.part(top, Build.block(Vector3(WIDE, 1.52, 0.06), 0.006), paint, Vector3(0, 0.76, 0))
	Build.part(top, Build.block(Vector3(WIDE, HIGH - 1.72, 0.06), 0.006), paint, Vector3(0, 1.72 + (HIGH - 1.72) * 0.5, 0))
	for s: float in [-1.0, 1.0]:
		Build.part(top, Build.block(Vector3((WIDE - 0.44) * 0.5, 0.2, 0.06), 0.004), paint, Vector3(s * (0.22 + (WIDE - 0.44) * 0.25), 1.62, 0))
		Build.part(top, Build.block(Vector3(0.05, HIGH - 0.2, 0.09), 0.01), steel, Vector3(s * (WIDE * 0.5 - 0.1), HIGH * 0.5, 0))
		for y: float in [0.5, 1.15]:
			Build.part(top, Build.block(Vector3(WIDE - 0.16, 0.05, 0.085), 0.01), steel, Vector3(0, y, 0))
		# Runners for the hatch, on both faces
		Build.part(top, Build.block(Vector3(0.95, 0.025, 0.095), 0.004), steel, Vector3(0.02, 1.62 + s * 0.115, 0))
	for s: float in [-1.0, 1.0]:
		var wheel := TorusMesh.new()
		wheel.inner_radius = 0.085
		wheel.outer_radius = 0.11
		Build.part(top, wheel, WorldMaterials.find("brass"), Vector3(0.32, 0.95, s * 0.08), Vector3(90, 0, 0))
		Build.part(top, Build.tube(0.018, 0.018, 0.07, 12), WorldMaterials.find("brass"), Vector3(0.32, 0.95, s * 0.055), Vector3(90, 0, 0))
		Build.part(top, Build.block(Vector3(0.19, 0.018, 0.018), 0.004), WorldMaterials.find("brass"), Vector3(0.32, 0.95, s * 0.075), Vector3(0, 0, 25))
	_held(top)
	_hatch = Build.joint(top, "hatch", Vector3(0, 1.62, 0.035))
	Build.part(_hatch, Build.block(Vector3(0.48, 0.21, 0.014), 0.004), steel)
	Build.part(_hatch, Build.ball(Vector3(0.03, 0.03, 0.03)), WorldMaterials.find("brass"), Vector3(-0.18, 0, 0.012))
	_glow.light_color = Color("ffb060")
	_glow.light_energy = 0.0
	_glow.spot_range = 5.0
	_glow.spot_angle = 24.0
	_glow.light_volumetric_fog_energy = 6.0
	_glow.position = Vector3(0, 1.75, 0.5)
	_glow.rotation_degrees = Vector3(-10, 0, 0)
	add_child(_glow)
	add_child(hinge)
	return hinge

## The side towards the room: hooks for three bars, the paint gone where they go in every night, and the steel pushed in
## from the landing. Nobody says by what.
func _held(top: Node3D) -> void:
	var bare := WorldMaterials.find("steel_galv")
	for y: float in [0.3, 0.72, 1.36]:
		for s: float in [-1.0, 1.0]:
			Build.part(top, Build.block(Vector3(0.08, 0.02, 0.065), 0.004), bare, Vector3(s * 0.42, y - 0.05, 0.06))
			Build.part(top, Build.block(Vector3(0.08, 0.1, 0.014), 0.004), bare, Vector3(s * 0.42, y - 0.01, 0.092))
			for k in 4:
				Build.part(top, Build.block(Vector3(0.34 - 0.07 * k, 0.007, 0.002), 0.0008), bare, Vector3(s * (0.24 - 0.04 * k), y + 0.035 + 0.02 * k, 0.0304), Vector3(0, 0, s * (3.0 + 4.0 * k)))
	for dent: Array in [[Vector3(-0.1, 0.92, 0.012), 0.44], [Vector3(0.14, 0.21, 0.012), 0.34], [Vector3(-0.22, 1.33, 0.012), 0.3]]:
		var wide: float = dent[1]
		Build.part(top, Build.ball(Vector3(wide, wide * 0.75, 0.056), 40), WorldMaterials.find("paint_green"), dent[0])

## Somebody looks out. The light comes out first.
func open_hatch() -> void:
	HouseSound.play(&"hatch", self)
	var tween := create_tween().set_parallel()
	tween.tween_property(_hatch, "position:x", 0.46, 0.35).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_glow, "light_energy", 7.0, 0.35)

func close_hatch() -> void:
	HouseSound.play(&"hatch", self, -3.0, 0.9)
	var tween := create_tween().set_parallel()
	tween.tween_property(_hatch, "position:x", 0.0, 0.25)
	tween.tween_property(_glow, "light_energy", 0.0, 0.3)
